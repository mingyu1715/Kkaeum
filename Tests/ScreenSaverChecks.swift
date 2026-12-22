import Foundation

@main
struct ScreenSaverChecks {
    @MainActor static func main() {
        var current: Int? = 120
        var managed = false
        var saved = 0
        var writes: [Int] = []
        var failRead = false
        var skipWrite = false
        let fake = ScreenSaver.Preferences(read: {
            if failRead { throw CocoaError(.fileReadUnknown) }
            return current
        }, forced: { managed }, write: { value in
            writes.append(value)
            if !skipWrite { current = value }
            return true
        }, saved: { saved }, save: { saved = $0 })
        let first = ScreenSaver(preferences: fake)
        precondition(first.enabled && first.detail.contains("2분") && writes.isEmpty && saved == 0)
        first.setEnabled(true)
        first.setEnabled(false)
        precondition(!first.enabled && writes == [0] && saved == 120)
        let second = ScreenSaver(preferences: fake)
        second.setEnabled(true)
        precondition(second.enabled && writes == [0, 120] && second.warning == nil)
        managed = true
        second.setEnabled(false)
        precondition(second.managed && second.warning != nil && writes.count == 2)
        managed = false
        failRead = true
        second.setEnabled(false)
        precondition(second.warning != nil && writes.count == 2)
        failRead = false
        skipWrite = true
        second.setEnabled(false)
        precondition(second.enabled && second.warning != nil && writes.count == 3)
        skipWrite = false
        saved = 0
        current = nil
        second.refresh()
        precondition(second.enabled && second.detail.contains("기본값") && writes.count == 3)
        second.setEnabled(false)
        second.setEnabled(true)
        precondition(current == 300 && writes.suffix(2) == [0,300])
        current = 73
        second.setEnabled(false)
        second.setEnabled(true)
        precondition(current == 73 && saved == 73)
        print("PASS: screen saver in-memory restore, managed policy, failed reads, readback mismatch and fallback")
    }
}
