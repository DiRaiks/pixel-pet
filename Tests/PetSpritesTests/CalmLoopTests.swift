import Testing
import PetCore
@testable import PetSprites

/// Loops that can run for hours stay calm: intros play once, motion is slow and sparse.
@Suite struct CalmLoopTests {
    private func frames(_ state: PetState) -> [PixelCanvas] { SpriteFactory.frames(for: state, agentCubes: false) }

    /// How many times the frames change between neighbours over one loop (seam included).
    private func changes<T: Equatable>(_ values: [T]) -> Int {
        zip(values, values.dropFirst() + [values[0]]).filter { $0 != $1 }.count
    }

    /// Look past each entrance. A running timer alone cannot prove that the sprite still changes.
    @Test(arguments: Figure.allCases)
    func everyLoopKeepsMovingAfterItsEntrance(figure: Figure) throws {
        // Sleeping inside the burrow deliberately stops the frame timer until the user returns.
        #expect(PetState.homeSleep.frameCount == 1)
        for state in PetState.allCases where state.loops && state != .homeSleep {
            var player = PetPlayer(base: state)
            player.advance(by: state.totalDuration)
            let loop = player.settledCue?.state ?? state
            let frames = SpriteFactory.frames(for: loop, agentCubes: false, look: Look(figure: figure))
            var previous = frames[player.settledCue?.frame ?? player.frame]
            var held = 0.0
            // Two passes include poses that straddle the loop boundary.
            for _ in 0..<(2 * (loop.frameCount - loop.loopStart)) {
                let delay = player.timeToNextFrame
                try #require(delay.isFinite && delay > 0, "\(state)")
                held += delay
                player.advance(by: delay)
                let current = frames[player.settledCue?.frame ?? player.frame]
                if current != previous {
                    #expect(held <= 3, "\(state) held the same pixels for \(held) seconds")
                    previous = current
                    held = 0
                }
            }
            #expect(held < loop.totalDuration, "\(state) stayed still")
        }
    }

    private func topRow(_ f: PixelCanvas, _ color: RGBA) -> Int? {
        (0..<f.height).first { y in (0..<f.width).contains { f.pixel($0, y) == color } }
    }

    /// The error's flash and shake, and the low limit's shake, play once on entry; the loop goes on after.
    @Test func introsPlayOnce() {
        for state in [PetState.error, .lowLimit] {
            var player = PetPlayer(base: state)
            player.advance(by: state.totalDuration)
            #expect(player.frame == state.loopStart, "\(state)")
            for _ in 0..<40 {
                player.advance(by: 0.05)
                #expect(player.frame >= state.loopStart, "\(state)")
            }
        }
        #expect(PetState.idle.loopStart == 0)
    }

    /// While typing, the body dips on about every other key (and the ends of a burst), not on every key
    /// and not only on the accents.
    @Test func typingDipsOnEveryOtherKey() {
        let downs = TypingScript.beats.indices.filter { if case .down = TypingScript.beats[$0].beat { true } else { false } }
        let dips = downs.filter(TypingScript.dips)
        #expect(downs.filter(TypingScript.isAccent).allSatisfy(TypingScript.dips))
        #expect(dips.count * 10 >= downs.count * 4)
        #expect(dips.count * 10 <= downs.count * 7)
        // Never two dips in a row inside a burst, except at its end.
        let middle = dips.filter { !TypingScript.isAccent($0) }
        #expect(middle.allSatisfy { !TypingScript.dips($0 - 2) || TypingScript.isAccent($0 - 2) })
    }

    /// Idle breathes twice a loop, and the highlight stays off the eyes.
    @Test func idleBreathesSlowly() {
        let idle = frames(.idle)
        let highlight = Skin.lavender.highlight
        #expect(changes(idle.map { topRow($0, highlight) }) <= 4)
        for f in idle {
            for y in 0..<f.height { for x in 0..<f.width where f.pixel(x, y) == highlight {
                #expect(f.pixel(x + 1, y) != Skin.lavender.eye && f.pixel(x, y + 1) != Skin.lavender.eye)
            } }
        }
    }

    /// Sleep breathes at 1.2 s a phase.
    @Test func sleepBreathesSlowly() {
        let d = PetState.sleep.durations
        #expect(d[0] + d[1] >= 1.2)
    }

    @Test func calmMeetingTicksOnceASecondAndBlinks() {
        let clock = frames(.meetingSoon)
        let delays = PetState.meetingSoon.durations
        #expect(delays.reduce(0, +) == 4)
        var elapsed = 0.0
        var ticks = [Double]()
        for i in clock.indices {
            let next = clock[(i + 1) % clock.count]
            elapsed += delays[i]
            if clock[i].pixels.prefix(9 * 32) != next.pixels.prefix(9 * 32) { ticks.append(elapsed) }
        }
        #expect(ticks == [1, 2, 3, 4])
        #expect(delays.contains(0.12))
        #expect(changes(clock.map { $0.pixels.dropFirst(9 * 32) }) >= 4)
    }

    @Test func tiredCubeStillMovesWhenSunglassesHideTheBlink() {
        let frames = SpriteFactory.frames(for: .tired, agentCubes: false, look: Look(accessory: .sunglasses))
        #expect(frames[4] != frames[5])
        #expect(frames[4] == frames[7])
        #expect(changes(frames.map { $0.pixels.filter { $0 == Palette.batteryRed }.count }) == 2)
    }

    /// The offline slash stays and the tired battery blinks once a loop.
    @Test func statusIconsHoldStill() {
        #expect(frames(.offline).allSatisfy { $0.pixels.contains(Palette.rec) })
        #expect(changes(frames(.tired).map { $0.pixels.filter { $0 == Palette.batteryRed }.count }) <= 2)
        #expect(changes(frames(.meetingSoon).map { $0.pixels.filter { $0 == Palette.accessoryDark }.count }) <= 8)
    }

    /// Music bobs without swaying, and overheating pants at half the old rate.
    @Test func ongoingMovesAreSparse() {
        let outline = Skin.lavender.outline
        let lefts = frames(.music).map { f in (0..<f.width).first { x in (0..<f.height).contains { f.pixel(x, $0) == outline } } }
        #expect(Set(lefts).count == 1)
        let widths = frames(.overheated).map { f in (0..<f.width).filter { x in (0..<f.height).contains { f.pixel(x, $0) == outline } }.count }
        #expect(changes(widths) <= 4)
    }
}
