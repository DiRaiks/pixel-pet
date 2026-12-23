import CoreGraphics
import Foundation
import PetCore

/// Procedural frames for every PetState. Started as a port of docs/prototype/sprites.html; v2 adds the
/// hue-shifted style, skins and accessories, per-frame timing (see PetState) and the newer moves.
/// Shadows with an odd width snap to whole pixels instead of the prototype canvas's half-pixel blur.
/// Can be replaced by an Aseprite sprite sheet later; callers only see canvases and images.
public enum SpriteFactory {
    /// `gaze` points the eyes (cursor following, glances); only states with a plain open-eyed face use it.
    public static func frames(for state: PetState, agentCubes: Bool = true, gaze: Gaze? = nil,
                              look: Look = .standard, props: WorkProps = []) -> [PixelCanvas] {
        (0..<state.frameCount).map { frame(for: state, index: $0, agentCubes: agentCubes, gaze: gaze, look: look, props: props) }
    }

    /// One frame on its own, for variants made on demand (gaze, drain, look) without redrawing the whole state.
    /// `props` only shows at the keyboard (working and its moments).
    public static func frame(for state: PetState, index i: Int, agentCubes: Bool = true, gaze: Gaze? = nil,
                             look: Look = .standard, props: WorkProps = []) -> PixelCanvas {
        var c = PixelCanvas()
        draw(state, frame: i, cubes: agentCubes, gaze: gaze, look: look, props: props, on: &c)
        return c
    }

    /// 18x18 template icon: cube silhouette with the eyes and mouth punched out.
    public static func menuIcon() -> PixelCanvas {
        var c = PixelCanvas(width: 18, height: 18)
        let t = Palette.template
        c.fill(2, 2, 14, 14, t)
        for (x, y) in [(2, 2), (15, 2), (2, 15), (15, 15)] { c.pixels[y * 18 + x] = nil }
        for (x, y, w, h) in [(5, 7, 2, 3), (11, 7, 2, 3), (8, 12, 2, 1)] {
            for yy in y..<(y + h) { for xx in x..<(x + w) { c.pixels[yy * 18 + xx] = nil } }
        }
        return c
    }

    // [width, height, dy] keyframes: anticipation -> stretch -> airborne -> land squash -> settle.
    static let hop = [(16, 14, 0), (18, 13, 0), (18, 11, 0), (14, 16, -1), (14, 17, -4), (14, 16, -7), (14, 15, -8),
                      (14, 15, -8), (14, 16, -6), (14, 17, -3), (20, 10, 0), (18, 12, 0), (16, 15, 0), (16, 14, 0)]

    public static func images(for state: PetState) -> [CGImage] {
        frames(for: state).compactMap { $0.makeImage() }
    }

    static func draw(_ state: PetState, frame i: Int, cubes: Bool, gaze: Gaze?, look: Look, props: WorkProps = [],
                     on c: inout PixelCanvas) {
        switch state {
        case .idle: idle(i, look, gaze, &c)
        case .hop: hopFrame(i, look, &c)
        case .hopDesk, .purrDesk: deskGesture(state, i, look, props, &c)
        case .wake: wake(i, look, &c)
        case .working: working(i, cubes, look, props, &c)
        case .workSip: workSip(i, look, props, &c)
        case .workReadLine: workReadLine(i, look, props, &c)
        case .workExhale: workExhale(i, look, props, &c)
        case .workStretch: workStretch(i, look, props, &c)
        case .workThink: workThink(i, look, props, &c)
        case .workRush: workRush(i, look, props, &c)
        case .glanceLeft: glance(i, -1, look, props, &c)
        case .glanceRight: glance(i, 1, look, props, &c)
        case .touchKey: touchKey(i, look, &c)
        case .touchDone: touchDone(i, look, &c)
        case .touchKeyHome: touchKeyHome(i, cubes, look, &c)
        case .newspaperOpen: newspaperOpen(i, look, &c)
        case .newspaper: newspaper(i, look, &c)
        case .updateArrive: updateArrive(i, look, &c)
        case .updateWait: updateWait(i, look, &c)
        case .updateUnpack: updateUnpack(i, look, &c)
        case .updateDone: updateDone(i, look, &c)
        case .typingAlong: typingAlong(i, look, &c)
        case .gamepad: gamepad(i, look, &c)
        case .popcorn: popcorn(i, look, &c)
        case .coding: coding(i, look, &c)
        case .appLaunched: appLaunched(i, look, &c)
        case .appQuit: appQuit(i, look, &c)
        case .usbIn: usbIn(i, look, &c)
        case .usbOut: usbOut(i, look, &c)
        case .newDisplay: newDisplay(i, look, &c)
        case .layoutSwitch: layoutSwitch(i, look, props, &c)
        case .breakHint: breakHint(i, look, &c)
        case .breakDesk: breakDesk(i, look, &c)
        case .catchOpen: catchOpen(i, look, &c)
        case .swallow: swallow(i, look, &c)
        case .shakeHead: shakeHead(i, look, &c)
        case .question: question(i, look, &c)
        case .alertWait, .questionWait: quietWait(i, look, question: state == .questionWait, &c)
        case .refill: refill(i, look, &c)
        case .exhausted: exhausted(i, look, &c)
        case .spawn: spawn(i, look, &c)
        case .recall: recall(i, look, &c)
        case .spawnDesk: spawnDesk(i, look, props, &c)
        case .recallDesk: recallDesk(i, look, props, &c)
        case .compact: compact(i, look, &c)
        case .tired: tired(i, look, &c)
        case .plugIn: plugIn(i, look, &c)
        case .thrown: thrown(i, look, &c)
        case .dizzy: dizzy(i, look, &c)
        case .splatRight: splat(i, look, &c)
        case .hookah: hookah(i, look, &c)
        case .hookahCloud: hookah(i, look, &c, cloud: true)
        case .meetingSoon: meetingSoon(i, look, &c)
        case .meetingNow: meetingNow(i, look, &c)
        case .splatLeft:
            var right = PixelCanvas()
            splat(i, look, &right)
            c.blit(right.mirrored(), x: 0, y: 0)
        case .alert: alert(i, cubes, look, &c)
        case .celebrate: celebrate(i, look, &c)
        case .sleep: sleep(i, look, &c)
        case .lowLimit: lowLimit(i, look, &c)
        case .error: error(i, cubes, look, &c)
        case .peek: peek(i, cubes, look, &c)
        case .burrowed: burrowed(i, cubes, gaze, &c)
        case .homeWork, .homeSleep, .homeDone: homeEyes(state, i, cubes, &c)
        case .homeAlert, .homeQuestion, .homeError, .homeMeeting: homeSignal(state, i, cubes, look, &c)
        case .peekHold: peekHold(i, cubes, look, &c)
        case .dive: dive(i, cubes, look, &c)
        case .dragged: dragged(i, look, gaze, &c)
        case .drop: drop(i, look, &c)
        case .talk: talk(i, look, &c)
        case .yawn: yawn(i, look, &c)
        case .shy: shy(i, look, &c)
        case .angry: angry(i, look, &c)
        case .flip: flip(i, look, &c)
        case .tumble: tumble(i, look, &c)
        case .drip: drip(i, look, &c)
        case .melt: melt(i, look, &c)
        case .wave, .questionWave: wave(i, look, question: state == .questionWave, &c)
        case .launch: launch(i, look, &c)
        case .purr: purr(i, look, &c)
        case .sneeze: sneeze(i, look, &c)
        case .headphonesOn: headphonesOn(i, look, &c)
        case .headphonesOff: headphonesOff(i, look, &c)
        case .music: music(i, look, &c)
        case .onAir: onAir(i, look, &c)
        case .overheated: overheated(i, look, &c)
        case .lowPower: lowPower(i, look, &c)
        case .offline: offline(i, look, &c)
        case .batteryFull: batteryFull(i, look, &c)
        case .screenshot: screenshot(i, look, &c)
        case .darkMode: darkMode(i, look, &c)
        case .lightMode: lightMode(i, look, &c)
        case .listenIn: listenIn(i, look, &c)
        case .listening: listening(i, look, &c)
        case .listenQuiet: listenQuiet(i, look, &c)
        case .listenOut: listenOut(i, look, &c)
        }
        overlays(state, i, props, &c)
    }

