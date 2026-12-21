import Testing
@testable import PetCore

@Suite struct ContextTests {
    @Test(arguments: [PetState.celebrate, .flip], [false, true])
    func imminentCallOwnsTheClickInEitherOrder(finish: PetState, reduced: Bool) {
        for first in [false, true] {
            var pet = PetPlayer(base: .meetingSoon)
            if first { pet.setBase(.meetingNow) }
            let shown = pet.react(finish, reduceMotion: reduced)
            #expect(shown == !first)
            pet.advance(by: 0.2)
            pet.setBase(.meetingNow)
            #expect(pet.heldCue == nil && pet.oneShot == nil)
            #expect(PetClick(visible: pet.heldCue?.state ?? pet.state, hasParcel: true) == .dismissMeeting)
            pet.advance(by: 4)
            let pose = pet.settledCue
            pet.react(finish, reduceMotion: reduced)
            #expect(pose?.state == .meetingSoon && pet.settledCue == pose && pet.heldCue == nil)
            pet.setBase(.idle)
            #expect(pet.state == .idle && pet.heldCue == nil)
        }
    }

    @Test(arguments: [PetState.celebrate, .flip], [PetState.celebrate, .flip])
    func finishesDoNotRestartOrExtendOneAnother(first: PetState, next: PetState) {
        var pet = PetPlayer(base: .working)
        pet.react(first, reduceMotion: false)
        for t in 1...2 {
            pet.advance(by: 0.5)
            if t == 2 { pet.setBase(.idle) }
            let frame = pet.frame, remaining = pet.timeToNextFrame
            let shown = pet.react(next, reduceMotion: false)
            #expect(!shown && pet.state == first)
            #expect(pet.frame == frame && pet.timeToNextFrame == remaining)
        }
        pet.advance(by: first.totalDuration - 1)
        #expect(pet.state == .idle)
        let fresh = pet.react(next, reduceMotion: false)
        #expect(fresh && pet.state == next)
    }

    @Test func heldSmileAndHomePeekAreNotExtended() {
        for home in [true, false] {
            var pet = PetPlayer(base: home ? .burrowed : .idle)
            let shot: PetState = home ? .peek : .flip
            pet.react(shot, reduceMotion: true)
            let held = pet.heldCue
            let repeated = pet.react(home ? .peek : .celebrate, reduceMotion: true)
            #expect(held != nil && pet.heldCue == held && !repeated)
            pet.clearHold()
            let fresh = pet.react(shot, reduceMotion: true)
            #expect(fresh)
        }
        var pet = PetPlayer(base: .burrowed)
        pet.react(.peek, reduceMotion: false)
        pet.advance(by: 0.3)
        let before = pet.frame
        let repeated = pet.react(.peek, reduceMotion: false)
        #expect(!repeated && pet.frame == before)
    }

    @Test func repeatedCallKeepsRingingUntilThePhaseEnds() {
        var pet = PetPlayer(base: .meetingNow)
        pet.repeatAlerts = true
        pet.advance(by: PetState.meetingNow.totalDuration * 2)
        let shown = pet.react(.flip, reduceMotion: false)
        #expect(!shown && pet.settledCue == nil && pet.state == .meetingNow)
        pet.setBase(.working)
        #expect(pet.state == .working && pet.oneShot == nil)
    }

    @Test func keyAcknowledgementReturnsToTheActiveCall() {
        for reduced in [false, true] {
            var pet = PetPlayer(base: .meetingNow)
            pet.setBase(.touchKey)
            pet.setBase(.meetingNow)
            let accepted = pet.react(.touchDone, reduceMotion: reduced)
            #expect(accepted && (pet.heldCue?.state ?? pet.state) == .touchDone)
            pet.discardIfNeeded(in: .dimmed)
            #expect((pet.heldCue?.state ?? pet.state) == .touchDone)
            pet.clearHold()
            pet.advance(by: PetState.touchDone.totalDuration)
            #expect(pet.state == .meetingNow)
        }
    }

    @Test func aCallYieldsToKeyWaitAndErrorThenExpires() {
        for urgent in [PetState.touchKey, .question, .alert, .error] {
            var pet = PetPlayer(base: .meetingNow)
            pet.setBase(urgent)
            pet.react(.flip, reduceMotion: false)
            #expect(pet.state == urgent)
            pet.setBase(.working)
            #expect(pet.state == .working && pet.oneShot == nil)
        }
    }
}

@Suite struct ReactionVisibilityTests {
    @Test func hiddenDropsEvenHalfPlayedReactions() {
        for reduced in [false, true] {
            for shot in [PetState.celebrate, .flip, .peek, .glanceLeft, .hookah, .refill, .yawn] {
                var pet = PetPlayer(base: .idle)
                let shown = pet.react(shot, reduceMotion: reduced)
                pet.advance(by: 0.3)
                let changed = pet.discardIfNeeded(in: .hidden)
                #expect(changed == shown)
                #expect(pet.state == .idle && pet.heldCue == nil)
                #expect(!ReactionVisibility.hidden.allows(shot))
                pet.discardIfNeeded(in: .visible)
                #expect(pet.state == .idle)
            }
        }
    }

    @Test func hiddenKeepsCurrentSignalsAndDoesNotRestartTheirEntrance() {
        for signal in [PetState.question, .alert, .meetingNow, .touchKey, .error, .working] {
            var pet = PetPlayer(base: signal)
            pet.advance(by: 2)
            let cue = pet.settledCue
            if let wave = signal.waitWave { pet.play(wave) }
            pet.discardIfNeeded(in: .hidden)
            #expect(pet.state == signal && pet.settledCue == cue)
            pet.setBase(.idle)
            pet.discardIfNeeded(in: .visible)
            #expect(pet.state == .idle)
        }
    }

    @Test func fullscreenKeepsDirectFeedbackAndExplicitRepeats() {
        for shot in [PetState.touchDone, .swallow, .shakeHead, .listenIn, .listenOut, .drop] {
            #expect(ReactionVisibility.dimmed.allows(shot))
        }
        for shot in [PetState.celebrate, .flip, .yawn, .hookah, .glanceLeft, .screenshot] + WorkMoments.pool {
            #expect(!ReactionVisibility.dimmed.allows(shot))
            #expect(ReactionVisibility.visible.allows(shot))
            var pet = PetPlayer(base: .working)
            pet.play(shot)
            pet.discardIfNeeded(in: .dimmed)
            #expect(pet.state == .working)
        }
        for repeatAlerts in [false, true] {
            var pet = PetPlayer(base: .question)
            pet.repeatAlerts = repeatAlerts
            pet.play(.questionWave)
            pet.discardIfNeeded(in: .dimmed)
            #expect(pet.state == (repeatAlerts ? .questionWave : .question))
            pet.discardIfNeeded(in: .hidden)
            #expect(pet.state == .question)
        }
    }
}
