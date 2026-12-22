import Foundation
import Security
import CryptoKit

enum HelperClient {
    static var installed: Bool {
        FileManager.default.fileExists(atPath: HelperSpec.plist) &&
        FileManager.default.isExecutableFile(atPath: HelperSpec.binary)
    }

    // The release app and the service independently pin their peer's CodeDirectory.
    static func appHash() throws -> String {
        var code: SecCode?
        var information: CFDictionary?
        var staticCode: SecStaticCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation),
                                            &information) == errSecSuccess,
              let values = information as? [String: Any],
              values[kSecCodeInfoIdentifier as String] as? String == HelperSpec.appID,
              let data = values[kSecCodeInfoUnique as String] as? Data else { throw SleepError.install }
        let hash = data.map { String(format: "%02x", $0) }.joined()
        guard HelperSpec.validHash(hash) else { throw SleepError.install }
        return hash
    }

    static func request(_ newValue: Bool? = nil) async throws {
        guard installed else { throw SleepError.missingHelper }
        let connection = NSXPCConnection(machServiceName: HelperSpec.name, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: SleepService.self)
        connection.setCodeSigningRequirement(HelperSpec.requirement(id: HelperSpec.name,
                                                                   hash: HelperIdentity.hash))
        defer { connection.invalidate() }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let result = Reply(continuation)
            connection.invalidationHandler = { result.finish(.failure(SleepError.connection)) }
            connection.interruptionHandler = { result.finish(.failure(SleepError.connection)) }
            connection.resume()
            DispatchQueue.global().asyncAfter(deadline: .now() + 8) {
                result.finish(.failure(SleepError.connection))
            }
            guard let proxy = connection.remoteObjectProxyWithErrorHandler({ _ in
                result.finish(.failure(SleepError.connection))
            }) as? SleepService else { return result.finish(.failure(SleepError.connection)) }
            if let newValue {
                proxy.setSleepDisabled(newValue) { ok in
                    result.finish(ok ? .success(()) : .failure(SleepError.writeFailed))
                }
            } else {
                proxy.ping { ok in
                    result.finish(ok ? .success(()) : .failure(SleepError.connection))
                }
            }
        }
    }

    private final class Reply: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Void, Error>?

        init(_ continuation: CheckedContinuation<Void, Error>) { self.continuation = continuation }

        func finish(_ result: Result<Void, Error>) {
            lock.lock()
            let current = continuation
            continuation = nil
            lock.unlock()
            current?.resume(with: result)
        }
    }

    static func installScript(payload: Data, uid: uid_t, hash: String) throws -> String {
        guard uid > 0, HelperSpec.validHash(hash),
              SHA256.hash(data: payload).map({ String(format: "%02x", $0) }).joined() == HelperIdentity.digest
        else { throw SleepError.install }
        let name = HelperSpec.name
        let plist: [String: Any] = [
            "Label": name, "ProgramArguments": [HelperSpec.binary, String(uid), hash],
            "MachServices": [name: true], "ProcessType": "Background", "UserName": "root"
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        // Only constant paths, hex and base64 are interpolated. The root shell
        // never executes a program or sources a script from a user-writable path.
        return """
        set -eu
        umask 077
        bin=\(HelperSpec.binary)
        job=\(HelperSpec.plist)
        service=system/\(name)
        [ ! -L /Library/PrivilegedHelperTools ] || exit 1
        if [ ! -d /Library/PrivilegedHelperTools ]; then
          /usr/bin/install -d -o root -g wheel -m 1755 /Library/PrivilegedHelperTools
        fi
        t=$(/usr/bin/mktemp -d /Library/PrivilegedHelperTools/.kkaeum.XXXXXXXX)
        cleanup() {
          /bin/rm -f "$t/new" "$t/job" "$t/previous" "$t/previous.plist"
          /bin/rmdir "$t"
        }
        trap cleanup EXIT
        printf '%s' '\(payload.base64EncodedString())' | /usr/bin/base64 -D > "$t/new"
        printf '%s' '\(data.base64EncodedString())' | /usr/bin/base64 -D > "$t/job"
        [ "$(/usr/bin/openssl dgst -sha256 -r "$t/new" | /usr/bin/cut -d ' ' -f 1)" = '\(HelperIdentity.digest)' ]
        /usr/bin/codesign --verify --strict -R='\(HelperSpec.requirement(id: name, hash: HelperIdentity.hash))' "$t/new"
        /usr/bin/plutil -lint "$t/job" >/dev/null
        [ ! -L "$bin" ] && [ ! -L "$job" ] || exit 1
        if [ -e "$job" ] || [ -e "$bin" ]; then
          [ -f "$job" ] && [ -f "$bin" ] || exit 1
          [ "$(/usr/bin/plutil -extract Label raw "$job")" = '\(name)' ]
          [ "$(/usr/bin/plutil -extract ProgramArguments.0 raw "$job")" = "$bin" ]
          /bin/cp -p "$bin" "$t/previous"
          /bin/cp -p "$job" "$t/previous.plist"
        fi
        if /bin/launchctl print "$service" >/dev/null 2>&1; then
          [ -f "$t/previous" ] || exit 1
          /bin/launchctl bootout "$service"
        fi
        if /usr/bin/install -o root -g wheel -m 755 "$t/new" "$bin" &&
           /usr/bin/install -o root -g wheel -m 644 "$t/job" "$job" &&
           /bin/launchctl bootstrap system "$job"; then
          exit 0
        fi
        if [ -f "$t/previous" ]; then
          /bin/mv -f "$t/previous" "$bin"
          /bin/mv -f "$t/previous.plist" "$job"
          /bin/launchctl bootstrap system "$job"
        else
          /bin/rm -f "$bin" "$job"
        fi
        exit 1
        """
    }

    static let uninstallScript = """
    set -eu
    bin=\(HelperSpec.binary)
    job=\(HelperSpec.plist)
    [ "$(/usr/bin/plutil -extract Label raw "$job")" = '\(HelperSpec.name)' ]
    [ "$(/usr/bin/plutil -extract ProgramArguments.0 raw "$job")" = "$bin" ]
    if /bin/launchctl print system/\(HelperSpec.name) >/dev/null 2>&1; then
      /bin/launchctl bootout system/\(HelperSpec.name)
    fi
    /bin/rm -f "$job" "$bin"
    """

    static func configure(install: Bool) async throws {
        let script: String
        if install {
            guard let url = Bundle.main.url(forResource: "KkaeumHelper", withExtension: "bin") else {
                throw SleepError.install
            }
            script = try installScript(payload: Data(contentsOf: url), uid: getuid(), hash: appHash())
        } else {
            script = uninstallScript
        }
        let prompt = install
            ? "깨움 전용 도우미를 설치합니다. 이 앱에서 Mac의 잠자기 방지만 켜고 끌 수 있습니다."
            : "깨움 전용 도우미를 삭제합니다. 현재 잠자기 설정은 유지됩니다."
        try await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", """
            on run argv
                try
                    do shell script (item 1 of argv) with administrator privileges with prompt (item 2 of argv)
                    return "ok"
                on error number -128
                    return "cancelled"
                end try
            end run
            """, script, prompt]
            let output = Pipe()
            process.standardOutput = output
            try process.run()
            let answer = String(decoding: output.fileHandleForReading.readDataToEndOfFile(),
                                as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            process.waitUntilExit()
            if answer == "cancelled" { throw SleepError.cancelled }
            guard process.terminationStatus == 0, answer == "ok" else { throw SleepError.install }
        }.value
        if install { try await request() }
    }
}
