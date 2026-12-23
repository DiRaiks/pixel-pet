import Foundation

/// One block in the stack next to the pet.
public struct AgentCube: Equatable, Sendable {
    public enum Status: Sendable { case idle, working, waiting, failed, done }
    public var status: Status
    public var subagents: Int
    public init(status: Status, subagents: Int) {
        self.status = status
        self.subagents = subagents
    }
}

/// Turns the session list into what the pet shows. Pure, so priorities are easy to test.
public enum PetBrain {
    public static let stackCapacity = 5
    public static let errorWindow: TimeInterval = 3
    public static let doneFlash: TimeInterval = 1.5

    public static func baseState(for sessions: [AgentSession], limits: UsageLimits? = nil, now: Date) -> PetState {
        if sessions.contains(where: { isFreshFailure($0, now) }) { return .error }
        let waiting = sessions.filter { $0.status == .waiting }
        if !waiting.isEmpty {
            // A permission to grant beats a question to answer: that's the one to act on.
            return waiting.contains { $0.waitingFor != .question } ? .alert : .question
        }
        let current = limits?.current(at: now)
        let working = sessions.contains { $0.status == .working }
        // Agents still at work means the limit didn't stop them (extra usage, a stale reading).
        if current?.isSpent == true, !working { return .exhausted }
        if current?.isLow == true { return .lowLimit }
        if sessions.contains(where: { $0.status == .working }) { return .working }
        return .idle
    }

    /// The last slot becomes an ellipsis on overflow. Keep the whole column for strain and glances,
    /// moving only hidden waits and the blocks they replace. Earlier peers keep their places.
    static func stackOrder(_ sessions: [AgentSession]) -> [AgentSession] {
        guard sessions.count > stackCapacity else { return sessions }
        let visible = 0..<(stackCapacity - 1)
        let hiddenWaits = sessions.indices.dropFirst(visible.count).lazy.filter { sessions[$0].status == .waiting }
        let slots = [AgentSession.Status.idle, .working, .failed].flatMap { status in
            visible.reversed().filter { sessions[$0].status == status }
        }
        let incoming = Array(hiddenWaits.prefix(slots.count))
        var result = sessions
        for (slot, index) in zip(slots.prefix(incoming.count).sorted(), incoming) {
            result.swapAt(slot, index)
        }
        return result
    }

    public static func cubes(for sessions: [AgentSession], now: Date) -> [AgentCube] {
        stackOrder(sessions).map { s in
            let status: AgentCube.Status
            switch s.status {
            case .working: status = .working
            case .waiting: status = .waiting
            case .failed: status = .failed
            case .idle:
                let flashing = s.finishedAt.map { now.timeIntervalSince($0) < doneFlash } ?? false
                status = flashing ? .done : .idle
            }
            return AgentCube(status: status, subagents: s.subagents.count)
        }
    }

    /// When the picture changes without a new event (error window or done flash ends).
    public static func nextChange(for sessions: [AgentSession], now: Date) -> Date? {
        let expiries = sessions.flatMap { s -> [Date] in
            [s.failedAt.map { $0.addingTimeInterval(errorWindow) }, s.finishedAt.map { $0.addingTimeInterval(doneFlash) }]
                .compactMap { $0 }
        }
        return expiries.filter { $0 > now }.min()
    }

    /// Keep the cause of a home signal in the state so both the frame cache and clicks change with it.
    public static func homeState(for base: PetState, doNotDisturb: Bool, meetingNow: Bool = false) -> PetState {
        if base == .touchKey { return .touchKeyHome }
        if base == .error { return .homeError }
        if doNotDisturb { return .burrowed }
        if base == .alert { return .homeAlert }
        if base == .question { return .homeQuestion }
        if meetingNow || base == .meetingNow { return .homeMeeting }
        switch base {
        case .working: return .homeWork
        case .sleep: return .homeSleep
        default: return .burrowed
        }
    }

    public static func homeReaction(to oneShot: PetState, doNotDisturb: Bool) -> PetState? {
        guard !doNotDisturb else { return nil }
        return oneShot == .celebrate || oneShot == .flip ? .homeDone : .peek
    }

    /// With nothing going on and the user away for a while, the pet dozes off.
    public static func restState(mood: PetState, userIdle: TimeInterval, sleepAfter: TimeInterval) -> PetState {
        guard mood == .idle, sleepAfter > 0, userIdle >= sleepAfter else { return mood }
        return .sleep
    }

    public static func subagentCount(_ sessions: [AgentSession]) -> Int {
        sessions.reduce(0) { $0 + $1.subagents.count }
    }

    public static func activeCount(_ sessions: [AgentSession]) -> Int {
        sessions.filter { $0.status == .working || $0.status == .waiting }.count
    }

    /// How hard the pet works at the keyboard, from the blocks working right now (Claude Code and Codex
    /// together): 0 for one, 1 for 2–3, 2 for 4–5, 3 for 6 or more.
    public static func strain(_ cubes: [AgentCube]) -> Int {
        switch cubes.filter({ $0.status == .working }).count {
        case ...1: 0
        case 2...3: 1
        case 4...5: 2
        default: 3
        }
    }

    static func isFreshFailure(_ s: AgentSession, _ now: Date) -> Bool {
        s.status == .failed && (s.failedAt.map { now.timeIntervalSince($0) < errorWindow } ?? false)
    }
}
