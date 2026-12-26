import Foundation
import Testing
import PetCore
@testable import PetSprites

@Suite struct SpriteFactoryTests {
    @Test(arguments: PetState.allCases)
    func producesOneCanvasPerFrame(state: PetState) {
        let frames = SpriteFactory.frames(for: state)
        #expect(frames.count == state.frameCount)
        for (i, canvas) in frames.enumerated() {
            #expect(canvas.width == 32 && canvas.height == 32)
            #expect(canvas.opaquePixelCount > 100, "\(state) frame \(i) looks empty")
        }
    }

    @Test func framesAreDeterministic() {
        #expect(SpriteFactory.frames(for: .celebrate) == SpriteFactory.frames(for: .celebrate))
    }

    /// The cube is held by the middle, so nothing (no grabbing hand) is drawn above its head.
    @Test func draggedDrawsNothingAboveTheBody() {
        for (i, frame) in SpriteFactory.frames(for: .dragged).enumerated() {
            let top = (0..<32).first { y in (0..<32).contains { frame.pixel($0, y) != nil } }
            #expect(top == 6, "dragged frame \(i) starts at row \(String(describing: top))")
        }
    }

    /// A key lights up exactly on key-down beats; looking up at the screen lifts the eyes off the keys.
    /// The typing loop has no smile sparkle anymore.
    @Test func typingFollowsTheScript() {
        let frames = SpriteFactory.frames(for: .working, agentCubes: false)
        for (i, (beat, _)) in TypingScript.beats.enumerated() {
            let lit = (9...21).contains { frames[i].pixel($0, 23) == Palette.tealLight }
            if case .down = beat { #expect(lit, "frame \(i)") } else { #expect(!lit, "frame \(i)") }
            #expect(frames[i].pixel(7, 10) != Palette.tealLight, "frame \(i)")
        }
        let read = TypingScript.beats.firstIndex { $0.beat == .read }!
        let up = TypingScript.beats.firstIndex { $0.beat == .up }!
        #expect(frames[read] != frames[up])
    }

    /// The mug stands at the right end of the desk; the headband crosses the forehead with its knot outside.
    @Test func deskPropsShowOnlyWhenEarned() {
        let plain = SpriteFactory.frame(for: .working, index: 0, agentCubes: false)
        let mug = SpriteFactory.frame(for: .working, index: 0, agentCubes: false, props: [.mug])
        let both = SpriteFactory.frame(for: .working, index: 0, agentCubes: false, props: [.mug, .headband])
        #expect(plain.pixel(19, 19) != Palette.coffee)
        #expect(mug.pixel(19, 19) == Palette.coffee)
        #expect(mug.pixel(22, 20) == Palette.mug, "handle")
        #expect(!plain.pixels.contains(Palette.capRed))
        #expect(both.pixels.contains(Palette.capRed))
        // Away from the keyboard the props stay off.
        #expect(SpriteFactory.frame(for: .idle, index: 0, agentCubes: false, props: [.mug, .headband]) == SpriteFactory.frame(for: .idle, index: 0, agentCubes: false))
    }

    /// The sip brings its own mug when none stands on the desk yet, and lifts it to the mouth.
    @Test func sipLiftsTheMug() {
        let start = SpriteFactory.frame(for: .workSip, index: 0, agentCubes: false)
        let sip = SpriteFactory.frame(for: .workSip, index: 4, agentCubes: false)
        #expect(start.pixel(19, 19) == Palette.coffee)
        #expect(sip.pixel(15, 15) == Palette.coffee)
        #expect(sip.pixel(19, 19) != Palette.coffee)
    }

    @Test func glancesLookTowardTheirSide() {
        func eyeColumns(_ c: PixelCanvas) -> [Int] {
            (0..<32).filter { x in (10..<20).contains { c.pixel(x, $0) == Skin.lavender.eye } }
        }
        let left = eyeColumns(SpriteFactory.frame(for: .glanceLeft, index: 2, agentCubes: false))
        let right = eyeColumns(SpriteFactory.frame(for: .glanceRight, index: 2, agentCubes: false))
        #expect(left.min()! < right.min()!)
    }

    /// The hookah stands between the pet and the Claude column: columns 27...31 stay free for the blocks.
    @Test func hookahLeavesTheRightColumnFree() {
        for state in [PetState.hookah, .hookahCloud] {
            for frame in SpriteFactory.frames(for: state, agentCubes: false) {
                #expect(!(27...31).contains { x in (0..<32).contains { frame.pixel(x, $0) != nil } })
            }
        }
    }

    @Test(arguments: ["Europe/Moscow", "Pacific/Honolulu", "Asia/Tokyo", "America/New_York", "UTC"])
    func candleEveryNight(zone: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        for day in 15...20 {
            let evening = calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: 22))!
            for (hours, stage) in [0, 0, 1, 1, 2, 2, 3].enumerated() {
                let time = evening.addingTimeInterval(Double(hours) * 3600)
                #expect(WorkProps.forDate(time, calendar: calendar) == [.tea, .candle(melted: stage)])
            }
            #expect(WorkProps.forDate(evening.addingTimeInterval(-60), calendar: calendar).isEmpty)
            #expect(WorkProps.forDate(evening.addingTimeInterval(7 * 3600), calendar: calendar).isEmpty)
        }
    }

    @Test func holidayKeepsTheCandleBurningAcrossLocalMidnight() {
        let calendar = Calendar(identifier: .gregorian)
        func props(_ month: Int, _ day: Int, _ hour: Int) -> WorkProps {
            let time = calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
            return .forDate(time, calendar: calendar)
        }
        #expect(props(10, 24, 23) == [.tea, .candle])
        #expect(props(10, 25, 0) == [.tea, .pumpkin, .candle(melted: 1)])
        #expect(props(10, 25, 5) == .pumpkin)
        #expect(props(10, 31, 12) == .pumpkin)
        #expect(props(10, 31, 22) == [.tea, .pumpkin, .candle])
        #expect(props(11, 1, 0) == [.tea, .candle(melted: 1)])
        #expect(props(12, 19, 23) == [.tea, .candle])
        #expect(props(12, 20, 0) == [.tea, .fir, .candle(melted: 1)])
        #expect(props(12, 31, 12) == .fir)
        #expect(props(1, 7, 4) == [.tea, .fir, .candle(melted: 3)])
        #expect(props(1, 8, 4) == [.tea, .candle(melted: 3)])
    }

    @Test func onlyHolidayDeskScenesMoveTheCandleAndAgents() {
        #expect(!WorkProps.candle.candleOnRight(for: .working))
        for decoration in [WorkProps.fir, .pumpkin] {
            let props: WorkProps = [decoration, .candle]
            #expect(!decoration.candleOnRight(for: .working))
            #expect(!props.candleOnRight(for: .idle))
            #expect(!props.forDisplay(scale: 2, simplifySmall: true).candleOnRight(for: .working))
            #expect(props.candleOnRight(for: .working))
            let preview = SpriteFactory.frame(for: .working, index: 0, props: props)
            #expect(preview.pixel(28, 24) != nil && preview.pixel(27, 24) == nil)
            #expect(SpriteFactory.frame(for: .idle, index: 0, props: props)
                    == SpriteFactory.frame(for: .idle, index: 0, props: decoration))
        }
    }

    @Test(arguments: Figure.allCases)
    func holidayCandleClearsBothAgentStacksWhileTypingAndDrinking(figure: Figure) {
        var look = Look(accessory: .scarf, figure: figure)
        look.extras = [.headphones]
        let agents = Array(repeating: AgentCube(status: .idle, subagents: 1), count: AgentStack.maxVisible)
        let stack = AgentStack.canvas(for: agents, left: agents, tick: 0, candleOnRight: true)
        let occupied = (0..<32).flatMap { x in (0..<32).compactMap { y in stack.pixel(x, y) == nil ? nil : (x, y) } }
        for decoration in [WorkProps.fir, .pumpkin] {
            for stage in 0...3 {
                let props: WorkProps = [decoration, .tea, .mug, .candle(melted: stage)]
                let frames = SpriteFactory.frames(for: .working, agentCubes: false, look: look, props: props)
                let sip = SpriteFactory.frames(for: .workSip, agentCubes: false, look: look, props: props)
                let top = 20 + stage
                let ornament = decoration == .fir ? Palette.trunk : Palette.pumpkinDark
                let all = frames + sip
                #expect(all.allSatisfy { $0.pixel(7, 26) == ornament })
                #expect(all.allSatisfy { $0.pixel(24, top) == Palette.waxEdge && $0.pixel(26, top - 3) == Palette.candle })
                #expect(all.allSatisfy { frame in occupied.allSatisfy { frame.pixel($0.0, $0.1) == nil } })
                #expect(Set(frames.map { $0.pixel(27, top - 4) == Palette.candle }).count == 2)
            }
        }
    }

    @Test func candleBurnsDownAndGlowsWithoutPixels() {
        func top(_ melt: Int) -> Int? {
            let f = SpriteFactory.frame(for: .working, index: 0, agentCubes: false, props: .candle(melted: melt))
            return (0..<32).first { y in (5...7).contains { f.pixel($0, y) == Palette.waxEdge } }
        }
        let tops = (0...3).compactMap(top)
        #expect(tops.count == 4 && tops == tops.sorted() && Set(tops).count == 4)
        let bare = SpriteFactory.frame(for: .working, index: 0, agentCubes: false)
        for (stage, waxTop) in tops.enumerated() {
            let lit = SpriteFactory.frame(for: .working, index: 0, agentCubes: false, props: .candle(melted: stage))
            let flameY = waxTop - 3
            #expect(lit.pixel(9, flameY) != bare.pixel(9, flameY))
            for y in 0..<32 {
                for x in 0..<32 where !(4...8).contains(x) && bare.pixel(x, y) == nil {
                    #expect(lit.pixel(x, y) == nil)
                }
            }
        }
        let flames = (0..<PetState.working.frameCount).map {
            SpriteFactory.frame(for: .working, index: $0, agentCubes: false, props: .candle(melted: 0))
        }
        #expect(Set(flames.map { f in (0..<32).flatMap { y in (4...8).map { f.pixel($0, y) == Palette.candle } } }).count > 1)
    }

    @Test func backgroundIsTransparent() {
        let idle = SpriteFactory.frames(for: .idle)[0]
        #expect(idle.pixel(0, 0) == nil)
        #expect(idle.pixel(31, 0) == nil)
    }

    @Test func idleBodyKeepsItsGeometry() {
        let idle = SpriteFactory.frames(for: .idle)[0]
        // Body 16x14 at x0=8, y0=12; rounded corners are cut.
        #expect(idle.pixel(8, 12) == nil)
        #expect(idle.pixel(9, 12) == Palette.outline)
        #expect(idle.pixel(10, 15) == Palette.highlight)
        #expect(idle.pixel(11, 20) == Palette.fill)
        // Left eye with a glint in its top-left pixel.
        #expect(idle.pixel(12, 16) == Palette.glint)
        #expect(idle.pixel(13, 17) == Palette.eye)
    }

    @Test func blinkClosesEyes() {
        let blink = SpriteFactory.frames(for: .idle)[11]
        #expect(blink.pixel(12, 16) == Palette.fill)
        #expect(blink.pixel(12, 18) == Palette.eye)
    }

    @Test func errorFlashesRed() {
        let frame = SpriteFactory.frames(for: .error)[2]
        #expect(frame.pixels.contains(Palette.errorFill))
    }

    @Test func peekStartsHiddenInsideTheNotch() {
        let hidden = SpriteFactory.frames(for: .peek)[0]
        #expect(hidden.pixel(6, 2) == Palette.notch)
        #expect(!hidden.pixels.contains(Palette.fill))
        #expect(hidden.pixels.contains(Palette.glow))
    }

    @Test func lowLimitShowsDrainedTop() {
        let frame = SpriteFactory.frames(for: .lowLimit)[0]
        #expect(frame.pixels.contains(Palette.empty))
    }

    @Test func makesCGImageOfCanvasSize() throws {
        let image = try #require(SpriteFactory.frames(for: .idle)[0].makeImage())
        #expect(image.width == 32 && image.height == 32)
    }
}

