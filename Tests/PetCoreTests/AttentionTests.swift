import Foundation
import Testing
@testable import PetCore

@Suite struct AttentionTests {
    private let now = Date(timeIntervalSince1970: 10_000)

    @Test(arguments: [19, 20, 599, 600], [PetState.alert, .question])
    func finishingAlongsideAWait(seconds: Int, signal: PetState) {
        for first in [true, false] {
            for mode in [Mode.normal, .repeated, .reduced] {
                for separateProvider in [true, false] {
                    replay(seconds, signal, waitFirst: first, mode: mode, separateProvider: separateProvider)
                }
            }
        }
    }

    private enum Mode { case normal, repeated, reduced }

    private func replay(_ seconds: Int, _ signal: PetState, waitFirst: Bool, mode: Mode, separateProvider: Bool) {
        var claude = SessionRegistry(), codex = SessionRegistry(silentWorkTimeout: nil)
        var pet = PetPlayer(base: .working)
        pet.repeatAlerts = mode == .repeated
        func send(_ id: String, _ kind: AgentEvent.Kind, at time: Date) {
            let event = AgentEvent(sessionID: id, cwd: nil, kind: kind)
            let reaction = separateProvider && id == "B" ? codex.apply(event, at: time) : claude.apply(event, at: time)
            pet.setBase(PetBrain.baseState(for: claude.ordered + codex.ordered, now: time))
            if let shot = reaction?.celebration {
                pet.react(shot, reduceMotion: mode == .reduced)
            }
        }
        let ask: AgentEvent.Kind = signal == .alert ? .permissionRequested : .toolStarted(name: "AskUserQuestion", useID: "q")
        send("B", .promptSubmitted, at: now.addingTimeInterval(-Double(seconds)))
        if waitFirst {
            send("A", ask, at: now.addingTimeInterval(-2))
            pet.advance(by: 2)
        }
        let frame = pet.frame
        send("B", .stopped, at: now)
        if !waitFirst { send("A", ask, at: now) }
        #expect(pet.state == signal)
        #expect(pet.heldCue == nil)
        #expect(pet.frame == (waitFirst ? frame : 0))
        #expect(PetClick(visible: pet.state, hasParcel: true) == .waiting)
        if waitFirst && mode == .normal {
            #expect(pet.settledCue?.state == (signal == .alert ? .alertWait : .questionWait))
        }
        let sessions = claude.ordered + codex.ordered
        let cubes = PetBrain.cubes(for: sessions, now: now)
        #expect(cubes.filter { $0.status == .waiting }.count == 1)
        #expect(cubes.filter { $0.status == .done }.count == 1)
        #expect(!PetBrain.cubes(for: sessions, now: now.addingTimeInterval(1.5)).contains { $0.status == .done })
        send("A", .toolFinished(name: signal == .alert ? "Bash" : "AskUserQuestion", useID: "q"), at: now)
        #expect(pet.state == .working && pet.oneShot == nil && pet.heldCue == nil)
    }

    @Test func completionByItselfStillCelebrates() {
        for seconds in [19, 20, 599, 600] {
            var registry = SessionRegistry()
            registry.apply(AgentEvent(sessionID: "B", cwd: nil, kind: .promptSubmitted),
                           at: now.addingTimeInterval(-Double(seconds)))
            let reaction = registry.apply(AgentEvent(sessionID: "B", cwd: nil, kind: .stopped), at: now)
            let shot = reaction?.celebration
            #expect(shot == (seconds < 20 ? nil : seconds < 600 ? .celebrate : .flip))
            if let shot {
                var pet = PetPlayer(base: .idle)
                let shown = pet.react(shot, reduceMotion: true)
                #expect(shown && pet.heldCue?.state == .celebrate)
                pet.clearHold()
                #expect(pet.state == .idle && pet.heldCue == nil)
            }
        }
    }

