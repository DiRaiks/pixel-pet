import Foundation
import Testing
@testable import PetCore

@Suite struct SessionListTests {
    let now = Date(timeIntervalSince1970: 100)

    private func session(_ id: String, _ status: AgentSession.Status, age: Double = 1) -> AgentSession {
        var s = AgentSession(id: id, firstSeenAt: now.addingTimeInterval(-60), lastEventAt: now)
        s.status = status
        let date = now.addingTimeInterval(-age)
        switch status {
        case .waiting: s.waitingSince = date
        case .failed: s.failedAt = date
        case .idle: s.finishedAt = date
        case .working: s.workingSince = date
        }
        return s
    }

    @Test func onlyOldestWaitGetsQuickActionsByDefault() {
        let working = session("work", .working)
        let list = SessionList(claude: [session("new", .waiting), working],
                               codex: [session("old", .waiting, age: 20)], now: now)
        #expect(list.focusID == "codex-old")
        #expect(list.waitingCount == 2)
        #expect(SessionList(claude: [working], codex: [], now: now).focusID == nil)
    }

    @Test func mergesSourcesByUrgencyAndSeparatesCompletedTurns() {
        var question = session("old", .waiting, age: 30)
        question.waitingFor = .question
        var permission = session("new", .waiting)
        permission.waitingFor = .permission
        var idle = session("idle", .idle)
        idle.finishedAt = nil
        let claude = [idle, permission, session("done", .idle), session("work", .working)]
        let codex = [session("failed", .failed), question, session("past", .failed, age: 30)]
        let list = SessionList(claude: claude, codex: codex, now: now)
        #expect(list.waitingCount == 2)
        #expect(list.rows.map(\.session.id) == ["old", "new", "failed", "work", "past", "idle"])
        #expect(list.rows.first?.source == .codex)
        #expect(list.finished.map(\.session.id) == ["done"])
        let later = SessionList(claude: claude, codex: codex, now: now.addingTimeInterval(PetBrain.errorWindow))
        #expect(later.rows[2].session.id == "work")
    }

    @Test func tiesAreStableAndTheSameIDFromTwoSourcesIsDistinct() {
        let wait = session("same", .waiting)
        let list = SessionList(claude: [wait], codex: [wait], now: now)
        #expect(list.rows.map(\.source) == [.claude, .codex])
        #expect(Set(list.rows.map(\.id)).count == 2)
        #expect(list == SessionList(claude: [wait], codex: [wait], now: now.addingTimeInterval(1)))
    }

    @Test func countIncludesEveryWaitEvenWhenBothStacksOverflow() {
        let waits = (0..<6).map { session(String($0), .waiting) }
        let list = SessionList(claude: waits, codex: waits, now: now)
        #expect(list.waitingCount == 12)
        #expect(Set(list.rows.map(\.id)).count == 12)
        #expect(list.finished.isEmpty)
    }
}