    /// Only the cube has a moving highlight. LM breathes through the crystal and the clip follows its eyes.
    static func idle(_ i: Int, _ look: Look, _ gaze: Gaze?, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.eyes = i == 10 || i == 12 ? .half : i == 11 ? .blink : .open
        switch look.figure {
        case .cube:
            s.highlightShift = (4...9).contains(i) || (13...16).contains(i) ? 1 : 0
            s.lookX = (18...21).contains(i) ? -1 : 0
        case .lidman:
            if s.freeTop && !look.reduceMotion {
                s.crystalLift = (4...7).contains(i) || (17...19).contains(i) ? 1 : 0
            }
            s.eyes = i == 12 || i == 15 ? .half : (13...14).contains(i) ? .closed : .open
            if (18...19).contains(i) { s.lookY = -1 }
        case .clip:
            if s.freeTop && !look.reduceMotion && gaze == nil {
                s.lean = (4...8).contains(i) ? -1 : (17...20).contains(i) ? 1 : 0
            }
            s.lookX = (3...6).contains(i) ? -1 : (16...18).contains(i) ? 1 : 0
        }
        if let gaze { s.lookX = gaze.x; s.lookY = gaze.y }
        c.body(s)
    }

    /// Stretch on waking. Keep the click hop separate, even when both share a cadence.
    static func wake(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.eyes = i < 2 ? .closed : i < 4 ? .half : (8...11).contains(i) ? .happy : .open
        s.mouth = i < 4 ? .tiny : i < 8 ? .yawn : i < 13 ? .smile : .flat
        s.h = [13, 12, 12, 13, 14, 15, 16, 16, 15, 14, 13, 14, 14, 14][i]
        switch look.figure {
        case .cube:
            s.w = s.h < 13 ? 18 : (s.h == 16 ? 14 : 16)
        case .lidman:
            if s.freeTop { s.crystalLift = [0, 0, 0, 1, 2, 3, 2, 2, 2, 1, 0, 0, 1, 0][i] }
        case .clip:
            if s.freeTop { s.lean = [-1, -2, -3, -4, -3, -1, 2, 3, 2, 0, -1, 1, 0, 0][i] }
        }
        c.body(s)
    }

    /// Trail the ascent, flick up on impact, then fall back against the body.
    static let scarfLift = [0, 0, 1, 0, -1, -1, -1, 0, 1, 2, 3, 2, 1, 0]

    static func hopFrame(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let (w, h, dy) = hop[i]
        var s = BodyStyle(look: look)
        s.w = w; s.h = h; s.dy = dy
        s.eyes = i == 1 || i == 2 ? .half : i == 10 ? .squeeze : .open
        s.lookY = dy < -2 ? -1 : 0
        s.mouth = dy < 0 ? .open : .flat
        s.scarfLift = scarfLift[i]
        c.body(s)
    }

    /// Focused typing, played from `TypingScript`: bursts of uneven length and pace with pauses between them.
    /// No smile here: seen every second for hours it got old; smiles come with the moments.
    static func working(_ i: Int, _ cubes: Bool, _ look: Look, _ props: WorkProps = [], _ c: inout PixelCanvas) {
        let beat = TypingScript.beats[i].beat
        let strain = props.strain
        var s = deskBody(look, props)
        var lit: [Int] = []
        switch beat {
        case .down(let key):
            // The key carries every stroke. Only the ends of bursts need a body accent.
            lit = [9 + 2 * key]
            if strain >= 1 { lit.append(9 + 2 * ((key + 3) % 7)) }
            if strain >= 2 { lit.append(9 + 2 * ((key + 5) % 7)) }
            if TypingScript.isAccent(i), look.figure != .clip { s.h = 13 }
            if strain >= 3, !look.reduceMotion, TypingScript.dips(i) {
                s.dx = i % 2 == 0 ? 1 : -1
            }
        case .up, .hitch: break
        case .read: s.lookY = 0; s.eyes = .open
        case .blink: s.lookY = 0; s.eyes = strain >= 3 ? .squeeze : .blink
        }
        let typing = beat != .read && beat != .blink
        if typing { s.eyes = .down }
        let elapsed = Int(TypingScript.starts[i])
        if s.freeTop && !look.reduceMotion {
            switch look.figure {
            case .lidman where s.h == 14:
                if beat == .read || (elapsed + 230) % 1560 < 620 { s.crystalLift = 1 }
            case .clip where typing && strain < 3:
                if (200...680).contains(elapsed % 840) { s.lean = (elapsed / 840).isMultiple(of: 2) ? -1 : 1 }
            default: break
            }
        }
        // Out of breath from 4 agents on: a held wobble, not a mouth that moves every beat.
        s.mouth = strain >= 2 ? .wobble : .flat
        if strain >= 2 { s.blush = 3 }
        let b = c.body(s)
        // Beats run 50–650 ms, so steam and spinning blocks follow the clock (100 ms steps), not the beat.
        let tick = elapsed / 100
        let top = figureTop(c, b, s)
        desk(&c, props, lit: lit, steam: tick % 6 < 3 ? tick % 3 : 0)
        strainMarks(&c, b, s, top: top, strain: strain, tick: tick)
        guard cubes else { return }
        c.agentCube(25, 24, Palette.teal, spin: tick)
        c.agentCube(25, 20, Palette.teal, spin: tick + 4)
    }

