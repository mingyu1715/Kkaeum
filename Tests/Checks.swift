import Foundation
import Darwin

@main struct Checks {
    @MainActor static func main() async throws {
        precondition(geteuid() != 0)
        let start = PowerState.read()
        precondition(start != nil)
        var actual: Bool? = false
        var calls: [Bool] = []
        var refreshes = 0
        let model = PowerController(read: { actual }, write: { value in
            calls.append(value)
            actual = value
        }, reload: { refreshes += 1 })
        try await model.change(to: true)
        try await model.change(to: true)
        try await model.change(to: false)
        precondition(calls == [true, false] && model.enabled == false && refreshes == 3)
        actual = true
        model.refresh()
        precondition(model.enabled == true && refreshes == 4)
        actual = nil
        do { try await model.change(to: true); fatalError("missing state accepted") }
        catch SleepError.unreadable {}
        precondition(calls.count == 2 && model.enabled == nil && !model.busy)
        let denied = PowerController(read: { false }, write: { _ in throw SleepError.connection }, reload: {})
        do { try await denied.change(to: true); fatalError("denial ignored") }
        catch SleepError.connection {}
        precondition(denied.enabled == false && denied.warning != nil && !denied.busy)
        let unchanged = PowerController(read: { false }, write: { _ in }, reload: {})
        do { try await unchanged.change(to: true); fatalError("false success") }
        catch SleepError.writeFailed {}
        precondition(unchanged.enabled == false && !unchanged.busy)
        precondition(HelperSpec.arguments(for: false) == ["-a", "disablesleep", "0"])
        precondition(HelperSpec.arguments(for: true) == ["-a", "disablesleep", "1"])
        print("PASS: toggles, same-value request, external changes, read failure, write rejection, verification")

        var systemState = true
        var timer = 120
        var savedTimer = 0
        var held = false
        let screen = ScreenSaver(preferences: .init(
            read: { timer }, forced: { false }, write: { timer = $0; return true },
            saved: { savedTimer }, save: { savedTimer = $0 }
        ), linked: true, holdDisplay: { held = $0; return true })
        let integrated = PowerController(
            read: { systemState }, write: { systemState = $0 },
            syncDisplay: { screen.sync(sleepDisabled: $0) }, reload: {}
        )
        integrated.refresh(force: true)
        precondition(held && timer == 0 && savedTimer == 120)
        try await integrated.change(to: false)
        precondition(!held && timer == 120)
        try await integrated.change(to: true)
        precondition(held && timer == 0)
        systemState = false
        integrated.refresh()
        precondition(!held && timer == 120)
        print("PASS: linked power controller launch, both toggle directions and external change")

        let bytes = try Data(contentsOf: URL(fileURLWithPath: "App/KkaeumHelper.bin"))
        let hash = String(repeating: "a", count: 40)
        for (payload, uid, code) in [(bytes, uid_t(0), hash), (bytes, getuid(), hash + "x"),
                                      (bytes + Data([0]), getuid(), hash)] {
            do {
                _ = try HelperClient.installScript(payload: payload, uid: uid, hash: code)
                fatalError("invalid installer input accepted")
            } catch SleepError.install {}
        }
        let setup = try HelperClient.installScript(payload: bytes, uid: getuid(), hash: hash)
        let fileManager = FileManager.default
        let folder = URL(fileURLWithPath: ".build/test-" + UUID().uuidString)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: folder) }
        let fake = folder.appendingPathComponent("mock-launchctl")
        let mock = """
        #!/bin/sh
        case "$1" in
          print) exit 1 ;;
          bootstrap) test "$FAIL" != "yes" ;;
          *) exit 2 ;;
        esac
        """
        try mock.write(to: fake, atomically: true, encoding: .utf8)
        try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: fake.path)
        func simulate(_ script: String, fail: Bool = false) throws {
            // No sudo, real launchctl or real system paths. Check the script and
            // exercise its staging, digest check and file handling as this user.
            let local = script.replacingOccurrences(of: "/Library/PrivilegedHelperTools", with: ".")
                .replacingOccurrences(of: "/Library/LaunchDaemons", with: ".")
                .replacingOccurrences(of: "/bin/launchctl", with: "./mock-launchctl")
                .replacingOccurrences(of: "-o root -g wheel ", with: "")
                .replacingOccurrences(of: "= \"$bin\" ]", with: "= \"\(HelperSpec.binary)\" ]")
            precondition(!local.contains("/bin/launchctl") && !local.contains("sudo "))
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/sh")
            proc.arguments = ["-c", local]
            proc.currentDirectoryURL = folder
            proc.environment = ["FAIL": fail ? "yes" : "no", "PATH": "/usr/bin:/bin"]
            try proc.run()
            proc.waitUntilExit()
            precondition(proc.terminationStatus == (fail ? 1 : 0), "installer simulation")
        }
        let job = folder.appendingPathComponent(HelperSpec.name + ".plist")
        let bin = folder.appendingPathComponent(HelperSpec.name)
        try simulate(setup, fail: true)
        precondition(!fileManager.fileExists(atPath: job.path) && !fileManager.fileExists(atPath: bin.path))
        try simulate(setup)
        let stored = try Data(contentsOf: bin)
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: job),
                                                              format: nil) as! [String: Any]
        precondition(stored == bytes)
        precondition(plist["ProgramArguments"] as? [String] == [HelperSpec.binary, String(getuid()), hash])
        try simulate(setup)
        try simulate(HelperClient.uninstallScript)
        precondition(!fileManager.fileExists(atPath: bin.path) && !fileManager.fileExists(atPath: job.path))
        precondition(start == PowerState.read())
        print("PASS: scoped arguments, signed payload, input checks, staged installation, rollback, replacement, removal")
    }
}
