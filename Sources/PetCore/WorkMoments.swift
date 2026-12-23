import Foundation

/// How long the agents have been at it, shown by what piles up on the desk.
public enum WorkStage: Int, Comparable, Sendable {
    case fresh, mug, headband

    public static let mugAfter: TimeInterval = 10 * 60
    public static let headbandAfter: TimeInterval = 30 * 60

    /// `worked`: active work so far in the current work session (see `WorkSession`).
    public static func stage(worked: TimeInterval?) -> WorkStage {
        guard let worked else { return .fresh }
        return worked >= headbandAfter ? .headband : worked >= mugAfter ? .mug : .fresh
    }

    /// When the next prop appears if the work goes on, so the monitor can wake up for it.
    public static func nextChange(worked: TimeInterval?, now: Date) -> Date? {
        guard let worked else { return nil }
        return [mugAfter, headbandAfter].first { $0 > worked }.map { now.addingTimeInterval($0 - worked) }
    }

    public static func < (a: WorkStage, b: WorkStage) -> Bool { a.rawValue < b.rawValue }
}

/// A stretch of work across many turns: the time the pet spends typing (any agent working), with pauses
/// of up to `grace` between turns (reading the answer, writing the next message, answering a question)
/// neither counted nor ending it. A longer break starts a new session with a clean desk.
public struct WorkSession: Sendable {
    public static let grace: TimeInterval = 10 * 60

    private var accumulated: TimeInterval = 0
    private var workingSince: Date?
    private var stoppedAt: Date?

    public init() {}

    /// Called with every refresh; only changes between working and not matter.
    public mutating func update(working: Bool, now: Date) {
        if working {
            guard workingSince == nil else { return }
            if let stoppedAt, now.timeIntervalSince(stoppedAt) > Self.grace { accumulated = 0 }
            workingSince = now
            stoppedAt = nil
        } else if let since = workingSince {
            accumulated += now.timeIntervalSince(since)
            workingSince = nil
            stoppedAt = now
        }
    }

    public func worked(now: Date) -> TimeInterval {
        if workingSince == nil, let stoppedAt, now.timeIntervalSince(stoppedAt) > Self.grace { return 0 }
        return accumulated + (workingSince.map { now.timeIntervalSince($0) } ?? 0)
    }

    /// When the next prop appears, if the work goes on; nil during a pause.
    public func nextChange(now: Date) -> Date? {
        workingSince == nil ? nil : WorkStage.nextChange(worked: worked(now: now), now: now)
    }
}

/// Short pauses depend on the desk. Changes in agent blocks get a separate glance.
public enum WorkMoments {
    public static let pool: [PetState] = [.workSip, .workStretch, .workThink, .workRush]
    /// Short tasks still get their first pause. Leave more space between later ones.
    public static let firstRange: ClosedRange<TimeInterval> = 45...120
    public static let range: ClosedRange<TimeInterval> = 75...150
    /// A look over at the blocks at most this often.
    public static let glanceCooldown: TimeInterval = 8

    public static func delay(first: Bool = false) -> TimeInterval { Double.random(in: first ? firstRange : range) }

    /// A moment other than the last one; `roll` is any random number.
    public static func pick(after last: PetState?, roll: Int, stage: WorkStage = .mug, mugVisible: Bool = true) -> PetState {
        // A simplified ×2 desk can hide the mug even late in a session.
        let choices = pool.map { moment -> PetState in
            if moment == .workSip && (stage == .fresh || !mugVisible) { return .workReadLine }
            if moment == .workRush && stage == .headband { return .workExhale }
            return moment
        }.filter { $0 != last }
        return choices[abs(roll % choices.count)]
    }

    /// Worth a look: an agent on this side finished, failed, started waiting or working, or a new one joined
    /// the others. Not: subagents, the green flash fading, a session dropping off (the blocks after it then
    /// move down a slot, so slots are only compared while the count stays the same), or the first blocks
    /// showing up at launch.
    public static func noticeable(old: [AgentCube], new: [AgentCube]) -> Bool {
        guard !old.isEmpty else { return false }
        if new.count > old.count { return true }
        guard new.count == old.count else { return false }
        return zip(old, new).contains { before, after in
            guard before.status != after.status else { return false }
            switch after.status {
            case .done, .failed, .waiting: return true
            case .working: return before.status == .idle || before.status == .done
            case .idle: return false
            }
        }
    }
}

extension PetState {
    /// At the keyboard: typing and its moments. These show the desk props.
    public var isAtDesk: Bool {
        switch self {
        case .working, .workSip, .workReadLine, .workStretch, .workThink, .workRush, .workExhale,
             .glanceLeft, .glanceRight, .hopDesk, .purrDesk, .spawnDesk, .recallDesk: true
        default: false
        }
    }

    /// A moment played over a typing pet: the version that stays at the keyboard, where there is one.
    public func atDesk(over rest: PetState) -> PetState {
        guard rest.isAtDesk else { return self }
        switch self {
        case .hop: return .hopDesk
        case .purr: return .purrDesk
        case .spawn: return .spawnDesk
        case .recall: return .recallDesk
        default: return self
        }
    }
}

/// Subagent copies popping out and coming back, without flicker: a spawn at most every `cooldown` seconds,
/// and a recall only after a spawn was shown and the subagents ran at least `minimumRun` seconds (counts
/// cleared by bookkeeping, like a new prompt, don't call anything back).
public struct SubagentMoments: Sendable {
    public static let cooldown: TimeInterval = 30
    public static let minimumRun: TimeInterval = 5

    private var last = 0
    private var spawnedAt: Date?
    private var lastShown = Date.distantPast

    public init() {}

    /// Takes the count without showing anything (catch-up, launch).
    public mutating func prime(count: Int) { last = count }

    public mutating func update(count: Int, now: Date) -> PetState? {
        defer { last = count }
        if count > last {
            guard now.timeIntervalSince(lastShown) >= Self.cooldown else { return nil }
            lastShown = now
            spawnedAt = now
            return .spawn
        }
        guard last > 0, count == 0, let spawned = spawnedAt else { return nil }
        spawnedAt = nil
        guard now.timeIntervalSince(spawned) >= Self.minimumRun else { return nil }
        lastShown = now
        return .recall
    }
}

/// Which break the pet takes when it fidgets idle, and whether a big finished task earns a hookah.
public enum Breaks {
    /// Share of idle fidgets that are a hookah (when allowed), and of hookahs that end in a big cloud.
    public static let hookahShare = 4
    public static let cloudShare = 4
    /// Share of big finished tasks followed by a hookah break.
    public static let afterBigTaskShare = 3

    /// `roll` and `cloudRoll` are any random numbers. A third roll over (LM instead catches a drop on his
    /// diamond or melts into a puddle, about half and half), a sixth sneeze, the rest yawn.
    public static func fidget(hookahAllowed: Bool, roll: Int, cloudRoll: Int, lidMan: Bool = false) -> PetState {
        if hookahAllowed, abs(roll) % hookahShare == 0 { return hookah(cloudRoll: cloudRoll) }
        switch abs(roll) % 6 {
        case 1, 4: return lidMan ? ((abs(roll) / 3) % 2 == 0 ? .drip : .melt) : .tumble
        case 5: return .sneeze
        default: return .yawn
        }
    }

    public static func hookah(cloudRoll: Int) -> PetState {
        abs(cloudRoll) % cloudShare == 0 ? .hookahCloud : .hookah
    }
}