    /// The first row the figure reaches (LM's diamond, the paperclip's loop, a hat), read off the canvas.
    static func figureTop(_ c: PixelCanvas, _ b: BodyFrame, _ s: BodyStyle) -> Int {
        (0...b.y0).first { y in (b.x0...(b.x0 + s.w - 1)).contains { c.pixel($0, y) != nil } } ?? b.y0
    }

    /// Working with more agents (`WorkProps.strain`): a drop of sweat from 2, on both sides from 4; from 6
    /// steam puffs off the top and sparks fly off the keys. All of it follows the clock in slow steps.
    static func strainMarks(_ c: inout PixelCanvas, _ b: BodyFrame, _ s: BodyStyle, top: Int, strain: Int, tick: Int) {
        guard strain >= 1 else { return }
        let step = tick / 3
        for (x, phase) in [(b.x0 + 1, 0), (b.x0 + s.w - 2, 2)].prefix(strain >= 2 ? 2 : 1) {
            let y = b.y0 + 3 + ((step + phase) % 4) * 2
            c.set(x, y, Palette.sweat); c.set(x, y + 1, Palette.sweatDark)
        }
        guard strain >= 3 else { return }
        for (k, x) in [b.cx - 4, b.cx + 3].enumerated() {
            let rise = (step + k * 2) % 4
            let y = top - 2 - rise
            guard y >= 1 else { continue }
            c.set(x, y, Palette.steam)
            c.set(x + (rise % 2 == 0 ? 1 : -1), y - 1, Palette.steam)
            if rise < 2 { c.set(x, y + 1, Palette.mug) }
        }
        if step % 3 != 2 {
            let (x, y) = [(9, 20), (22, 20), (12, 19), (19, 19)][step % 4]
            c.set(x, y, Palette.amberLight); c.set(x, y - 1, Palette.amber)
        }
    }

    /// The body at the desk: lower, eyes on the keys, the headband once work has gone on long.
    static func deskBody(_ look: Look, _ props: WorkProps) -> BodyStyle {
        var s = BodyStyle(look: look)
        s.by = 25; s.lookY = 1
        s.headband = props.contains(.headband)
        return s
    }

    /// The keyboard sits in front, hiding the bottom of the body: it reads as typing at a desk. Columns 24+
    /// (and 0-4) belong to the agent stacks, so the desk stays within 8...23. The mug stands at its right end.
    static func desk(_ c: inout PixelCanvas, _ props: WorkProps, lit: [Int] = [], steam: Int = 0, mugShown: Bool = true) {
        c.fill(8, 22, 16, 4, Palette.keyboard)
        c.fill(9, 22, 14, 1, Palette.keyboardTop)
        for x in stride(from: 9, through: 22, by: 2) { c.set(x, 23, Palette.keyboardTop) }
        for x in lit { c.set(x, 23, Palette.tealLight) }
        if props.contains(.mug), mugShown { c.mug(19, 19, steam: steam, tea: props.contains(.tea)) }
        if props.contains(.lamp) { deskLamp(&c) }
    }

    /// An architect's desk lamp: base and pole in the gap left of the body, the arm reaching over the head,
    /// a cone shade with a lit bulb, and a warm beam falling over the pet and the keys.
    static func deskLamp(_ c: inout PixelCanvas) {
        let metal = Palette.lamp
        c.fill(5, 25, 4, 1, metal)                       // base
        c.fill(6, 8, 1, 17, metal)                       // pole
        for (x, y) in [(7, 7), (8, 7), (9, 6), (10, 6)] { c.set(x, y, metal) }   // arm
        c.fill(11, 5, 4, 1, metal)                       // shade, top
        c.fill(10, 6, 6, 1, metal)
        c.fill(9, 7, 8, 1, metal)                        // shade, rim
        c.fill(11, 8, 4, 1, Palette.keyGoldLit)          // bulb
        // The beam widens as it falls; translucent, so the pet shows through it.
        for y in 9...22 {
            let half = 1 + (y - 9) / 4
            for x in (13 - half)...(12 + half) where (8...23).contains(x) { c.tint(x, y, Palette.lampLight) }
        }
    }

    /// Flame shapes as (dx, dy, bright) above the wick, and the order they come in: it sways and dips.
    static let flames: [[(Int, Int, Bool)]] = [
        [(0, -1, false), (0, -2, true), (0, -3, true), (0, -4, false)],
        [(0, -1, false), (0, -2, true), (1, -3, true), (1, -4, false)],
        [(0, -1, false), (0, -2, true), (0, -3, false)],
        [(0, -1, false), (0, -2, true), (-1, -3, true), (-1, -4, false)],
    ]
    static let flicker = [0, 0, 1, 0, 2, 0, 3, 1, 0, 2, 0, 0, 3, 0, 1, 2]

