import PetCore
@testable import PetSprites
import Testing

@Suite struct HomeAndDeskTests {
    @Test func onlyEyesAppearDuringQuietActivity() {
        let states: [PetState] = [.burrowed, .homeWork, .homeSleep, .homeDone]
        let poses = states.map { state in
            let frames = SpriteFactory.frames(for: state, agentCubes: false, props: .fir)
            for frame in frames {
                #expect(frame.pixels.contains(Palette.glow))
                #expect(frame.pixels.dropFirst(6 * frame.width).allSatisfy { $0 == nil })
            }
            return frames[0]
        }
        for i in poses.indices { #expect(!poses.prefix(i).contains(poses[i])) }
    }

    @Test(arguments: Figure.allCases)
    func markStaysReadableThroughBlinkAndAcrossLooks(figure: Figure) {
        for state in [PetState.homeAlert, .homeQuestion, .homeError, .homeMeeting] {
            func mark(_ frame: PixelCanvas) -> [RGBA?] {
                (8...16).flatMap { y in (23...31).map { frame.pixel($0, y) } }
            }
            let reference = mark(SpriteFactory.frame(for: state, index: 0, agentCubes: false))
            #expect(reference.compactMap { $0 }.count > 20)
            for accessory in figure == .cube ? Accessory.allCases : [.none, .scarf] {
                var look = Look(accessory: accessory, figure: figure)
                for extras in [LookExtras(), .headphones, .partyHat, [.headphones, .partyHat]] {
                    look.extras = extras
                    for frame in SpriteFactory.frames(for: state, agentCubes: false, look: look, props: .fir) {
                        let same = mark(frame) == reference
                        #expect(same, "\(state) \(figure) \(accessory) \(extras)")
                    }
                }
            }
        }
    }

    @Test(arguments: Figure.allCases)
    func keyboardKeepsTypingThroughBothGestures(figure: Figure) {
        for state in [PetState.purrDesk, .hopDesk] {
            let look = Look(accessory: .scarf, figure: figure)
            let frames = SpriteFactory.frames(for: state, agentCubes: false, look: look, props: [.mug, .headband, .toolRun])
            var keys = Set<Int>()
            for frame in frames {
                #expect(frame.pixel(8, 24) == Palette.keyboard)
                #expect(frame.pixels.contains(Palette.coffee))
                #expect(frame.pixels.contains(Palette.terminal))
                for x in 9...21 where frame.pixel(x, 23) == Palette.tealLight { keys.insert(x) }
            }
            #expect(keys.count > 1)
            if state == .purrDesk { #expect(frames.contains { $0.pixels.contains(Palette.heart) }) }
        }
    }

    @Test(arguments: Figure.allCases)
    func directionAndScarfFollowTheFigure(figure: Figure) {
        let look = Look(accessory: .scarf, figure: figure)
        for state in [PetState.dragged, .burrowed] {
            let left = SpriteFactory.frame(for: state, index: 0, gaze: Gaze(x: -1, y: 0), look: look)
            let right = SpriteFactory.frame(for: state, index: 0, gaze: Gaze(x: 1, y: 0), look: look)
            #expect(left != right)
        }
        for state in [PetState.idle, .hop, .drop, .purr] {
            for i in 0..<state.frameCount {
                let frame = SpriteFactory.frame(for: state, index: i, agentCubes: false, look: look)
                let plain = SpriteFactory.frame(for: state, index: i, agentCubes: false, look: Look(figure: figure))
                #expect(frame.pixels.contains(Palette.scarf))
                let face = plain.pixels.indices.filter { plain.pixels[$0] == look.skin.eye }
                #expect(face.allSatisfy { frame.pixels[$0] == look.skin.eye })
            }
        }
    }

    @Test func firLightsOnlyOnLanding() {
        for state in [PetState.idle, .working, .hop, .hopDesk] {
            for (i, frame) in SpriteFactory.frames(for: state, agentCubes: false, props: .fir).enumerated() {
                let lit = (state == .hop || state == .hopDesk) && (10...12).contains(i)
                #expect(frame.pixel(7, 19) == (lit ? Palette.white : Palette.candle))
                #expect(frame.pixel(6, 21) == (lit ? Palette.candle : Palette.rocketRed))
            }
        }
    }
}
