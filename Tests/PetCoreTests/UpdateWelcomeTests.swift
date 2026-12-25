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

    @Test(arguments: [false, true])
    func imminentCallWaitsForEveryBoxFrame(alreadyRinging: Bool) {
        var pet = PetPlayer(base: alreadyRinging ? .meetingNow : .idle)
        let started = pet.react(.updateDone, reduceMotion: false)
        #expect(started)
        for (frame, duration) in PetState.updateDone.durations.enumerated() {
            if !alreadyRinging && frame == 2 { pet.setBase(.meetingNow) }
            #expect(pet.state == .updateDone && pet.frame == frame)
            pet.advance(by: duration)
        }
        #expect(pet.state == .meetingNow && pet.frame == 0)
        #expect(PetClick(visible: pet.state, hasParcel: false) == .dismissMeeting)
    }

    @Test func expiredCallDoesNotRingAfterTheWelcome() {
        var pet = PetPlayer(base: .idle)
        pet.react(.updateDone, reduceMotion: false)
        pet.setBase(.meetingNow)
        pet.advance(by: 0.5)
        pet.setBase(.working)
        #expect(pet.state == .updateDone)
        pet.advance(by: PetState.updateDone.totalDuration - 0.5)
        #expect(pet.state == .working)
    }

    @Test func callStillInterruptsOrdinaryGestures() {
        var pet = PetPlayer(base: .idle)
        pet.react(.hop, reduceMotion: false)
        pet.setBase(.meetingNow)
        #expect(pet.state == .meetingNow)
        let played = pet.react(.flip, reduceMotion: false)
        #expect(!played && pet.state == .meetingNow)
    }

    @Test(arguments: [PetState.alert, .question, .error, .touchKey, .homeMeeting])
    func requestsStillTakePriority(signal: PetState) {
        var pet = PetPlayer(base: .idle)
        pet.react(.updateDone, reduceMotion: false)
        pet.setBase(signal)
        #expect(pet.state == signal)
        let shown = pet.react(.updateDone, reduceMotion: false)
        #expect(!shown && pet.state == signal)
    }
}
