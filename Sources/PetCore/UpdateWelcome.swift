/// Only the first window at launch may wait for AppKit to report visibility.
/// A hidden pet, a sleeping screen or an interruption ends the welcome for this version.
public struct UpdateWelcome: Sendable {
    public enum Decision: Sendable { case play, skip }
    public static let timeout = 2.0
    private var deadline: Double?

    public init(now: Double) {
        deadline = now + Self.timeout
    }

    /// The visibility observer and the timeout share one decision, using monotonic time.
    public mutating func resolve(_ visibility: ReactionVisibility, eligible: Bool, now: Double) -> Decision? {
        guard let deadline else { return nil }
        let allowed = eligible && now < deadline && visibility != .dimmed
        if allowed && visibility == .hidden { return nil }
        self.deadline = nil
        return allowed ? .play : .skip
    }
}
