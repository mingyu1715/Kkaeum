import Foundation
import Combine
import WidgetKit

@MainActor
final class PowerController: ObservableObject {
    static let shared = PowerController(syncDisplay: { state in
        ScreenSaver.shared.sync(sleepDisabled: state)
    })
    @Published private(set) var enabled: Bool?
    @Published private(set) var busy = false
    @Published private(set) var installed = HelperClient.installed
    @Published private(set) var warning: String?
    @Published private(set) var helperReady = false
    private let read: () -> Bool?
    private let write: (Bool) async throws -> Void
    private let reload: () -> Void
    private let syncDisplay: (Bool?) -> Void

    init(read: @escaping () -> Bool? = PowerState.read,
         write: @escaping (Bool) async throws -> Void = { try await HelperClient.request($0) },
         syncDisplay: @escaping (Bool?) -> Void = { _ in },
         reload: @escaping () -> Void = {
             WidgetCenter.shared.reloadTimelines(ofKind: PowerState.widgetKind)
             ControlCenter.shared.reloadControls(ofKind: PowerState.controlKind)
         }) {
        self.read = read
        self.write = write
        self.reload = reload
        self.syncDisplay = syncDisplay
        enabled = read()
    }

    func refresh(force: Bool = false) {
        let new = read()
        let changed = enabled != new
        if changed { enabled = new }
        let present = HelperClient.installed
        if present != installed { installed = present; helperReady = false }
        if changed || force {
            syncDisplay(new)
            reload()
        }
    }

    func checkConnection() async {
        guard !busy else { return }
        refresh()
        guard installed else { return }
        do {
            try await HelperClient.request()
            if warning == SleepError.connection.localizedDescription { warning = nil }
            helperReady = true
        } catch {
            helperReady = false
            warning = error.localizedDescription
        }
    }

    func configure(install: Bool) async {
        guard !busy else { return }
        busy = true
        warning = nil
        defer { busy = false; refresh(force: true) }
        do {
            try await HelperClient.configure(install: install)
            helperReady = install
        } catch {
            warning = error.localizedDescription
        }
    }

    func change(to desired: Bool) async throws {
        guard !busy else { throw SleepError.busy }
        busy = true
        warning = nil
        defer { busy = false; refresh(force: true) }
        do {
            guard let current = read() else { throw SleepError.unreadable }
            guard current != desired else { return }
            try await write(desired)
            for _ in 0..<12 {
                if read() == desired { helperReady = true; return }
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            throw SleepError.writeFailed
        } catch {
            if case SleepError.connection = error { helperReady = false }
            warning = error.localizedDescription
            throw error
        }
    }
}
