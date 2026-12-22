import Foundation

enum HelperSpec {
    static let name = "local.kkaeum.SleepSwitch.Helper"
    static let binary = "/Library/PrivilegedHelperTools/" + name
    static let plist = "/Library/LaunchDaemons/" + name + ".plist"
    static let appID = "local.kkaeum.SleepSwitch"

    static func validHash(_ value: String) -> Bool {
        value.utf8.count == 40 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    static func requirement(id: String, hash: String) -> String {
        precondition(validHash(hash) && (id == name || id == appID))
        return "identifier \"\(id)\" and cdhash H\"\(hash)\""
    }

    static func arguments(for disabled: Bool) -> [String] {
        ["-a", "disablesleep", disabled ? "1" : "0"]
    }
}

// No shell, file names, environment or command text ever cross this interface.
@objc(KkaeumSleepService)
protocol SleepService {
    func ping(reply: @escaping (Bool) -> Void)
    func setSleepDisabled(_ disabled: Bool, reply: @escaping (Bool) -> Void)
}
