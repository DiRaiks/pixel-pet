import Foundation

/// Snapshot for the status card. The row clocks can tick without re-sorting either registry.
public struct SessionList: Equatable, Sendable {
    public struct Row: Identifiable, Equatable, Sendable {
        public enum Source: String, Sendable { case claude, codex }
        public let source: Source
        public let session: AgentSession
        public let target: SessionTarget
        public let shortPath: String?
        public let shortID: String?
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
    /// The oldest wait across both providers gets the quick action.
    public var focusID: String? { waitingCount > 0 ? rows.first?.id : nil }

    public func row(id: String) -> Row? {
        rows.first { $0.id == id } ?? finished.first { $0.id == id }
    }

    public init(claude: [AgentSession], codex: [AgentSession], now: Date, paths: SessionPaths = .always) {
        let sessions = claude.map { (Row.Source.claude, $0) } + codex.map { (Row.Source.codex, $0) }
        let targets = sessions.map { SessionTarget(sessionID: $1.id, cwd: $1.cwd, host: $1.host) }
        let groups = Dictionary(grouping: targets) { AgentSession.projectName(for: $0.path) }
        let all = zip(sessions, targets).map { pair, target in
            let peers = groups[AgentSession.projectName(for: target.path)] ?? []
            let labels = target.labels(among: peers, mode: paths)
            return Row(source: pair.0, session: pair.1, target: target, shortPath: labels.path, shortID: labels.id)
        }
        let sorted = all.sorted { $0.precedes($1, at: now) }
        let split = sorted.firstIndex { $0.priority(at: now) == .finished } ?? sorted.endIndex
        rows = Array(sorted[..<split])
        finished = Array(sorted[split...])
        waitingCount = rows.prefix { $0.session.status == .waiting }.count
    }
}
