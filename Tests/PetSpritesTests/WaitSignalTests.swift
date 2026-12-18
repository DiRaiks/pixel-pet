import PetCore
import Testing
@testable import PetSprites

@Suite struct WaitSignalTests {
    @Test(arguments: Figure.allCases)
    func marksKeepTheirShapeThroughTheHopAndWave(figure: Figure) throws {
        for accessory in figure == .cube ? Accessory.allCases : [.none] {
            let look = Look(accessory: accessory, figure: figure)
            for signal in [PetState.alert, .question] {
                let wave = try #require(signal.waitWave)
                let original = SpriteFactory.frame(for: signal, index: 0, agentCubes: false, look: look)
                let expected = shape(original)
                #expect(expected.count == 8)
                for state in [signal, wave] {
                    let frames = SpriteFactory.frames(for: state, agentCubes: false, look: look)
                    for (i, frame) in frames.enumerated() {
                        #expect(shape(frame) == expected, "\(figure) \(accessory) \(state) \(i)")
                    }
                }
            }
        }
    }

    private func shape(_ canvas: PixelCanvas) -> [Int] {
        let dots = canvas.pixels.indices.filter { canvas.pixels[$0] == Palette.amber }
        return dots.map { $0 - (dots.first ?? 0) }
    }

    @Test func reducedMotionAvoidsTheSidewaysShakeAtTheBusiestDesk() {
        for level in 0...3 {
            #expect(WorkProps.strain(level, reduceMotion: true).strain == min(level, 2))
            #expect(WorkProps.strain(level).strain == level)
        }
    }

    @Test func aSettledWaitKeepsItsBlockStillBesideAWorkingAgent() {
        let wait = [AgentCube(status: .waiting, subagents: 1)]
        let work = [AgentCube(status: .working, subagents: 0)]
        let still = AgentStack.canvas(for: wait, left: wait, tick: 0)
        for t in 1...12 {
            #expect(AgentStack.canvas(for: wait, left: wait, tick: t) == still)
        }
        let a = AgentStack.canvas(for: wait, left: work, tick: 0)
        let b = AgentStack.canvas(for: wait, left: work, tick: 3)
        #expect(a != b)
        #expect(!AgentStack.needsAnimation(wait, repeatAlerts: false))
        #expect(AgentStack.needsAnimation(wait, repeatAlerts: true))
        #expect(AgentStack.needsAnimation(wait + work, repeatAlerts: false))
        let full = Array(repeating: wait[0], count: 5)
        #expect(!AgentStack.needsAnimation(full + work, repeatAlerts: false))
        let column = AgentStack.canvas(for: full, tick: 0)
        for k in full.indices {
            #expect(column.pixel(AgentStack.x, AgentStack.bottomY - k * AgentStack.step + 2) == Palette.amber)
        }
    }
}
