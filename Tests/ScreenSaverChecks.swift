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

        var seconds = 137
        var backup = 0
        var linkedWrites: [Int] = []
        var savedLinks: [Bool] = []
        var holds: [Bool] = []
        let isolated = ScreenSaver.Preferences(
            read: { seconds }, forced: { false },
            write: { seconds = $0; linkedWrites.append($0); return true },
            saved: { backup }, save: { backup = $0 }
        )
        let coupled = ScreenSaver(preferences: isolated, saveLink: { savedLinks.append($0) },
                                  holdDisplay: { holds.append($0); return true })
        coupled.sync(sleepDisabled: true)
        coupled.sync(sleepDisabled: false)
        precondition(!coupled.linked && !coupled.displayHeld && seconds == 137)
        precondition(linkedWrites.isEmpty && holds.isEmpty && savedLinks.isEmpty)

        coupled.setLinked(true, sleepDisabled: true)
        precondition(coupled.linked && coupled.displayHeld && holds.last == true)
        precondition(!coupled.enabled && seconds == 0 && backup == 137 && savedLinks == [true])
        coupled.sync(sleepDisabled: false)
        precondition(!coupled.displayHeld && holds.last == false)
        precondition(coupled.enabled && seconds == 137 && linkedWrites == [0, 137])

        coupled.sync(sleepDisabled: true)
        precondition(coupled.displayHeld && seconds == 0)
        coupled.sync(sleepDisabled: nil)
        precondition(coupled.linked && !coupled.displayHeld && holds.last == false)
        precondition(seconds == 0 && linkedWrites == [0, 137, 0])
        coupled.sync(sleepDisabled: true)
        precondition(coupled.displayHeld && holds.last == true)
        coupled.setLinked(false, sleepDisabled: true)
        precondition(!coupled.linked && !coupled.displayHeld && holds.last == false)
        precondition(seconds == 0 && savedLinks == [true, false])
        coupled.sync(sleepDisabled: false)
        precondition(seconds == 0 && linkedWrites == [0, 137, 0])

        var startupHolds: [Bool] = []
        let restarted = ScreenSaver(preferences: isolated, linked: true,
                                    holdDisplay: { startupHolds.append($0); return true })
        precondition(restarted.linked && !restarted.displayHeld && startupHolds.isEmpty)
        restarted.sync(sleepDisabled: true)
        precondition(restarted.displayHeld && startupHolds.last == true && seconds == 0)
        restarted.sync(sleepDisabled: false)
        precondition(!restarted.displayHeld && startupHolds.last == false && seconds == 137)

        var attemptedHold = false
        let unavailable = ScreenSaver(preferences: isolated, holdDisplay: { requested in
            if requested { attemptedHold = true }
            return !requested
        })
        unavailable.setLinked(true, sleepDisabled: true)
        precondition(attemptedHold && !unavailable.displayHeld && unavailable.linkWarning != nil)
        print("PASS: independent mode, linked display and saver, interval restore, unknown state, unlink, relaunch and hold failure")
    }
}
