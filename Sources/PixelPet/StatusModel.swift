import Foundation
import Observation
import PetCore

/// What the status panel shows; AgentMonitor keeps it current.
@MainActor
@Observable
final class StatusModel {
    var sessions = SessionList(claude: [], codex: [], now: Date())
    var showFinished = false
    var expandedID: String?
    @ObservationIgnored var revealOnOpen: String?
    @ObservationIgnored var onActivated: (() -> Void)?
    var maxHeight: CGFloat = 640
    /// Opening the card returns the scroll position to the first waiting session.
    var opening = 0
    @ObservationIgnored var onResize: (() -> Void)?
    var period = UsageLimits.Period.fiveHour
    var limits: UsageLimits?
    var codexLimits: UsageLimits?
    /// Codex is followed (setting on): show its limits alongside Claude’s.
    var codexEnabled = false
    /// The next call within the hour, when calendar reminders are on.
    var nextMeeting: Meeting?
    var isProbing = false
    var hooksConnected = false
    var now = Date()
    /// Work without a break so far, when the reminder is near (nil otherwise).
    @ObservationIgnored var breakWorked: ((Date) -> TimeInterval?)?
    @ObservationIgnored var onRefreshLimits: (() -> Void)?
}