    @Test(arguments: [PetState.alert, .question, .error, .touchKey, .touchKeyHome, .peekHold])
    func interruptsDecorationsAndRefusesNewOnes(signal: PetState) {
        for reduced in [true, false] {
            for shot in [PetState.celebrate, .flip, .screenshot, .launch, .yawn, .hookahCloud] {
                var pet = PetPlayer(base: .idle)
                pet.react(shot, reduceMotion: reduced)
                pet.setBase(signal)
                #expect(pet.state == signal && pet.heldCue == nil)
                let shown = pet.react(shot, reduceMotion: reduced)
                #expect(!shown && pet.heldCue == nil && pet.state == signal)
            }
        }
    }

    @Test(arguments: [PetState.alert, .question])
    func waveEndsOnReplyOrChangeOfSignal(signal: PetState) throws {
        for next in [PetState.idle, .working, .error, signal == .alert ? .question : .alert] {
            var pet = PetPlayer(base: signal)
            pet.advance(by: 3)
            let wave = try #require(signal.waitWave)
            pet.play(wave)
            pet.advance(by: 0.1)
            pet.setBase(signal)
            #expect(pet.state == wave && PetClick(visible: pet.state, hasParcel: true) == .waiting)
            pet.setBase(next)
            #expect(pet.state == next && pet.frame == 0 && pet.settledCue == nil)
        }
    }

    @Test func homeAndQuietModeKeepTheirExistingSignals() {
        for quiet in [true, false] {
            for state in [PetState.question, .alert, .error] {
                let home = PetBrain.homeState(for: state, doNotDisturb: quiet)
                let signal: PetState = state == .error ? .homeError : state == .question ? .homeQuestion : .homeAlert
                #expect(home == (quiet && state != .error ? .burrowed : signal))
                var pet = PetPlayer(base: home)
                if let reaction = PetBrain.homeReaction(to: .flip, doNotDisturb: quiet) {
                    pet.react(reaction, reduceMotion: false)
                }
                #expect(pet.state == home && pet.heldCue == nil)
            }
        }
    }

    @Test func repeatedUpdatesKeepTheSameEntranceAcrossPaces() {
        for pace in [AnimationPace.calm, .normal, .lively] {
            for signal in [PetState.alert, .question] {
                var pet = PetPlayer(base: signal)
                pet.advance(by: 0.3 * pace.rate(for: signal, reduceMotion: false))
                let before = pet.frame
                let remaining = pet.timeToNextFrame
                pet.setBase(signal)
                pet.react(.flip, reduceMotion: false)
                #expect(before > 0 && pet.frame == before && pet.timeToNextFrame == remaining)
                pet.advance(by: 4)
                #expect(pet.settledCue?.state == (signal == .alert ? .alertWait : .questionWait))
            }
        }
    }

    @Test func touchKeepsItsOwnAnimationAndConfirmation() {
        for reduced in [false, true] {
            var pet = PetPlayer(base: .touchKey)
            pet.react(.flip, reduceMotion: reduced)
            #expect(pet.state == .touchKey && pet.heldCue == nil)
            if reduced {
                #expect(MotionPolicy.stillFrame(for: pet.state) == 0)
            } else {
                pet.advance(by: 0.15)
                #expect(pet.frame == 1)
            }
            pet.setBase(.idle)
            pet.react(.touchDone, reduceMotion: reduced)
            if reduced {
                #expect(pet.heldCue?.state == .touchDone && pet.oneShot == nil)
            } else {
                #expect(pet.oneShot == .touchDone)
                pet.advance(by: PetState.touchDone.totalDuration)
                #expect(pet.state == .idle)
            }
        }
    }

    @Test func fiveMinuteWait() {
        for repeating in [false, true] {
            var last: Date?
            var times: [Int] = []
            while let next = WaitNudge.next(since: now, lastWave: last, repeating: repeating),
                  next.timeIntervalSince(now) < 300, times.count < 10 {
                times.append(Int(next.timeIntervalSince(now)))
                last = next
            }
            #expect(times == (repeating ? [60, 105, 150, 195, 240, 285] : [60]))
        }
    }
}