@Suite struct MenuIconTests {
    @Test func isSilhouetteWithEyeHoles() {
        let icon = SpriteFactory.menuIcon()
        #expect(icon.width == 18 && icon.height == 18)
        #expect(Set(icon.pixels.compactMap { $0 }) == [Palette.template])
        // Body is solid, eyes are punched out so the template keeps its face.
        #expect(icon.pixel(9, 14) != nil)
        #expect(icon.pixel(5, 7) == nil)
    }
}

@Suite struct DrainTests {
    @Test func zeroRowsChangesNothing() {
        let idle = SpriteFactory.frames(for: .idle, agentCubes: false)[0]
        #expect(idle.drained(rows: 0) == idle)
    }

    @Test func drainsTopFillRowsButKeepsOutlineAndFace() {
        let idle = SpriteFactory.frames(for: .idle, agentCubes: false)[0]
        let drained = idle.drained(rows: 3)
        // Body top outline is at y=12; rows 13...15 lose their fill, row 16 keeps it.
        #expect(drained.pixel(9, 12) == Palette.outline)
        #expect(drained.pixel(11, 14) == Palette.empty)
        #expect(drained.pixel(10, 15) == Palette.empty)
        #expect(drained.pixel(11, 16) == Palette.fill)
        #expect(drained.pixel(13, 17) == Palette.eye)
    }
}

