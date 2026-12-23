import PetCore
@testable import PetSprites
import Testing

@Suite struct PersonalityTests {
    /// Include the highest visible block, the overflow dots and the wave's raised frame.
    private static let occupied: Set<Int> = {
        var mask = Set<Int>()
        for count in [1, 5, 6, 12] {
            for status in [AgentCube.Status.waiting, .working, .done] {
                let agents = Array(repeating: AgentCube(status: status, subagents: 1), count: count)
                for tick in 0..<12 {
                    let stack = AgentStack.canvas(for: agents, left: agents, tick: tick, repeatAlerts: true)
                    mask.formUnion(stack.pixels.indices.filter { stack.pixels[$0] != nil })
                }
            }
        }
        return mask
    }()

    @Test func allToolsLeaveTheFifthBlockClear() {
        for tool in [WorkProps.toolRun, .toolRead, .toolEdit, .toolSearch] {
            for state in [PetState.working, .hopDesk, .purrDesk] {
                for frame in SpriteFactory.frames(for: state, agentCubes: false, props: tool) {
                    let overlaps = Self.occupied.contains { frame.pixels[$0] != nil }
                    #expect(!overlaps)
                }
            }
        }
    }

    @Test(arguments: Figure.allCases)
    func reactionsLeaveBothColumnsClear(figure: Figure) {
        var looks = (figure == .cube ? Accessory.allCases : [.none, .scarf]).map { Look(accessory: $0, figure: figure) }
        for extra in [LookExtras.headphones, .partyHat] {
            var look = Look(figure: figure)
            look.extras = extra
            looks.append(look)
        }
        for look in looks {
            for state in [PetState.celebrate, .purr, .wake, .workReadLine, .workExhale, .breakHint, .breakDesk, .purrDesk, .hopDesk, .drop, .dragged] {
                let props: WorkProps = state == .workExhale ? [.mug, .headband]
                    : state == .purrDesk || state == .hopDesk ? [.mug, .headband, .toolRun] : []
                let frames = SpriteFactory.frames(for: state, agentCubes: false, look: look, props: props)
                let clashes = frames.indices.filter { i in Self.occupied.contains { frames[i].pixels[$0] != nil } }
                #expect(clashes.isEmpty, "\(state) \(look.accessory) \(look.extras) frames \(clashes)")
                guard state == .celebrate || state == .purr else { continue }
                for (i, frame) in frames.enumerated() {
                    var body = PixelCanvas()
                    body.body(state == .celebrate ? SpriteFactory.celebrationPose(i, look) : SpriteFactory.purrPose(i, look))
                    let effects = frame.pixels.indices.filter { frame.pixels[$0] != body.pixels[$0] }
                    let touches = effects.contains { n in
                        [0, -1, 1, -32, 32].contains { delta in
                            let k = n + delta
                            return body.pixels.indices.contains(k) && body.pixels[k] != nil
                        }
                    }
                    #expect(!touches, "\(state) \(look.accessory) \(look.extras) frame \(i)")
                }
            }
        }
    }

    @Test(arguments: [Figure.lidman, .clip])
    func breathesBetweenBlinks(figure: Figure) {
        let frames = SpriteFactory.frames(for: .idle, agentCubes: false, look: Look(figure: figure))
        #expect(frames[0] != frames[5])
        #expect(frames[0] == frames.last)
        #expect(frames.allSatisfy { $0.pixels.suffix(32 * 5) == frames[0].pixels.suffix(32 * 5) })
    }

    @Test(arguments: Figure.allCases)
    func wakeSettlesIntoIdleAndDiffersFromClick(figure: Figure) {
        let look = Look(figure: figure)
        let wake = SpriteFactory.frames(for: .wake, agentCubes: false, look: look)
        let click = SpriteFactory.frames(for: .hop, agentCubes: false, look: look)
        let idle = SpriteFactory.frames(for: .idle, agentCubes: false, look: look)
        #expect(wake != click)
        #expect(wake.last == idle.first)
    }

    @Test(arguments: [Figure.lidman, .clip])
    func reducedMotionKeepsTheTopStill(figure: Figure) {
        var look = Look(figure: figure)
        look.reduceMotion = true
        let idle = SpriteFactory.frames(for: .idle, agentCubes: false, look: look)
        #expect(idle[0] == idle[figure == .clip ? 8 : 5])
        let work = SpriteFactory.frames(for: .working, agentCubes: false, look: look)
        let up = work.indices.filter { TypingScript.beats[$0].beat == .up }
        let neutral = work[up[0]]
        #expect(up.allSatisfy { work[$0] == neutral })
    }

    @Test(arguments: Figure.allCases)
    func breakKeepsTypingAndTheMug(figure: Figure) {
        let look = Look(figure: figure)
        let hint = SpriteFactory.frames(for: .breakHint, agentCubes: false, look: look)
        let desk = SpriteFactory.frames(for: .breakDesk, agentCubes: false, look: look)
        let work = SpriteFactory.frames(for: .working, agentCubes: false, look: look)
        for (i, frame) in desk.enumerated() {
            #expect(hint.contains { $0.pixels.prefix(22 * 32) == frame.pixels.prefix(22 * 32) })
            #expect(frame.pixels[23 * 32 ..< 24 * 32] == work[i].pixels[23 * 32 ..< 24 * 32])
        }
        #expect(desk.contains { $0.pixels.prefix(22 * 32) == hint[9].pixels.prefix(22 * 32) })
    }

    @Test(arguments: Figure.allCases)
    func keyboardKeepsTheOriginalScore(figure: Figure) {
        let frames = SpriteFactory.frames(for: .working, agentCubes: false, look: Look(figure: figure))
        let changes = frames.indices.filter { i in
            let previous = frames[(i + frames.count - 1) % frames.count]
            return !frames[i].pixels.prefix(22 * 32).elementsEqual(previous.pixels.prefix(22 * 32))
        }
        #expect(changes.count < 50)
        for (i, frame) in frames.enumerated() {
            let lit = (0..<7).filter { frame.pixel(9 + 2 * $0, 23) == Palette.tealLight }
            if case .down(let key) = TypingScript.beats[i].beat {
                #expect(lit == [key])
            } else {
                #expect(lit.isEmpty)
            }
        }
    }
}
