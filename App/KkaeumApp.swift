import SwiftUI
import Combine
import WidgetKit
import ServiceManagement

// Diagnostics never request a sleep change. Setup runs the same fixed
// administrator prompt as the menu and returns after an authenticated ping.
@main
struct KkaeumMain {
    @MainActor static func main() async {
        if let mode = CommandLine.arguments.dropFirst().first,
           ["--setup-helper", "--helper-status", "--preflight", "--enable-login", "--login-status"].contains(mode) {
            do {
                _ = try HelperClient.appHash()
                if mode == "--enable-login" || mode == "--login-status" {
                    let service = SMAppService.mainApp
                    if mode == "--enable-login", [.notRegistered, .notFound].contains(service.status) {
                        try service.register()
                    }
                    print("loginEnabled=\(service.status == .enabled) needsApproval=\(service.status == .requiresApproval)")
                    exit(service.status == .enabled ? 0 : 2)
                } else if mode == "--preflight" {
                    guard let file = Bundle.main.url(forResource: "KkaeumHelper", withExtension: "bin") else {
                        throw SleepError.install
                    }
                    _ = try HelperClient.installScript(payload: Data(contentsOf: file),
                                                       uid: getuid(), hash: HelperClient.appHash())
                } else if mode == "--setup-helper" {
                    try await HelperClient.configure(install: true)
                } else {
                    try await HelperClient.request()
                }
                guard let state = PowerState.read() else { throw SleepError.unreadable }
                print("OK \(mode) SleepDisabled=\(state ? 1 : 0)")
                exit(0)
            } catch {
                print(error.localizedDescription)
                exit(1)
            }
        }
        KkaeumApp.main()
    }
}

struct KkaeumApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        Settings { PreferencesView(model: .shared) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = PowerController.shared
    private var item: NSStatusItem!
    private var popover: NSPopover!
    private var subscription: AnyCancellable?
    private var timer: Timer?
    private var preferences: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        subscription = controller.$enabled.sink { [weak self] state in
            let name = state == true ? "cup.and.saucer.fill" : "cup.and.saucer"
            let title = "깨움 · 잠자기 방지 " + PowerState.label(state)
            let symbol = NSImage(systemSymbolName: name, accessibilityDescription: title)
            symbol?.isTemplate = true
            self?.item.button?.image = symbol
            self?.item.button?.toolTip = title
        }
        let host = NSHostingController(rootView: Panel(model: controller) { [weak self] in
            self?.showPreferences()
        })
        host.sizingOptions = [.preferredContentSize, .intrinsicContentSize]
        popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = host
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in PowerController.shared.refresh() }
        }
        timer?.tolerance = 5
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.didWakeNotification, object: nil)
        controller.refresh(force: true)
        if CommandLine.arguments.contains("--show-settings") {
            DispatchQueue.main.async { [weak self] in self?.showPreferences() }
        } else if !UserDefaults.standard.bool(forKey: "shownPanel") &&
                    SMAppService.mainApp.status != .enabled {
            DispatchQueue.main.async { [weak self] in self?.showPanel() }
        }
    }

    private func showPreferences() {
        popover.performClose(nil)
        if preferences == nil {
            let host = NSHostingController(rootView: PreferencesView(model: controller))
            let window = NSWindow(contentViewController: host)
            window.title = "깨움 설정"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            preferences = window
        }
        NSApp.activate()
        preferences?.makeKeyAndOrderFront(nil)
    }

    @objc private func woke() { controller.refresh(force: true) }

    @objc private func togglePanel() {
        if popover.isShown { popover.performClose(nil) } else { showPanel() }
    }

    private func showPanel() {
        guard let button = item?.button, !popover.isShown else { return }
        controller.refresh()
        Task { await controller.checkConnection() }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        UserDefaults.standard.set(true, forKey: "shownPanel")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return true
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }
}
