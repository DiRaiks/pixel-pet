import Foundation

/// Snapshot for the status card. The row clocks can tick without re-sorting either registry.
public struct SessionList: Equatable, Sendable {
    public struct Row: Identifiable, Equatable, Sendable {
        public enum Source: String, Sendable { case claude, codex }
        public let source: Source
        public let session: AgentSession
        public var id: String { source.rawValue + "-" + session.id }

        fileprivate enum Priority: Int { case waiting, freshError, working, pastError, idle, finished }

        fileprivate func priority(at now: Date) -> Priority {
            switch session.status {
            case .waiting: .waiting
            case .failed: PetBrain.isFreshFailure(session, now) ? .freshError : .pastError
            case .working: .working
            case .idle: session.finishedAt == nil ? .idle : .finished
            }
        }

        fileprivate func precedes(_ other: Row, at now: Date) -> Bool {
            let mine = priority(at: now), theirs = other.priority(at: now)
            if mine != theirs { return mine.rawValue < theirs.rawValue }
            if mine == .waiting {
                let start = session.waitingSince ?? session.firstSeenAt
                let otherStart = other.session.waitingSince ?? other.session.firstSeenAt
                if start != otherStart { return start < otherStart }
            }
            return (session.firstSeenAt, session.id, source.rawValue)
                < (other.session.firstSeenAt, other.session.id, other.source.rawValue)
        }
    }

    public let rows: [Row]
    public let finished: [Row]
    public let waitingCount: Int

    public init(claude: [AgentSession], codex: [AgentSession], now: Date) {
        let all = claude.map { Row(source: .claude, session: $0) } + codex.map { Row(source: .codex, session: $0) }
        let sorted = all.sorted { $0.precedes($1, at: now) }
        let split = sorted.firstIndex { $0.priority(at: now) == .finished } ?? sorted.endIndex
        rows = Array(sorted[..<split])
        finished = Array(sorted[split...])
        waitingCount = rows.prefix { $0.session.status == .waiting }.count
    }
}