@Suite struct HomeSpriteTests {
    @Test func burrowedShowsOnlyGlowingEyesInTheHole() {
        for frame in SpriteFactory.frames(for: .burrowed, agentCubes: false) {
            #expect(!frame.pixels.contains(Palette.fill))
            #expect(frame.pixels.contains(Palette.notch))
        }
        let blinks = SpriteFactory.frames(for: .burrowed, agentCubes: false).map { $0.pixels.filter { $0 == Palette.glow }.count }
        #expect(Set(blinks).count > 1)
    }

    @Test func peekHoldIsOutsideTheHole() {
        for frame in SpriteFactory.frames(for: .peekHold, agentCubes: false) {
            #expect(frame.pixels.contains(Palette.fill))
            #expect(frame.pixel(16, 2) == Palette.notch)
        }
    }

    @Test func diveEndsHidden() {
        let frames = SpriteFactory.frames(for: .dive, agentCubes: false)
        #expect(frames.first!.pixels.contains(Palette.fill))
        #expect(!frames.last!.pixels.contains(Palette.fill))
    }

    @Test func appFramesHaveNoPrototypeMenuBarStrips() {
        let peek = SpriteFactory.frames(for: .peek, agentCubes: false)[0]
        #expect(peek.pixel(0, 0) == nil)
        #expect(SpriteFactory.frames(for: .peek)[0].pixel(0, 0) == Palette.menuBar)
    }
}

