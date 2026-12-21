import PetCore
import Testing

@Suite struct WakeTests {
    @Test func wakingIsOptionalAndLastsOneGreeting() {
        #expect(!PetState.wake.loops)
        #expect(PetState.wake.totalDuration == PetState.hop.totalDuration)
        #expect(!ReactionVisibility.dimmed.allows(.wake))
        #expect(ReactionVisibility.dimmed.allows(.hop))
        var player = PetPlayer(base: .idle)
        let reduced = player.react(.wake, reduceMotion: true)
        #expect(!reduced && player.state == .idle && player.heldCue == nil)
        player.react(.wake, reduceMotion: false)
        #expect(player.state == .wake)
        player.advance(by: PetState.wake.totalDuration)
        #expect(player.state == .idle)
    }

    @Test(arguments: [PetState.working, .question, .alert, .error, .touchKey, .meetingNow, .sleep])
    func wakingYieldsImmediately(to signal: PetState) {
        var player = PetPlayer(base: .idle)
        player.react(.wake, reduceMotion: false)
        player.advance(by: 0.4)
        player.setBase(signal)
        #expect(player.state == signal && player.oneShot == nil)
        player.setBase(.idle)
        #expect(player.state == .idle)
    }
}
