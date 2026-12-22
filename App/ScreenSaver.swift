import Foundation
import Combine
import IOKit.pwr_mgt

// A process-scoped assertion leaves the user's AC and battery timers intact.
@MainActor
private final class DisplayHold {
    private var assertion: IOPMAssertionID?

    func set(_ active: Bool) -> Bool {
        if active {
            guard assertion == nil else { return true }
            var id: IOPMAssertionID = 0
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertPreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "깨움 · 잠자기 방지와 화면 연동" as CFString, &id
            )
            guard result == kIOReturnSuccess else { return false }
            assertion = id
        } else if let id = assertion {
            guard IOPMAssertionRelease(id) == kIOReturnSuccess else { return false }
            assertion = nil
        }
        return true
    }
}

@MainActor
final class ScreenSaver: ObservableObject {
    static let shared: ScreenSaver = {
        let key = "screenSaver.linkToSleep"
        let hold = DisplayHold()
        return ScreenSaver(linked: UserDefaults.standard.bool(forKey: key),
                           saveLink: { UserDefaults.standard.set($0, forKey: key) },
                           holdDisplay: { hold.set($0) })
    }()

    @Published private(set) var linked: Bool
    @Published private(set) var displayHeld = false
    @Published private(set) var linkWarning: String?
    private let saveLink: (Bool) -> Void
    private let holdDisplay: (Bool) -> Bool

    @Published private(set) var enabled = false
    @Published private(set) var managed = false
    @Published private(set) var detail = ""
    @Published private(set) var warning: String?

    struct Preferences {
        var read: () throws -> Int?
        var forced: () -> Bool
        var write: (Int) -> Bool
        var saved: () -> Int
        var save: (Int) -> Void

        static var current: Preferences {
            let domain = "com.apple.screensaver" as CFString
            let key = "idleTime" as CFString
            let user = kCFPreferencesCurrentUser
            let host = kCFPreferencesCurrentHost
            let backup = "screenSaver.lastPositiveSeconds"
            return Preferences(read: {
                guard CFPreferencesSynchronize(domain, user, host) else {
                    throw CocoaError(.fileReadUnknown)
                }
                let raw = CFPreferencesAppValueIsForced(key, domain)
                    ? CFPreferencesCopyAppValue(key, domain)
                    : CFPreferencesCopyValue(key, domain, user, host)
                guard let raw else { return nil }
                guard CFGetTypeID(raw) == CFNumberGetTypeID(), let seconds = raw as? Int,
                      seconds >= 0 else { throw CocoaError(.fileReadCorruptFile) }
                return seconds
            }, forced: {
                CFPreferencesAppValueIsForced(key, domain)
            }, write: { seconds in
                guard !CFPreferencesAppValueIsForced(key, domain) else { return false }
                CFPreferencesSetValue(key, NSNumber(value: seconds), domain, user, host)
                return CFPreferencesSynchronize(domain, user, host)
            }, saved: {
                UserDefaults.standard.integer(forKey: backup)
            }, save: { seconds in
                UserDefaults.standard.set(seconds, forKey: backup)
            })
        }
    }

    private let preferences: Preferences

    init(preferences: Preferences = .current, linked: Bool = false,
         saveLink: @escaping (Bool) -> Void = { _ in },
         holdDisplay: @escaping (Bool) -> Bool = { _ in true }) {
        self.preferences = preferences
        self.linked = linked
        self.saveLink = saveLink
        self.holdDisplay = holdDisplay
        refresh()
    }

    func setLinked(_ enabled: Bool, sleepDisabled: Bool?) {
        if linked != enabled {
            linked = enabled
            saveLink(enabled)
        }
        sync(sleepDisabled: sleepDisabled)
    }

    func sync(sleepDisabled: Bool?) {
        let shouldHold = linked && sleepDisabled == true
        linkWarning = nil
        if shouldHold != displayHeld {
            if holdDisplay(shouldHold) {
                displayHeld = shouldHold
            } else {
                linkWarning = shouldHold ? "화면을 켜 두지 못했어요. 새로 고침을 눌러 주세요."
                                         : "화면 꺼짐을 복원하지 못했어요. 새로 고침을 눌러 주세요."
            }
        }
        guard linked, let sleepDisabled else { return }
        // Synchronize on launch and after verified power changes, including
        // those made by a control or widget. Never guess an unknown state.
        setEnabled(!sleepDisabled)
    }

    private var resumeSeconds: Int {
        let saved = preferences.saved()
        return saved > 0 ? saved : 300
    }

    private func duration(_ seconds: Int) -> String {
        seconds.isMultiple(of: 60) ? "\(seconds / 60)분" : "\(seconds)초"
    }

    func refresh() {
        do { _ = try update() }
        catch { warning = "화면 보호기 설정을 읽지 못했어요." }
    }

    private func update() throws -> Int? {
        managed = preferences.forced()
        let actual = try preferences.read()
        let seconds = actual ?? resumeSeconds
        enabled = seconds > 0
        if managed {
            detail = "관리자가 설정했어요."
        } else if actual == nil {
            detail = "시스템 기본값 · 다시 켜면 \(duration(seconds)) 후 시작"
        } else if enabled {
            detail = "\(duration(seconds)) 후 시작"
        } else {
            detail = "켜면 \(duration(resumeSeconds)) 후 시작"
        }
        warning = nil
        return actual
    }

    func setEnabled(_ enabled: Bool) {
        do {
            let previous = try update()
            guard !managed else {
                warning = "관리자가 설정한 항목은 변경할 수 없어요."
                return
            }
            guard enabled != self.enabled else { return }
            if !enabled, let previous, previous > 0 { preferences.save(previous) }
            let target = enabled ? resumeSeconds : 0
            let written = preferences.write(target)
            let actual = try update()
            if !written || actual != target {
                warning = "화면 보호기 변경을 확인하지 못했어요."
            }
        } catch {
            warning = "화면 보호기 설정을 읽지 못했어요."
        }
    }
}