    /// The candle some nights get instead of the lamp, in the same gap left of the body: cream wax on a
    /// brass dish, a flickering flame and a warm glow on the pet's side. It burns down through the night
    /// (`melt` 0...3): shorter, drips down the side, then a pool of wax.
    static func deskCandle(_ c: inout PixelCanvas, melt: Int, tick: Int) {
        let x = 5, height = [9, 7, 5, 4][max(0, min(3, melt))]
        let top = 25 - height
        glow(&c, cx: x + 1, cy: top - 3, radius: 5, color: Palette.candleGlow)
        c.fill(x - 1, 25, 5, 1, Palette.crownShade)                 // dish
        c.fill(x, top, 3, height, Palette.wax)                       // wax: edge, lit middle, shade
        c.fill(x, top, 1, height, Palette.waxEdge)
        c.fill(x + 2, top, 1, height, Palette.waxShade)
        c.set(x + 1, top, Palette.waxShade)                          // the dip around the wick
        if melt >= 1 {
            c.set(x, top + 1, Palette.wax); c.set(x, top + 2, Palette.wax)
            c.set(x + 2, top + 2, Palette.wax)
        }
        if melt >= 2 { c.fill(x - 1, 24, 5, 1, Palette.wax) }       // pool
        c.set(x + 1, top - 1, Palette.keyboard)                      // wick
        for (dx, dy, bright) in flames[flicker[tick % flicker.count]] {
            c.set(x + 1 + dx, top - 1 + dy, bright ? Palette.candle : Palette.candleDim)
        }
    }

    /// A translucent disc over what's already drawn, so it adds no clickable area.
    static func glow(_ c: inout PixelCanvas, cx: Int, cy: Int, radius: Int, color: RGBA) {
        for y in (cy - radius)...(cy + radius) {
            for x in (cx - radius)...(cx + radius) where (x - cx) * (x - cx) + (y - cy) * (y - cy) <= radius * radius {
                c.tint(x, y, color)
            }
        }
    }

    /// Follow a line with the eyes, then drop back to the keys. The clip follows a beat later.
    static func workReadLine(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        var s = deskBody(look, props)
        s.lookX = [0, -1, -2, -2, 0, 2, 2, 1, 0, 0][i]
        s.lookY = i == 0 || i >= 8 ? 1 : 0
        s.eyes = i == 1 || i == 7 ? .half : (i == 0 || i >= 8 ? .down : .open)
        s.mouth = (5...7).contains(i) ? .smile : .flat
        switch look.figure {
        case .cube: if (3...5).contains(i) { s.h = 15 }
        case .lidman: if s.freeTop && (2...5).contains(i) { s.crystalLift = 1 }
        case .clip: if s.freeTop { s.lean = (3...4).contains(i) ? -1 : (5...6).contains(i) ? 1 : 0 }
        }
        c.body(s)
        desk(&c, props, lit: i == 8 ? [11] : i == 9 ? [17] : [])
    }

    /// A quiet breath after long work. The keyboard and mug stay still as the body settles.
    static func workExhale(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        var s = deskBody(look, props)
        s.h = [14, 14, 15, 15, 16, 16, 16, 16, 15, 14, 13, 13, 13, 14, 14, 14, 14][i]
        if look.figure == .cube { s.w = (4...7).contains(i) ? 15 : (10...12).contains(i) ? 17 : 16 }
        if look.figure == .lidman && s.freeTop && (4...9).contains(i) { s.crystalLift = 1 }
        switch i {
        case 0, 1, 15, 16: s.eyes = .down
        case 2, 14: s.eyes = .half
        case 11...13: s.eyes = .happy
        default: s.eyes = .closed
        }
        s.lookY = i < 2 || i >= 15 ? 1 : 0
        s.mouth = (7...10).contains(i) ? .tiny : (11...14).contains(i) ? .smile : .flat
        c.body(s)
        desk(&c, props, lit: i == 16 ? [13] : [], steam: i / 6)
    }

    /// A sip of coffee from the mug already on the desk.
    static func workSip(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        let mugAt = [(19, 19), (18, 17), (16, 16), (15, 15), (15, 15), (15, 15), (17, 17), (19, 19), (19, 19), (19, 19)]
        var s = deskBody(look, props)
        s.lookY = 0
        s.eyes = i == 0 ? .open : (2...5).contains(i) ? .closed : (6...8).contains(i) ? .happy : .down
        s.mouth = (7...8).contains(i) ? .smile : .flat
        s.blush = (4...8).contains(i) ? 3 : 2
        if i == 0 { s.lookX = 1 }
        c.body(s)
        desk(&c, props, mugShown: false)
        let (x, y) = mugAt[i]
        c.mug(x, y, steam: (3...5).contains(i) ? 1 + i % 2 : 0, tea: props.contains(.tea))
    }

    /// A stretch at the desk: grows tall and thin with eyes squeezed shut, a little crackle at the sides.
    static func workStretch(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        let keys: [(Int, Int, Eyes, Mouth)] = [
            (16, 14, .open, .flat), (15, 15, .half, .flat), (14, 17, .closed, .open), (13, 18, .squeeze, .open),
            (13, 18, .closed, .open), (14, 17, .closed, .flat), (17, 13, .blink, .flat), (16, 14, .half, .flat),
            (16, 14, .open, .smile), (16, 14, .down, .flat),
        ]
        let (w, h, eyes, mouth) = keys[i]
        var s = deskBody(look, props)
        s.w = w; s.h = h; s.eyes = eyes; s.mouth = mouth; s.lookY = 0
        let b = c.body(s)
        desk(&c, props)
        guard (3...4).contains(i) else { return }
        // Crackle: two tiny sparks beside the top corners.
        for x in [b.x0 - 2, b.x0 + w + 1] {
            c.set(x, b.y0 + 1, Palette.white)
            c.set(x + (x < b.x0 ? -1 : 1), b.y0, Palette.white)
        }
    }

    /// Stops typing to think: eyes up and to the side, thought dots appear one by one, then an idea lights
    /// up with a smile and the typing starts again.
    static func workThink(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        var s = deskBody(look, props)
        let idea = (8...9).contains(i)
        s.lookX = i >= 10 ? 0 : 1
        s.lookY = i >= 10 ? 1 : -1
        s.eyes = i >= 10 ? .down : idea ? .wide : (i == 5 ? .blink : .open)
        s.mouth = idea || i >= 10 ? .smile : .tiny
        c.body(s)
        desk(&c, props, lit: i >= 10 ? [13 + (i - 10) * 6] : [])
        let dots = min(3, max(0, i - 1))
        if !idea, i < 10 {
            for k in 0..<dots { c.set(19 + k * 2, 8 - k, Palette.shade) }
        }
        if idea {
            c.set(23, 4, Palette.amber); c.fill(22, 5, 3, 1, Palette.amber); c.set(23, 6, Palette.amber)
            if i == 8 { c.set(21, 3, Palette.amber); c.set(25, 3, Palette.amber) }
        }
    }

