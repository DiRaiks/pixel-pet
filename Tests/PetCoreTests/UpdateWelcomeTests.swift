import Testing
import PetCore

@Suite struct UpdateWelcomeTests {
    @Test func firstVisibleFrameStartsTheBoxOnce() {
        var welcome = UpdateWelcome(now: 10)
        #expect(welcome.resolve(.hidden, eligible: true, now: 10) == nil)
        #expect(welcome.resolve(.hidden, eligible: true, now: 10.1) == nil)
        #expect(welcome.resolve(.visible, eligible: true, now: 10.2) == .play)
        #expect(welcome.resolve(.visible, eligible: true, now: 10.3) == nil)
    }

    @Test func visibleAtLaunchNeedsNoDelay() {
        var welcome = UpdateWelcome(now: 10)
        #expect(welcome.resolve(.visible, eligible: true, now: 10) == .play)
    }

    @Test func noLateReplay() {
        for (visibility, eligible, elapsed) in [(ReactionVisibility.hidden, false, 0.0), (.visible, false, 0),
                                                (.dimmed, true, 0), (.hidden, true, UpdateWelcome.timeout),
                                                (.visible, true, UpdateWelcome.timeout + 1)] {
            var welcome = UpdateWelcome(now: 10)
            #expect(welcome.resolve(visibility, eligible: eligible, now: 10 + elapsed) == .skip)
            #expect(welcome.resolve(.visible, eligible: true, now: 11 + elapsed) == nil)
        }
    }

    @Test func coveringTheWindowAfterPlaybackStartsDoesNotReplayTheBox() {
        var welcome = UpdateWelcome(now: 10)
        var pet = PetPlayer(base: .idle)
        if welcome.resolve(.visible, eligible: true, now: 10) == .play {
            pet.react(.updateDone, reduceMotion: false)
        }
        pet.advance(by: 0.4)
        #expect(pet.state == .updateDone)
        pet.discardIfNeeded(in: .hidden)
        #expect(pet.state == .idle)
        #expect(welcome.resolve(.visible, eligible: true, now: 10.5) == nil)
    }

    @Test(arguments: [PetState.celebrate, .flip])
    func taskFinishKeepsTheBoxPlaying(finish: PetState) {
        var pet = PetPlayer(base: .idle)
        pet.react(.updateDone, reduceMotion: false)
        pet.setBase(.working)
        pet.advance(by: 0.8)
        let frame = pet.frame
        pet.setBase(.idle)
        let shown = pet.react(finish, reduceMotion: false)
        #expect(!shown && pet.state == .updateDone && pet.frame == frame)
        pet.advance(by: PetState.updateDone.totalDuration - 0.8)
        #expect(pet.state == .idle)
    }

    @Test(arguments: [PetState.alert, .question, .error, .meetingNow, .touchKey])
    func requestsStillTakePriority(signal: PetState) {
        var pet = PetPlayer(base: .idle)
        pet.react(.updateDone, reduceMotion: false)
        pet.setBase(signal)
        #expect(pet.state == signal)
        let shown = pet.react(.updateDone, reduceMotion: false)
        #expect(!shown && pet.state == signal)
    }
}