@Suite struct GazeSpriteTests {
    @Test func gazeMovesTheEyesInIdle() {
        let plain = SpriteFactory.frames(for: .idle, agentCubes: false)[0]
        let right = SpriteFactory.frames(for: .idle, agentCubes: false, gaze: Gaze(x: 1, y: 0))[0]
        // Left eye glint at x=12 normally, one pixel to the right when looking right.
        #expect(plain.pixel(12, 16) == Palette.glint)
        #expect(right.pixel(13, 16) == Palette.glint)
        let up = SpriteFactory.frames(for: .idle, agentCubes: false, gaze: Gaze(x: 0, y: -1))[0]
        #expect(up.pixel(12, 15) == Palette.glint)
    }

    @Test func gazeKeepsBlinks() {
        let blink = SpriteFactory.frames(for: .idle, agentCubes: false, gaze: Gaze(x: 1, y: 0))[11]
        #expect(!blink.pixels.contains(Palette.glint))
    }

    @Test func otherStatesIgnoreGaze() {
        #expect(SpriteFactory.frames(for: .sleep, agentCubes: false, gaze: Gaze(x: 1, y: 0))
            == SpriteFactory.frames(for: .sleep, agentCubes: false))
    }
}

@Suite struct SingleFrameTests {
    @Test func singleFrameMatchesTheFullSet() {
        let gaze = Gaze(x: -1, y: -1)
        let all = SpriteFactory.frames(for: .idle, agentCubes: false, gaze: gaze)
        for i in [0, 11, 23] {
            #expect(SpriteFactory.frame(for: .idle, index: i, agentCubes: false, gaze: gaze) == all[i])
        }
        #expect(SpriteFactory.frame(for: .working, index: 3, agentCubes: false, gaze: gaze)
            == SpriteFactory.frames(for: .working, agentCubes: false)[3])
    }
}