    /// A burst of fast typing: every frame a key, a little shake, speed lines beside the keyboard.
    static func workRush(_ i: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        var s = deskBody(look, props)
        let done = i == 16
        s.dx = done ? 0 : (i % 4 == 1 ? 1 : i % 4 == 3 ? -1 : 0)
        s.h = done ? 14 : 14 - i % 2
        s.eyes = done ? .happy : .down
        s.mouth = done ? .smile : .flat
        c.body(s)
        let keys = [9, 21, 13, 17, 11, 19, 15, 9, 21, 11, 17, 13, 19, 15, 21, 9]
        desk(&c, props, lit: done ? [] : [keys[i], keys[(i + 5) % keys.count]])
        guard !done else { return }
        if i % 2 == 0 { c.set(6, 23, Palette.keyboardTop); c.set(25, 23, Palette.keyboardTop) }
        else { c.set(6, 24, Palette.keyboardTop); c.set(25, 24, Palette.keyboardTop) }
    }

    /// Looks over at the agent blocks on one side (-1: Codex on the left, 1: Claude on the right), then back
    /// to the keys.
    static func glance(_ i: Int, _ side: Int, _ look: Look, _ props: WorkProps, _ c: inout PixelCanvas) {
        var s = deskBody(look, props)
        let away = (1...5).contains(i)
        s.lookX = away ? side * 2 : (i == 0 || i == 6 ? side : 0)
        s.lookY = away ? 0 : 1
        s.dx = away ? side : 0
        s.eyes = i == 4 ? .blink : i == 7 ? .down : .open
        c.body(s)
        desk(&c, props)
    }

    /// Holds up a little YubiKey in front: looks down at it, then up at you, the gold pad blinking like the
    /// real one and rings pulsing out of it, until it's touched.
    static func touchKey(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        let atKey = i < 4
        s.lookY = atKey ? 1 : 0
        s.lookX = atKey ? 0 : 0
        s.eyes = atKey ? .down : (i == 6 ? .blink : .wide)
        s.mouth = atKey ? .flat : .open
        s.blush = 2
        let b = c.body(s)
        let bob = i % 4 < 2 ? 0 : -1
        // Held a row above the bottom edge, so a band of the body separates it from the dark outline.
        yubiKey(&c, x: b.cx - 4, y: 20 + bob, lit: i % 2 == 0)
        // Rings around the pad: one pixel out, then two, then gone.
        let (px, py) = (b.cx + 1, 20 + bob + 1)
        let r = i % 4
        if r == 1 || r == 2 {
            let d = r + 1
            for (dx, dy) in [(-d, 0), (d + 1, 0), (0, -d), (1, -d), (0, d + 1), (1, d + 1)] {
                c.set(px + dx, py + dy - (dy > 0 ? 1 : 0), Palette.keyGoldLit)
            }
        }
    }

    /// From home: out of the hole with the key held up under it, pad blinking.
    static func touchKeyHome(_ i: Int, _ props: Bool, _ look: Look, _ c: inout PixelCanvas) {
        home(&c, look: look, by: 16, lookX: 0, eyes: i < 4 ? .down : (i == 6 ? .blink : .wide), props: props, glow: .glow)
        let bob = i % 4 < 2 ? 0 : -1
        yubiKey(&c, x: 12, y: 17 + bob, lit: i % 2 == 0)
        if i % 4 == 1 || i % 4 == 2 {
            let y = 17 + bob + 1
            c.set(15, y, Palette.keyGoldLit); c.set(20, y, Palette.keyGoldLit)
        }
    }

    /// Touched: the key goes away, a little hop and a check mark.
    static func touchDone(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let hop = [0, -1, -2, -1, 0, 0, 0, 0]
        var s = BodyStyle(look: look)
        s.dy = hop[i]
        s.eyes = i < 2 ? .open : .happy
        s.mouth = .smile
        s.blush = i >= 3 ? 3 : 2
        let b = c.body(s)
        if i < 2 { yubiKey(&c, x: b.cx - 4, y: 22 + i, lit: false) }
        guard i >= 3 else { return }
        // Check mark above the head.
        let (x, y) = (b.cx + 6, b.y0 - 5)
        for (dx, dy) in [(0, 2), (1, 3), (2, 2), (3, 1), (4, 0)] { c.set(x + dx, y + dy, Palette.tealLight) }
        for (dx, dy) in [(0, 3), (1, 4), (2, 3), (3, 2), (4, 1)] { c.set(x + dx, y + dy, Palette.teal) }
    }

    /// A YubiKey lying sideways: plug on the left, black body, round gold pad near the right end.
    /// Where a status battery goes (low power, a low battery): top left, clear of hats and the agent blocks.
    static let batterySpot = (x: 2, y: 5)

    static func yubiKey(_ c: inout PixelCanvas, x: Int, y: Int, lit: Bool) {
        // A USB stick: a bigger silver plug with its contacts, so the black body reads as a key.
        c.fill(x - 1, y + 1, 3, 2, Palette.keyPlug)
        c.set(x - 1, y + 1, Palette.keyboardTop)
        c.fill(x + 2, y, 8, 4, Palette.keyBody)
        c.fill(x + 5, y + 1, 2, 2, lit ? Palette.keyGoldLit : Palette.keyGold)
        c.set(x + 9, y, Palette.keyPlug)   // the key ring hole
    }

    static func exclamation(x: Int, y: Int, on c: inout PixelCanvas) {
        c.fill(x, y, 2, 3, Palette.amber)
        c.fill(x, y + 4, 2, 1, Palette.amber)
    }

