import Foundation
@testable import PetCore
import Testing

@Suite struct WorkdayTests {
    @Test(arguments: [PetState.yawn, .tumble, .sneeze, .hookah, .hookahCloud, .drip, .melt])
    func workInterruptsEveryFrameOfAnIdleGesture(_ shot: PetState) {
        var elapsed = 0.0
        var delays = 0
        for duration in shot.durations {
            var player = PetPlayer(base: .idle)
            player.play(shot)
            player.advance(by: elapsed + duration / 2)
            player.setBase(.working)
            if player.state != .working || player.frame != 0 { delays += 1 }
            elapsed += duration
        }
        #expect(delays == 0)
    }

    @Test func startingWorkKeepsDirectFeedbackAndFinishes() {
        for shot in [PetState.hop, .purr, .touchDone, .swallow, .celebrate, .flip] {
            var player = PetPlayer(base: .idle)
            player.play(shot)
            player.setBase(.working)
            #expect(player.state == shot)
            player.advance(by: shot.totalDuration)
            #expect(player.state == .working)
        }
    }

    @Test(arguments: [true, false])
    func oneGreetingWhicheverCheckComesFirst(clockFirst: Bool) {
        var clock = BreakClock(minutes: 1)
        let start = Date(timeIntervalSince1970: 0)
        _ = clock.update(now: start, userIdle: 0)
        _ = clock.update(now: start.addingTimeInterval(60), userIdle: 0)
        _ = clock.update(now: start.addingTimeInterval(660), userIdle: 600)
        var player = PetPlayer(base: .sleep)
        let now = start.addingTimeInterval(690)
        if clockFirst {
            #expect(clock.update(now: now, userIdle: 0) == .welcomeBack)
        } else {
            clock.noteWake()
        }
        let wasAsleep = player.state == .sleep
        player.setBase(.idle)
        #expect(player.greeting(wasAsleep: wasAsleep) == .wake)
        player.play(.wake)
        #expect(player.greeting(wasAsleep: false) == nil)
        player.advance(by: 2)
        #expect(clock.update(now: now.addingTimeInterval(2), userIdle: 0) == nil)
        #expect(player.state == .idle)
    }

    @Test func shortBreakOnlyGreetsAtRest() {
        var player = PetPlayer(base: .idle)
        #expect(player.greeting(wasAsleep: false) == .hop)
        player.play(.purr)
        #expect(player.greeting(wasAsleep: false) == nil)
        player.play(.working)
        #expect(player.greeting(wasAsleep: true) == nil)
        player.play(.idle)
        player.react(.celebrate, reduceMotion: true)
        #expect(player.greeting(wasAsleep: false) == nil)
    }

    @Test func subsequentPausesAreFurtherApart() {
        #expect(WorkMoments.firstRange == 45...120)
        #expect(WorkMoments.range == 75...150)
    }

    @Test func momentsFollowTheVisibleDesk() {
        let cases: [(WorkStage, Bool, Set<PetState>)] = [
            (.fresh, false, [.workReadLine, .workStretch, .workThink, .workRush]),
            (.mug, true, [.workSip, .workStretch, .workThink, .workRush]),
            (.headband, true, [.workSip, .workStretch, .workThink, .workExhale]),
            (.headband, false, [.workReadLine, .workStretch, .workThink, .workExhale])
        ]
        for (stage, visible, expected) in cases {
            for last in [nil, PetState.workSip, .workReadLine, .workRush, .workExhale] {
                let picks = (0..<4).map { WorkMoments.pick(after: last, roll: $0, stage: stage, mugVisible: visible) }
                #expect(Set(picks) == expected.filter { $0 != last })
            }
        }
    }

    @Test func aWorkingReminderStillSnoozesAndYieldsToSignals() {
        #expect(PetClick(visible: .breakDesk, hasParcel: true) == .snoozeBreak)
        #expect(MotionPolicy.stillFrame(for: .breakDesk) == 0)
        #expect(PetState.breakDesk.durations == PetState.working.durations)
        for signal in [PetState.question, .alert, .error, .touchKey, .meetingNow] {
            var player = PetPlayer(base: .idle)
            player.play(.yawn)
            player.setBase(.breakDesk)
            #expect(player.state == .breakDesk)
            player.setBase(signal)
            #expect(player.state == signal)
        }
    }

    @Test(arguments: [PetState.workReadLine, .workExhale])
    func pauseResumesTypingAndRespectsReducedMotion(_ moment: PetState) {
        var player = PetPlayer(base: .working)
        let skipped = player.react(moment, reduceMotion: true)
        #expect(!skipped)
        #expect(player.state == .working)
        let played = player.react(moment, reduceMotion: false)
        #expect(played)
        #expect(player.state == moment)
        player.advance(by: moment.totalDuration + 0.01)
        #expect(player.state == .working)
    }
}
