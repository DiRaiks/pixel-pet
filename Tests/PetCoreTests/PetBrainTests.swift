import Foundation
import Testing
@testable import PetCore

@Suite struct PetBrainTests {
    let now = Date(timeIntervalSince1970: 2_000_000)

    func session(_ id: String, _ status: AgentSession.Status, failedAgo: Double? = nil, finishedAgo: Double? = nil,
                 subagents: Set<String> = []) -> AgentSession {
        var s = AgentSession(id: id, firstSeenAt: now, lastEventAt: now)
        s.status = status
        s.failedAt = failedAgo.map { now.addingTimeInterval(-$0) }
        s.finishedAt = finishedAgo.map { now.addingTimeInterval(-$0) }
        s.subagents = subagents
        return s
    }

    @Test func idleWithoutSessions() {
        #expect(PetBrain.baseState(for: [], now: now) == .idle)
    }

    @Test func priorityErrorThenAlertThenWorking() {
        let working = session("w", .working), waiting = session("q", .waiting), failed = session("f", .failed, failedAgo: 1)
        #expect(PetBrain.baseState(for: [working], now: now) == .working)
        #expect(PetBrain.baseState(for: [working, waiting], now: now) == .alert)
        #expect(PetBrain.baseState(for: [working, waiting, failed], now: now) == .error)
    }

    @Test func finishAndCallCannotHideAWaitingAgentOrChangeItsClick() {
        var question = session("ask", .waiting)
        question.waitingFor = .question
        let permission = session("permit", .waiting)
        let finished = session("done", .idle, finishedAgo: 0)
        for (sessions, desk, home) in [
            ([finished, question], PetState.question, PetState.homeQuestion),
            ([question, finished, permission], .alert, .homeAlert),
            ([permission, question, finished], .alert, .homeAlert)
        ] {
            let mood = PetBrain.baseState(for: sessions, now: now)
            #expect(mood == desk)
            #expect(PetBrain.homeState(for: mood, doNotDisturb: false, meetingNow: true) == home)
            for pose in [desk, home] {
                var player = PetPlayer(base: pose)
                let celebrated = player.react(.celebrate, reduceMotion: false)
                #expect(!celebrated && player.state == pose)
                #expect(PetClick(visible: player.state, hasParcel: true) == .waiting)
            }
        }
    }

    @Test func errorFadesAfterWindow() {
        let failed = session("f", .failed, failedAgo: PetBrain.errorWindow + 0.1)
        #expect(PetBrain.baseState(for: [failed], now: now) == .idle)
    }

    @Test func cubesReflectStatusesAndDoneFlash() {
        let cubes = PetBrain.cubes(for: [
            session("a", .working, subagents: ["x", "y"]),
            session("b", .idle, finishedAgo: 0.5),
            session("c", .idle, finishedAgo: 10),
            session("d", .failed, failedAgo: 100),
        ], now: now)
        #expect(cubes == [AgentCube(status: .working, subagents: 2), AgentCube(status: .done, subagents: 0),
                          AgentCube(status: .idle, subagents: 0), AgentCube(status: .failed, subagents: 0)])
    }

    @Test(arguments: [1, 5]) func smallStacksKeepTheirSlots(count: Int) {
        var sessions = (0..<count).map { session(String($0), .idle) }
        sessions[count - 1].status = .waiting
        #expect(PetBrain.stackOrder(sessions) == sessions)
    }

    @Test func overflowReplacesIdleThenWorkingWithoutMovingOtherBlocks() {
        let sessions = [session("a", .working), session("b", .idle), session("c", .failed, failedAgo: 1),
                        session("d", .working), session("e", .waiting), session("f", .waiting)]
        let one = Array(sessions.prefix(5)) + [session("g", .idle)]
        #expect(PetBrain.stackOrder(one).prefix(4).map(\.id) == ["a", "e", "c", "d"])
        #expect(PetBrain.stackOrder(sessions).prefix(4).map(\.id) == ["a", "e", "c", "f"])
        #expect(PetBrain.baseState(for: sessions, now: now) == .error)
        #expect(PetBrain.activeCount(sessions) == 4)
    }

    @Test func twelveSessionsKeepAllWorkAndTheFirstFourWaits() {
        let sessions = (0..<12).map { session(String($0), $0 < 6 ? .working : .waiting) }
        let order = PetBrain.stackOrder(sessions)
        #expect(order.prefix(4).map(\.id) == ["6", "7", "8", "9"])
        #expect(order.map(\.id).sorted() == sessions.map(\.id).sorted())
        let cubes = PetBrain.cubes(for: sessions, now: now)
        #expect(cubes.count == 12)
        #expect(PetBrain.strain(cubes) == 3)
        #expect(PetBrain.activeCount(sessions) == 12)
    }

    @Test func aWaitCanStillSurfaceAmongErrors() {
        let errors = (0..<5).map { session(String($0), .failed, failedAgo: 1) }
        let sessions = errors + [session("w", .waiting)]
        #expect(PetBrain.stackOrder(sessions).prefix(4).map(\.id) == ["0", "1", "2", "w"])
    }

    @Test func nextChangeIsEarliestExpiry() {
        let s = [session("f", .failed, failedAgo: 1), session("d", .idle, finishedAgo: 0.5)]
        #expect(PetBrain.nextChange(for: s, now: now) == now.addingTimeInterval(PetBrain.doneFlash - 0.5))
        #expect(PetBrain.nextChange(for: [session("w", .working)], now: now) == nil)
    }

    /// One working block is ordinary typing; 2-3, 4-5 and 6+ are the three steps up. Waiting, idle and
    /// failed blocks don't count.
    @Test func strainCountsWorkingBlocks() {
        func cubes(_ working: Int, others: Int = 0) -> [AgentCube] {
            Array(repeating: AgentCube(status: .working, subagents: 0), count: working)
                + Array(repeating: AgentCube(status: .waiting, subagents: 2), count: others)
        }
        #expect([0, 1, 2, 3, 4, 5, 6, 9].map { PetBrain.strain(cubes($0)) } == [0, 0, 1, 1, 2, 2, 3, 3])
        #expect(PetBrain.strain(cubes(1, others: 5)) == 0)
    }

    @Test func activeCountIgnoresIdleSessions() {
        #expect(PetBrain.activeCount([session("a", .working), session("b", .waiting), session("c", .idle)]) == 2)
    }
}