    static func alert(_ i: Int, _ cubes: Bool, _ look: Look, _ c: inout PixelCanvas) {
        let hops = [0, 0, -1, -2, -3, -2, -1, 0, 0, 0, 0, 0]
        var s = BodyStyle(look: look)
        s.cx = 14; s.dy = hops[i]
        s.w = i == 7 ? 18 : 16; s.h = i == 7 ? 12 : 14
        s.eyes = .wide; s.lookX = 1; s.mouth = .open; s.blush = 0
        let b = c.body(s)
        exclamation(x: b.cx - 1 + look.headMarkShift, y: b.y0 - 7, on: &c)
        guard cubes else { return }
        let cy = 24 - ((i + 6) % 12 < 3 ? 1 : 0)
        c.agentCube(26, cy, Palette.amber)
        if i % 4 < 2 { c.set(27, cy + 1, Palette.amberDark) }
    }

    /// One timeline for three gestures. Frame 12 is also the grounded smile under Reduce Motion.
    static func celebrationPose(_ i: Int, _ look: Look) -> BodyStyle {
        var s = BodyStyle(look: look)
        s.mouth = .smile
        s.eyes = (2...12).contains(i) ? .happy : .open
        s.blush = (2...13).contains(i) ? 3 : 2
        switch look.figure {
        case .cube:
            // Compress on landing, then bounce back just two pixels.
            s.h = [14, 12, 10, 15, 16, 15, 14, 14, 15, 16, 14, 10, 13, 15, 14, 14][i]
            s.w = [16, 18, 20, 16, 14, 14, 16, 16, 16, 14, 16, 20, 18, 16, 16, 16][i]
            s.dy = [0, 0, 0, -2, -6, -8, -9, -9, -7, -4, -1, 0, 0, -2, 0, 0][i]
            if i == 11 { s.eyes = .squeeze }
        case .lidman:
            // The crystal leads the drop up and settles a beat later.
            s.h = [14, 13, 12, 12, 14, 14, 14, 14, 14, 14, 14, 13, 12, 13, 14, 14][i]
            s.w = [16, 18, 20, 18, 16, 16, 16, 16, 16, 16, 16, 16, 20, 18, 16, 16][i]
            s.dy = [0, 0, 0, 0, -1, -2, -3, -3, -3, -2, -1, 0, 0, 0, 0, 0][i]
            if s.freeTop {
                s.crystalLift = [0, 0, 1, 3, 3, 2, 0, 0, 0, 1, 2, 3, 3, 1, 1, 0][i]
                s.crystalX = (3...5).contains(i) ? -1 : (9...11).contains(i) ? 1 : 0
            }
        case .clip:
            s.h = [14, 12, 11, 10, 12, 14, 15, 15, 14, 13, 12, 12, 13, 14, 14, 14][i]
            s.dy = [0, 0, 0, 0, 0, -1, -2, -2, -1, 0, 0, 0, 0, 0, 0, 0][i]
            if s.freeTop { s.lean = [0, -2, -3, -4, -3, 0, 3, 4, 3, 1, -1, -2, -1, 1, 0, 0][i] }
        }
        if s.wideAccessory { s.w = min(18, s.w) }
        return s
    }

    static func celebrate(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        c.body(celebrationPose(i, look))
        guard (5...12).contains(i) else { return }
        // Even a raised waiting block starts at row 7. Keep both sparks above that row.
        let y = [5, 4, 4, 3, 3, 2, 2, 1][i - 5]
        let right = look.accessory == .none && look.extras.isEmpty ? 26 : 28
        c.sparkle(right, y, Palette.amber, big: i < 10)
        c.sparkle(31 - right, min(5, y + 1), Palette.teal, big: i < 11)
    }

    /// Asleep in a nightcap, a bubble growing and popping at the nose.
    static func sleep(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let exhale = i % 4 < 2 ? 0 : 1
        var s = BodyStyle(look: look)
        // A pixel left of the middle, which leaves room for the bubble off its right side.
        s.cx = 15
        s.w = 16 + 2 * exhale; s.h = 14 - exhale
        s.eyes = .closed; s.mouth = .none; s.nightcap = true
        let b = c.body(s)
        let radius = [0, 0, 1, 1, 2, 2, 3, 3, 0, 0, 0, 0][i]
        // Off the right side at nose height: a pixel clear of the outline even at its biggest on the out-breath,
        // and still on the canvas.
        let bx = 28, by = b.y0 + 9
        if radius > 0 {
            c.circle(bx, by, radius: radius, Palette.bubble)
            c.set(bx - 1, by - radius + 1, Palette.white)
        }
        if i == 8 { c.sparkle(bx, by, Palette.bubble, big: true) }
    }

    static func lowLimit(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.w = 14; s.h = 13
        s.dx = i < 6 && i % 2 == 1 ? 1 : 0
        s.eyes = .worry; s.mouth = .wobble; s.drain = 6; s.blush = 0
        let b = c.body(s)
        let y = b.y0 + 2 + i / 2
        if y < b.y0 + 12 {
            c.set(b.x0 + 14, y, Palette.sweat)
            c.set(b.x0 + 14, y + 1, Palette.sweatDark)
        }
    }

    /// A red flash and a shake, then dizzy: spiral eyes, stars circling the head.
    static func error(_ i: Int, _ cubes: Bool, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.blush = 0
        if i < 6 {
            let shake = [-2, 2, -2, 2, -1, 1]
            s.cx = 14; s.dx = shake[i]; s.eyes = .cross; s.mouth = .wobble
            if (1...4).contains(i) { s.skin = .error }
            c.body(s)
        } else {
            let k = i - 6
            let sway = [0, 1, 1, 0, -1, -1, 0, 1, 0, 0][k]
            s.cx = 14; s.dx = sway; s.eyes = .spiral; s.mouth = .wobble
            let b = c.body(s)
            for n in 0..<3 {
                let t = (Double(k) / 10 + Double(n) / 3) * 2 * .pi
                // Orbiting a row clear of the outline, and above a hat.
            let x = b.cx + jsRound(cos(t) * 5), y = max(3, b.y0 - 5 - s.headroom) + jsRound(sin(t) * 2)
                c.sparkle(x, y, n % 2 == 1 ? Palette.amber : Palette.amberLight, big: true)
            }
        }
        guard cubes else { return }
        c.agentCube(26, 24, Palette.errorFill)
        if i % 4 < 2 { c.set(27, 25, Palette.errorDark) }
    }

