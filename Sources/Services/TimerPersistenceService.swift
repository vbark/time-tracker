import Foundation

/// Persists running timer state to UserDefaults so it survives app restarts.
/// On launch, checks if a timer was running and restores the original start time.
struct TimerPersistenceService {
    private static let isRunningKey = "timer_isRunning"
    private static let startTimeKey = "timer_startTime"

    let defaults: UserDefaults

    /// Save the running timer's start.
    func save(startTime: Date) {
        defaults.set(true, forKey: Self.isRunningKey)
        defaults.set(startTime, forKey: Self.startTimeKey)
    }

    /// The original start time if a timer was running, nil otherwise.
    func restore() -> Date? {
        guard defaults.bool(forKey: Self.isRunningKey) else { return nil }
        return defaults.object(forKey: Self.startTimeKey) as? Date
    }

    /// Clear persisted timer state. Call when timer stops.
    func clear() {
        defaults.removeObject(forKey: Self.isRunningKey)
        defaults.removeObject(forKey: Self.startTimeKey)
    }
}
