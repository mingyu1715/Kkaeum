import Foundation
import Combine

@MainActor
final class ScreenSaver: ObservableObject {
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

    init(preferences: Preferences = .current) {
        self.preferences = preferences
        refresh()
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
