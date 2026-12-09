import Foundation

/// Pauses playback after a chosen time (the player's settings menu).
final class SleepTimer {
    static let shared = SleepTimer()
    static let minuteChoices = [15, 30, 45, 60, 90]

    private var timer: Timer?
    private var fireDate: Date?

    var minutesLeft: Int? {
        guard let fireDate, fireDate > Date() else {
            return nil
        }
        return Int((fireDate.timeIntervalSinceNow / 60).rounded(.up))
    }

    func start(minutes: Int, onFire: @escaping () -> Void) {
        cancel()
        let interval = TimeInterval(minutes * 60)
        fireDate = Date().addingTimeInterval(interval)
        timer = Timer.scheduledTimer(
            withTimeInterval: interval,
            repeats: false
        ) { [weak self] _ in
            self?.cancel()
            onFire()
        }
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        fireDate = nil
    }
}