    static func peek(_ i: Int, _ props: Bool, _ look: Look, _ c: inout PixelCanvas) {
        var by = 6
        if (6...11).contains(i) {
            let t = 1 - Double(i - 5) / 6
            by = 6 + jsRound(10 * (1 - t * t * t))
        } else if (12...21).contains(i) {
            by = 16
        } else if (22...24).contains(i) {
            by = 16 - jsRound(10 * Double(i - 21) / 3)
        }
        let lookX = (13...16).contains(i) ? -1 : (17...20).contains(i) ? 1 : 0
        home(&c, look: look, by: by, lookX: lookX, eyes: i == 21 ? .blink : .open, props: props,
             glow: i == 3 || i == 26 ? .glowBlink : .glow)
    }

    /// Hidden at home: only two glowing eyes in the dark, glancing around and blinking now and then.
    static func burrowed(_ i: Int, _ props: Bool, _ gaze: Gaze?, _ c: inout PixelCanvas) {
        let look = gaze?.x ?? ((4...6).contains(i) ? -1 : (12...13).contains(i) ? 1 : 0)
        drawHole(&c, props: props)
        c.eyes(16 + look, 1, i == 10 ? .glowBlink : .glow)
    }

    /// Generic still peek for a reduced-motion greeting.
    static func peekHold(_ i: Int, _ props: Bool, _ look: Look, _ c: inout PixelCanvas) {
        let looks = [-1, -1, -1, 0, 1, 1, 1, 0, 0, 0]
        home(&c, look: look, by: 16, lookX: looks[i], eyes: i == 8 ? .blink : .wide, props: props, glow: .glow)
    }

    /// Pulled into the hole after a drop near home: squash, then a fast slide up.
    static func dive(_ i: Int, _ props: Bool, _ look: Look, _ c: inout PixelCanvas) {
        let keys = [(18, 12, 16), (14, 16, 15), (14, 16, 12), (14, 15, 9), (16, 14, 7), (16, 14, 6)]
        let (w, h, by) = keys[i]
        home(&c, look: look, by: by, w: w, h: h, lookX: 0, eyes: i == 0 ? .squeeze : .open, props: props, glow: .glow)
    }

    /// LM comes out of the hole 2 rows less than the cube: just his eyes and the round bottom of the drop.
    static let lidManPeekRaise = 2
    /// The paperclip's eyes sit 6 rows higher than the cube's, up on its loop: it hangs out 6 rows further
    /// so they clear the hole.
    static let clipPeekDrop = 6

    static func home(_ c: inout PixelCanvas, look: Look, by: Int, w: Int = 16, h: Int = 14, lookX: Int,
                             eyes: Eyes, props: Bool, glow: Eyes) {
        var s = BodyStyle(look: look)
        s.by = switch look.figure {
        case .lidman: by - lidManPeekRaise
        case .clip: by + clipPeekDrop
        case .cube: by
        }
        s.w = w; s.h = h; s.shadow = false
        s.inHole = true
        s.lookX = lookX
        s.eyes = eyes
        c.body(s)
        drawHole(&c, props: props)
        if by <= 8 { c.eyes(16, 1, glow) }
    }

    /// The black hole: the hardware notch, or the burrow drawn on screens without one.
    static func drawHole(_ c: inout PixelCanvas, props: Bool) {
        c.fill(5, 0, 22, 5, Palette.notch)
        c.fill(6, 5, 20, 1, Palette.notch)
        if props {
            c.fill(0, 0, 5, 2, Palette.menuBar)
            c.fill(27, 0, 5, 2, Palette.menuBar)
        }
    }

    /// Follow the drag with the eyes. Let the crystal trail and the wire flex.
    static func dragged(_ i: Int, _ look: Look, _ gaze: Gaze?, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.w = 14; s.h = 17; s.by = 23; s.shadow = false
        let dx = look.reduceMotion ? 0 : (gaze?.x ?? 0)
        s.lookX = dx; s.lookY = -1; s.mouth = .tiny
        switch look.figure {
        case .cube: s.dx = dx
        case .lidman: if s.freeTop { s.crystalX = -dx; s.crystalLift = abs(dx) }
        case .clip: if s.freeTop { s.lean = dx }
        }
        if i == 8 && !look.reduceMotion { s.eyes = .blink }
        c.body(s)
    }

    /// The body settles first, then the crystal or wire catches up.
    static func drop(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.dy = [-9, -6, -3, -1, 0, -1, 0, 0, 0, 0, 0, 0][i]
        s.h = [16, 16, 16, 15, 11, 16, 13, 15, 14, 14, 14, 14][i]
        s.scarfLift = [1, 2, 3, 3, 2, 1, 0, 1, 0, 0, 0, 0][i]
        s.eyes = i == 4 ? .squeeze : i < 4 ? .wide : i < 8 ? .happy : .open
        s.mouth = i < 5 ? .tiny : .smile
        switch look.figure {
        case .cube:
            s.w = [14, 14, 14, 15, 19, 15, 17, 16, 16, 16, 16, 16][i]
            if s.wideAccessory { s.w = min(16, s.w) }
        case .lidman: if s.freeTop { s.crystalLift = [0, 0, 0, 0, 3, 1, 0, 2, 1, 0, 0, 0][i] }
        case .clip: if s.freeTop { s.lean = [-1, -1, 0, 1, 3, 1, -2, -1, 1, 0, 0, 0][i] }
        }
        c.body(s)
    }

    static func talk(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let mouths: [Mouth] = [.open, .flat, .smile, .flat, .open, .flat, .flat, .smile]
        var s = BodyStyle(look: look)
        // Shifted toward the bubble, but clear of the Codex column on the left.
        s.cx = 12; s.w = 14; s.lookX = 1
        s.eyes = i == 6 ? .blink : .open
        s.mouth = mouths[i]
        c.body(s)
        c.fill(19, 6, 12, 9, look.skin.outline)
        c.fill(20, 7, 10, 7, Palette.white)
        c.set(19, 15, look.skin.outline); c.set(18, 16, look.skin.outline); c.set(20, 14, Palette.white)
        let first = min(7, (i + 1) * 2), second = max(0, min(5, (i - 2) * 2))
        c.fill(21, 9, first, 1, look.skin.shade)
        if second > 0 { c.fill(21, 11, second, 1, look.skin.shade) }
    }

