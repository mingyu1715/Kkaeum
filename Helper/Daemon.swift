import Foundation
import Darwin

final class Helper: NSObject, NSXPCListenerDelegate, SleepService {
    let allowedUID: uid_t
    let requirement: String
    private let queue = DispatchQueue(label: "local.kkaeum.serial", qos: .default)
    private let expiry: DispatchSourceTimer
    private var deadline = DispatchWallTime.distantFuture

    init(uid: uid_t, hash: String) {
        allowedUID = uid
        requirement = HelperSpec.requirement(id: HelperSpec.appID, hash: hash)
        expiry = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        super.init()
        expiry.setEventHandler { [weak self] in
            guard let self else { return }
            // A previous deadline may have fired while a request held this queue.
            if DispatchWallTime.now() < self.deadline {
                self.expiry.schedule(wallDeadline: self.deadline, leeway: .milliseconds(100))
                return
            }
            Darwin._exit(EXIT_SUCCESS)
        }
        resetTimer()
        expiry.resume()
    }

    private func resetTimer() {
        deadline = .now() + .seconds(20)
        expiry.schedule(wallDeadline: deadline, leeway: .milliseconds(100))
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard connection.effectiveUserIdentifier == allowedUID else { return false }
        connection.setCodeSigningRequirement(requirement)
        connection.exportedInterface = NSXPCInterface(with: SleepService.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func ping(reply: @escaping (Bool) -> Void) {
        queue.async {
            defer { self.resetTimer() }
            reply(geteuid() == 0 && PowerState.read() != nil)
        }
    }

    func setSleepDisabled(_ disabled: Bool, reply: @escaping (Bool) -> Void) {
        queue.async {
            defer { self.resetTimer() }
            guard geteuid() == 0, let old = PowerState.read() else { return reply(false) }
            guard old != disabled else { return reply(true) }
            let command = Process()
            command.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            command.arguments = HelperSpec.arguments(for: disabled)
            command.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LC_ALL": "C"]
            command.currentDirectoryURL = URL(fileURLWithPath: "/")
            command.standardInput = FileHandle.nullDevice
            command.standardOutput = FileHandle.nullDevice
            command.standardError = FileHandle.nullDevice
            do {
                try command.run()
                let timeout = DispatchWorkItem {
                    if command.isRunning { command.terminate() }
                }
                DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
                command.waitUntilExit()
                timeout.cancel()
                reply(command.terminationReason == .exit && command.terminationStatus == 0)
            } catch {
                reply(false)
            }
        }
    }
}

@main
struct Daemon {
    static func main() {
        let args = CommandLine.arguments
        guard geteuid() == 0, args.count == 3, let uid = uid_t(args[1]),
              uid != 0, HelperSpec.validHash(args[2]) else { exit(64) }
        let helper = Helper(uid: uid, hash: args[2])
        let listener = NSXPCListener(machServiceName: HelperSpec.name)
        listener.delegate = helper
        listener.resume()
        withExtendedLifetime((listener, helper)) { dispatchMain() }
    }
}