    /// A rare idle fidget: stretches tall with a big yawn, a tear, then settles.
    static func yawn(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let keys: [(Int, Int, Eyes, Mouth)] = [
            (16, 14, .open, .flat), (17, 13, .half, .flat), (13, 17, .closed, .open), (12, 19, .closed, .yawn),
            (12, 19, .closed, .yawn), (13, 17, .closed, .open), (18, 12, .closed, .flat), (16, 14, .blink, .flat),
            (16, 14, .half, .flat), (16, 14, .open, .smile),
        ]
        let (w, h, eyes, mouth) = keys[i]
        var s = BodyStyle(look: look)
        s.w = w; s.h = h; s.eyes = eyes; s.mouth = mouth
        let b = c.body(s)
        if (4...6).contains(i) { c.set(b.x0 + 1, b.y0 + 6, Palette.sweat) }
    }

    /// Fussed over (cursor lingering): looks, then looks away blushing, a little heart.
    static func shy(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.eyes = i <= 3 ? .open : i <= 7 ? .shy : .happy
        s.blush = i <= 3 ? 2 : 3
        s.lookX = i <= 3 ? min(1, i) : -1
        s.mouth = i >= 4 ? .wobble : .flat
        c.body(s)
        if (5...7).contains(i) { c.set(6, 9, Palette.pink); c.set(5, 8, Palette.pink); c.set(7, 8, Palette.pink) }
    }

    /// Clicked too often: flinches, then puffs up with a frown, a cross mark and steam.
    static func angry(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let flinch = i < 6 && i % 2 == 1, puffed = i >= 6
        var s = BodyStyle(look: look)
        s.w = puffed ? 18 : 16; s.h = puffed ? 15 : 14
        s.eyes = i < 6 ? (flinch ? .squeeze : .open) : .half
        s.brow = i >= 5 ? .angry : nil
        s.mouth = puffed ? .pout : .flat
        s.blush = 0
        let b = c.body(s)
        guard puffed else { return }
        // The cross mark sits clear of the corner (and of a hat), where the outline can't swallow it.
        let r = Palette.errorFill, mx = b.x0 + s.w - 2, my = max(1, b.y0 - 3 - s.headroom)
        c.set(mx - 1, my, r); c.set(mx + 1, my, r); c.set(mx, my - 1, r); c.set(mx, my + 1, r)
        for k in 0..<2 {
            let t = (i - 6 + k * 2) % 6
            c.set(b.x0 + 2 + k * 11, b.y0 - 2 - t, Palette.steam)
            c.set(b.x0 + 3 + k * 11, b.y0 - 3 - t, Palette.steam)
        }
    }

    /// Big task done: a somersault at the top of the jump and confetti raining down.
    /// Somersault keys: width, height, lift and angle. While turning, the body is square and the jump peaks
    /// lower, so the corners stay on the canvas. A faceless square looks the same every 90°, so only the
    /// angle past the last quarter turn shows; these step it 20° at a time (20, 40, 60, 80) so the turn
    /// reads as going forward.
    static let flipKeys = [
        (16, 14, 0, 0.0), (18, 12, 0, 0), (20, 10, 0, 0), (14, 17, -5, 0), (14, 14, -8, 20),
        (14, 14, -9, 130), (14, 14, -9, 240), (14, 14, -8, 350), (14, 17, -5, 360), (20, 10, 0, 0),
        (18, 12, 0, 0), (16, 15, 0, 0), (16, 14, 0, 0), (16, 14, 0, 0), (16, 14, 0, 0), (16, 14, 0, 0),
    ]

    static func flip(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let (w, h, dy, angle) = flipKeys[i]
        var s = BodyStyle(look: look)
        s.w = w; s.h = h; s.dy = dy
        s.rotation = angle.truncatingRemainder(dividingBy: 360)
        s.eyes = i >= 3 ? .happy : .open
        s.mouth = .smile
        s.blush = i >= 9 ? 3 : 2
        c.body(s)
        guard i >= 6 else { return }
        let colors = [Palette.amber, Palette.teal, Palette.pink, Palette.blue, Palette.amberLight, Palette.green]
        let t = Double(i - 6)
        for p in 0..<14 {
            let x = Double((p * 37) % 30 + 1) + Double((p * 13) % 5 - 2) * t * 0.3
            let y = 2 + t * 1.3 + Double((p * 7) % 4) + t * t * 0.12
            if y < 27 { c.set(jsRound(x), jsRound(y), colors[p % colors.count]) }
        }
    }

    /// A roll over its own edge to the right and back, pivoting on the bottom corner. It scoots over to the
    /// left to start (16, 14, 12, then 9) and back after, instead of jumping there.
    static func tumble(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        if i == 0 || i == 15 {
            var s = BodyStyle(look: look)
            s.cx = 14
            c.body(s)
            return
        }
        roll(i - 1, look, &c)
    }

    private static func roll(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let dir = i < 7 ? 1.0 : -1.0, k = i % 7, start = i < 7 ? 9.0 : 23.0
        let angles = [0.0, 0, 22, 45, 68, 90, 90]
        let side = 14.0
        let squash = k == 1 || k == 5
        var s = BodyStyle(look: look)
        s.w = squash ? 16 : 14; s.h = squash ? 12 : 14
        s.eyes = (2...4).contains(k) ? .squeeze : .open
        s.mouth = (2...4).contains(k) ? .open : .flat
        if (2...4).contains(k) {
            // Pivot at the bottom corner in the direction of travel.
            let a = angles[k] * dir * .pi / 180
            let px = start + dir * side / 2, py = 26.0
            let vx = -dir * side / 2, vy = -side / 2
            let cx = px + vx * cos(a) - vy * sin(a), cy = py + vx * sin(a) + vy * cos(a)
            s.cx = jsRound(cx); s.by = jsRound(cy + Double(s.h) / 2)
            s.rotation = angles[k] * dir
        } else if i == 0 || i == 13 {
            s.cx = 12
        } else {
            s.cx = Int(k >= 5 ? start + dir * side : start)
        }
        c.body(s)
    }
}
