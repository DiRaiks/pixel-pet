import Foundation

/// Drawing primitives for the cube: body with face, accessories and props.

enum Eyes { case open, half, blink, wide, happy, closed, worry, cross, glow, glowBlink, squeeze, spiral, down, shy }
enum Mouth { case none, flat, smile, open, wobble, yawn, pout, tiny }
enum Brow { case angry }

struct BodyStyle {
    var w = 16, h = 14, dx = 0, dy = 0, cx = 16, by = 26, ground = 27
    var eyes = Eyes.open, mouth = Mouth.flat, lookX = 0, lookY = 0
    var drain = -1
    var shadow = true
    var skin = Skin.lavender
    var accessory = Accessory.none
    var scarfLift = 0
    var blush = 2
    var brow: Brow?
    /// Highlight drifts down a pixel on the in-breath: breathing without moving the outline.
    var highlightShift = 0
    /// Local motion relative to the body. The clip's foot stays planted.
    var crystalLift = 0, crystalX = 0, lean = 0

    /// A rigid headpiece leaves no room for the crystal or wire to move independently.
    var freeTop: Bool { extras.isEmpty && !headband }

    /// Keep the tips of the brim and ear cups inside the agent columns even in a squash.
    var wideAccessory: Bool { extras.contains(.headphones) || accessory == .cap || accessory == .headphones }
    var nightcap = false
    /// Red sweatband with its knot on the right, for long work.
    var headband = false
    /// A call headset with a mic; it takes the place of a head accessory while it's on.
    var headset = false
    var figure = Figure.cube
    var extras: LookExtras = []
    /// Hanging out of the home hole: the top is hidden anyway, so LM isn't lowered to make room for his diamond.
    var inHole = false
    /// Degrees clockwise, around the body's center.
    var rotation = 0.0

    init(look: Look) {
        skin = look.skin
        accessory = look.accessory
        figure = look.figure
        extras = look.extras
    }

    /// Rows the cube's headwear rises above its top (LM's diamond is handled on its own).
    var headroom: Int {
        guard figure == .cube else { return 0 }
        if nightcap { return 5 }
        let party = extras.contains(.partyHat) && !accessory.isOnHead ? 9 : 0
        return max(accessory.height, party, extras.contains(.headphones) ? 3 : 0, headset ? 2 : 0)
    }
}

struct BodyFrame { let x0, y0, cx: Int }

extension Array {
    /// The element at `index`, or nil when it is out of range.
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

/// JavaScript's Math.round: halves round toward +infinity.
func jsRound(_ v: Double) -> Int { Int((v + 0.5).rounded(.down)) }

extension PixelCanvas {
    /// The body is drawn on its own canvas (with a margin for ears of props) and then copied in,
    /// rotated when asked, so face, blush and accessories turn with it.
    @discardableResult
    mutating func body(_ s: BodyStyle) -> BodyFrame {
        // LM's diamond needs room above the body, at least 4 rows, and the paperclip's loop 5 (4 and a row of
        // air), so the top of a big jump comes a bit lower.
        let lid = s.figure == .lidman, tall = s.figure.isTall
        // A hat gets the same: a jump that would carry it off the top of the canvas peaks lower instead.
        let room = switch s.figure {
        case .lidman: 4
        case .clip: 5
        case .cube: s.headroom
        }
        let lift = s.rotation == 0 && !s.inHole ? max(0, room - (s.by + s.dy - s.h)) : 0
        let cx = s.cx + s.dx, by = s.by + s.dy + lift, x0 = cx - s.w / 2, y0 = by - s.h
        if s.shadow {
            let sw = max(4, s.w - 2 - jsRound(Double(s.ground - 1 - by) / 1.5))
            fill(s.cx + s.dx - sw / 2, s.ground, sw, 1, Palette.shadow)
        }
        let m = tall ? 12 : 5
        var local = PixelCanvas(width: s.w + 2 * m, height: s.h + 2 * m)
        // Upright, LM's diamond and the clip's loop get only the rows above the body, so jumps squash them
        // instead of cutting them off.
        let above = s.rotation == 0 ? y0 : m
        switch s.figure {
        case .lidman: local.drawLidMan(s, at: m, face: s.rotation == 0, headroom: above)
        case .clip: local.drawClip(s, at: m, face: s.rotation == 0, headroom: above)
        case .cube: local.drawCube(s, at: m, face: s.rotation == 0)
        }
        if s.rotation == 0 {
            blit(local, x: x0 - m, y: y0 - m)
        } else {
            let centerY = Double(by) - Double(s.h) / 2
            blitRotated(local, centerX: Double(cx), centerY: centerY, degrees: s.rotation,
                        sourceCenterX: Double(m) + Double(s.w) / 2, sourceCenterY: Double(m) + Double(s.h) / 2)
            // A 1-pixel face falls apart when rotated; like hand-drawn spins, it stays upright on the turning body,
            // on the same rows as without rotation (props and blush turn with the body).
            if lid {
                lidManFace(s, cx: cx + s.lookX, ey: y0 + Self.lidEyeRow(s.h) + s.lookY, bottom: by)
            } else if s.figure == .clip {
                clipFace(s, cx: cx, top: y0, headroom: m)
            } else {
                let ey = y0 + max(3, jsRound(Double(s.h) * 0.3)) + s.lookY
                eyes(cx + s.lookX, ey, s.eyes, s.skin)
                mouth(cx + s.lookX, min(ey + 4, by - 4), s.mouth, s.skin)
            }
        }
        // Worn things that follow the body; not while turning (they would need turning too) or under the
        // call headset.
        if s.rotation == 0, !s.headset {
            if s.extras.contains(.headphones) { headphones(x0: x0, y0: y0, w: s.w, h: s.h, figure: s.figure, skin: s.skin) }
            if s.extras.contains(.partyHat), !s.accessory.isOnHead, !s.nightcap {
                // On LM it sits a little down the diamond, over its thin tip, so no sliver of the tip shows under it.
                // On the paperclip it sits half down the top bend, right over the eyes, and on the bend's middle
                // (left of the box's): the loop is too tall for a hat and its pompom above it.
                let top = switch s.figure {
                case .lidman: y0 - Int(min(Double(s.h) * 0.6, Double(max(y0, 4))).rounded(.down)) + 3
                case .clip: y0 - Self.clipRise(h: s.h, headroom: y0) + 4
                case .cube: y0
                }
                partyHat(cx: s.figure == .clip ? cx - 1 : cx, top: top, small: tall)
            }
        }
        return BodyFrame(x0: x0, y0: y0, cx: cx)
    }

    /// Draw on the local canvas so the knot stays attached through stretches and rotations.
    /// The face and anything held in front of the body get the final pixels.
    mutating func drawScarf(_ s: BodyStyle, at m: Int) {
        guard s.accessory == .scarf, s.h >= 6 else { return }
        let edge = Palette.scarfEdge, red = Palette.scarf, gold = Palette.scarfStripe
        let cx = m + s.w / 2, right = m + s.w - 1
        let knot = min(right - 1, cx + 4)
        let y = m + s.h - (s.figure == .clip ? 4 : 2)
        switch s.figure {
        case .cube:
            fill(m, y, s.w, 1, red)
            fill(m + 1, y + 1, s.w - 2, 1, edge)
            for x in stride(from: m + 1, to: right, by: 3) { set(x, y, gold) }
        case .lidman:
            let radius = min(6, s.w / 2)
            for x in (cx - radius)..<(cx + radius) {
                let row = (cx - 4..<cx + 4).contains(x) ? y : y - 1
                set(x, row, red); set(x, row + 1, edge)
            }
            set(cx - 3, y, gold)
        case .clip:
            fill(knot - 1, y - 1, 3, 3, edge)
            fill(knot, y - 1, 2, 2, red)
        }
        fill(knot - 1, y - 1, 2, 2, red)
        set(knot, y - 1, gold)
        // Fold the end in at the edge of the agent column and beside the home mark.
        let limit = (s.inHole ? 22 : 26) - (s.cx + s.dx - s.w / 2) + m
        for i in 1...4 where knot + i <= limit {
            let row = y + i * (1 - s.scarfLift) / 4
            set(knot + i, row, i == 3 ? gold : red)
            set(knot + i, row + 1, edge)
        }
    }

    private mutating func drawCube(_ s: BodyStyle, at m: Int, face: Bool) {
        let k = s.skin, w = s.w, h = s.h, hl = s.highlightShift
        // The highlight's lower row stays above the eyes: breathing down onto the eye row smeared the left eye.
        let eyeRow = max(3, jsRound(Double(h) * 0.3)) + s.lookY
        for y in 0..<h {
            for x in 0..<w {
                let edgeX = x == 0 || x == w - 1, edgeY = y == 0 || y == h - 1
                if edgeX && edgeY { continue }
                let inner = (x == 1 || x == w - 2) && (y == 1 || y == h - 2)
                let color: RGBA
                if edgeX || edgeY || inner { color = k.outline }
                else if y <= s.drain { color = k.empty }
                else if y == h - 2 { color = k.shade2 }
                else if y == h - 3 { color = k.shade }
                else if x == w - 2 && y > 1 { color = k.rim }
                else if (y == 2 + hl && (2...4).contains(x)) || ((x == 2 || x == 3) && y == 3 + hl && y < eyeRow) { color = k.highlight }
                else { color = k.fill }
                set(m + x, m + y, color)
            }
        }
        drawScarf(s, at: m)
        let cx = m + w / 2 + s.lookX
        let ey = m + max(3, jsRound(Double(h) * 0.3)) + s.lookY
        if face {
            eyes(cx, ey, s.eyes, k)
            // On a squashed body the mouth would fall onto (or below) the bottom edge; keep it inside.
            mouth(cx, min(ey + 4, m + h - 4), s.mouth, k)
        }
        if s.blush > 0 {
            // Cheeks stay where they are when the eyes look aside; following the gaze put one on the outline.
            let mid = m + w / 2
            fill(mid - 6, ey + 3, s.blush, 1, k.blush)
            fill(mid + 6 - s.blush, ey + 3, s.blush, 1, k.blush)
        }
        if face, s.brow == .angry {
            set(cx - 5, ey - 2, k.eye); set(cx - 4, ey - 1, k.eye)
            set(cx + 4, ey - 2, k.eye); set(cx + 3, ey - 1, k.eye)
        }
        let left = m, right = m + w - 1, top = m
        if s.headband, !s.accessory.isOnHead {
            fill(left + 1, top + 2, w - 2, 1, Palette.capRed)
            set(right + 1, top + 2, Palette.capRed); set(right + 2, top + 3, Palette.capRed)
        }
        if s.nightcap {
            fill(left + 1, top - 1, w - 7, 1, Palette.white)
            fill(left + 3, top - 2, w - 9, 1, Palette.capRed)
            fill(left + 5, top - 3, 3, 1, Palette.capRed)
            set(left + 7, top - 4, Palette.capRed)
            set(left + 8, top - 5, Palette.white); set(left + 9, top - 5, Palette.white)
            return
        }
        if s.headset {
            let g = Palette.accessoryDark
            fill(left + 1, top - 2, w - 2, 1, g)
            set(left, top - 1, g); set(right, top - 1, g)
            fill(left - 1, top + 3, 2, 5, g); fill(right, top + 3, 2, 5, g)
            // Mic boom from the left cup toward the mouth.
            for (x, y) in [(left, top + 8), (left + 1, top + 9), (left + 2, top + 9)] { set(x, y, g) }
            set(left + 3, top + 9, Palette.capRed)
            if s.accessory.isOnHead { return }
        }
        // Real headphones on take the place of a head accessory too (and of the accessory headphones).
        if s.extras.contains(.headphones), s.accessory.isOnHead || s.accessory == .headphones { return }
        switch s.accessory {
        case .none: break
        case .glasses:
            let g = Palette.accessoryDark
            for x in [cx - 5, cx + 1] {
                fill(x, ey - 1, 4, 1, g); fill(x, ey + 3, 4, 1, g)
                set(x, ey, g); set(x, ey + 1, g); set(x, ey + 2, g)
                set(x + 3, ey, g); set(x + 3, ey + 1, g); set(x + 3, ey + 2, g)
            }
            fill(cx - 1, ey, 2, 1, g)
        case .headphones:
            let g = Palette.accessoryDark
            fill(left + 1, top - 2, w - 2, 1, g)
            set(left, top - 1, g); set(right, top - 1, g)
            fill(left - 1, top + 3, 2, 5, g); fill(right, top + 3, 2, 5, g)
        case .cap:
            fill(left + 3, top - 2, w - 6, 2, Palette.capRed)
            fill(left + 1, top - 1, w - 2, 1, Palette.capRed)
            fill(right - 1, top - 1, 3, 1, Palette.capRed)
        case .beanie:
            // Knit hat pulled over the top edge, ribbed brim, a pompom.
            fill(left + 2, top - 3, w - 4, 1, Palette.beanie)
            fill(left + 1, top - 2, w - 2, 2, Palette.beanie)
            for x in stride(from: left + 1, through: right - 1, by: 2) { set(x, top, Palette.beanieRib) }
            fill(left + 1, top, 1, 1, Palette.beanie)
            fill(cx - 1, top - 5, 2, 2, Palette.beanieRib)
        case .crown:
            fill(cx - 4, top - 2, 8, 2, Palette.crownGold)
            fill(cx - 4, top - 1, 8, 1, Palette.crownShade)
            set(cx - 4, top - 3, Palette.crownGold); set(cx - 1, top - 4, Palette.crownGold)
            set(cx, top - 4, Palette.crownGold); set(cx + 3, top - 3, Palette.crownGold)
            set(cx - 1, top - 2, Palette.capRed); set(cx, top - 2, Palette.capRed)
        case .bow:
            let bx = right - 4
            fill(bx, top - 2, 2, 3, Palette.bowPink); fill(bx + 3, top - 2, 2, 3, Palette.bowPink)
            fill(bx + 2, top - 1, 1, 1, Palette.capRed)
        case .flower:
            // A daisy tucked at the top-left corner: petals round a yellow middle, a leaf below.
            let (fx, fy) = (left + 3, top - 1)
            fill(fx - 1, fy - 2, 3, 5, Palette.petal)
            fill(fx - 2, fy - 1, 5, 3, Palette.petal)
            set(fx, fy, Palette.petalCenter); set(fx, fy - 1, Palette.petalCenter)
            set(fx - 1, fy, Palette.petalCenter); set(fx + 1, fy, Palette.petalCenter)
            set(fx + 3, fy + 1, Palette.teal); set(fx + 4, fy + 2, Palette.teal)
        case .propeller:
            fill(cx - 4, top - 1, 8, 2, Palette.capRed)
            fill(cx - 4, top - 1, 4, 1, Palette.propellerBlue)
            fill(cx, top, 4, 1, Palette.propellerBlue)
            set(cx - 1, top - 2, Palette.metal); set(cx - 1, top - 3, Palette.metal)
            fill(cx - 4, top - 4, 3, 1, Palette.crownGold); fill(cx, top - 4, 3, 1, Palette.crownGold)
        case .sunglasses:
            for x in [cx - 5, cx + 1] { fill(x, ey - 1, 4, 3, Palette.lens); set(x + 1, ey - 1, Palette.white) }
            fill(cx - 1, ey - 1, 2, 1, Palette.lens)
            set(left + 1, ey - 1, Palette.lens); set(right - 1, ey - 1, Palette.lens)
        case .scarf: break // Drawn under the face on all three figures.
        case .mustache:
            // Handlebar: a thick bar under the nose, the ends curling up.
            let my = ey + 3, color = Palette.mustache
            fill(cx - 3, my, 6, 1, color)
            fill(cx - 2, my + 1, 4, 1, color)
            set(cx - 4, my, color); set(cx + 3, my, color)
            set(cx - 5, my - 1, color); set(cx + 4, my - 1, color)
        }
    }

    /// LM's face, shared by the upright body and the rotated one (where it's redrawn upright). Big white eyes
    /// with pupils following the gaze (lower when typing) need a body of 12+ rows; squashed frames and other
    /// expressions use the cube's eyes.
    mutating func lidManFace(_ s: BodyStyle, cx: Int, ey: Int, bottom: Int) {
        let k = s.skin
        if s.h >= 12, [.open, .wide, .down, .shy].contains(s.eyes) {
            // Pupils go where the face looks (the cursor, a glance), centered when it looks ahead.
            let pupil = s.lookX < 0 ? 0 : s.lookX > 0 ? 2 : 1, low = s.eyes == .down ? 1 : 0
            for ex in [cx - 5, cx + 1] {
                fill(ex, ey - 1, 4, 5, Palette.white)
                for (dx, dy) in [(0, -1), (3, -1), (0, 3), (3, 3)] { set(ex + dx, ey + dy, k.fill) }
                fill(ex + pupil, ey + low, 2, 2, k.eye)
            }
            mouth(cx, min(ey + 5, bottom - 3), s.mouth == .flat ? .smile : s.mouth, k)
        } else {
            eyes(cx, ey, s.eyes, k)
            // Too flat for a mouth below the eyes.
            if bottom - ey >= 6 { mouth(cx, min(ey + 4, bottom - 3), s.mouth == .flat ? .smile : s.mouth, k) }
        }
    }

    /// Low frames (a puddle) keep the eyes inside the body.
    static func lidEyeRow(_ h: Int) -> Int { h >= 10 ? max(4, jsRound(Double(h) * 0.45)) : max(1, (h - 3) / 2) }

    /// LM: a round drop with a V cut into its top, and above it, apart,
    /// a diamond (light left half, dark right half) whose lower point sits in that V. Big white eyes following
    /// the gaze, a smile (see `lidManFace`).
    mutating func drawLidMan(_ s: BodyStyle, at m: Int, face: Bool, headroom: Int) {
        let k = s.skin, w = s.w, h = s.h
        // A circle at the usual 16×14, stretched into an ellipse for tall frames (a splat against a wall).
        // Its center stays in the upper half so squashed and square frames still get a cut top (and the V
        // a nonzero width); those simply round off less at the bottom.
        let mid = Double(w) / 2, rx = Double(w) / 2, ry = rx * max(1, Double(h) / (Double(w) * 0.875))
        let cyc = min(max(Double(h) - ry, ry * 0.45), ry * 0.85)
        let half = rx * (1 - (cyc * cyc) / (ry * ry)).squareRoot(), depth = Double(h) * 0.16
        func notch(_ d: Double) -> Double { depth * (1 - min(d, half) / half) }
        func inBody(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < w, y < h else { return false }
            let px = Double(x) + 0.5, py = Double(y) + 0.5
            // More than half an ellipse, cut at the top corners like the logo's bowl.
            let dx = px - mid, dy = py - cyc
            return (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry) <= 1 && py >= notch(abs(dx))
        }
        for y in 0..<h {
            for x in 0..<w where inBody(x, y) {
                let edge = !inBody(x - 1, y) || !inBody(x + 1, y) || !inBody(x, y - 1) || !inBody(x, y + 1)
                let px = Double(x) + 0.5, py = Double(y) + 0.5
                // The logo's facet: the right side a shade darker, below the face.
                let wedge = (py / Double(h)) * half * 0.8
                let color: RGBA
                if edge { color = k.outline }
                else if y <= s.drain { color = k.empty }
                else if !inBody(x, y + 2) { color = k.shade2 }
                else if (mid + half) - px < wedge && py > Double(h) * 0.55 { color = k.shade }
                else if px < mid - half + 2 && py > 2 && py < Double(h) * 0.5 { color = k.highlight }
                else { color = k.fill }
                set(m + x, m + y, color)
            }
        }
        // The diamond, right above the V with only the two outlines between them.
        let apex = -min(Double(h) * 0.6, Double(max(headroom, 4)))
        let kw = half + 0.5
        func kBottom(_ d: Double) -> Double { notch(d) - 1.2 }
        let slope = (kBottom(kw) - apex) / kw
        func inKite(_ x: Int, _ y: Int) -> Bool {
            let px = Double(x) + 0.5, py = Double(y) + 0.5, d = abs(px - mid)
            return d <= kw && py >= apex + d * slope && py <= kBottom(d)
        }
        let shift = min(s.crystalLift, max(0, headroom + Int(apex.rounded(.down))))
        for y in Int(apex.rounded(.down))...0 {
            for x in 0..<w where inKite(x, y) {
                let edge = !inKite(x - 1, y) || !inKite(x + 1, y) || !inKite(x, y - 1) || !inKite(x, y + 1)
                let color = edge ? k.outline : (Double(x) + 0.5 < mid ? Palette.crystalLight : Palette.crystalDark)
                set(m + x + s.crystalX, m + y - shift, color)
            }
        }
        drawScarf(s, at: m)
        let cx = m + w / 2 + s.lookX
        let ey = m + Self.lidEyeRow(h) + s.lookY
        if face { lidManFace(s, cx: cx, ey: ey, bottom: m + h) }
        if s.blush > 0, ey + 4 < m + h - 1 {
            fill(cx - 7, ey + 4, s.blush, 1, k.blush)
            fill(cx + 7 - s.blush, ey + 4, s.blush, 1, k.blush)
        }
        if face, s.brow == .angry {
            set(cx - 5, ey - 3, k.eye); set(cx - 4, ey - 2, k.eye)
            set(cx + 4, ey - 3, k.eye); set(cx + 3, ey - 2, k.eye)
        }
    }

    mutating func eyes(_ cx: Int, _ ey: Int, _ kind: Eyes, _ k: Skin = .lavender) {
        let pair = [cx - 4, cx + 2], wide = [cx - 5, cx + 2]
        let e = k.eye
        switch kind {
        case .open:
            for x in pair { fill(x, ey, 2, 3, e); set(x, ey, k.eyeShine); set(x + 1, ey + 2, k.eyeShine2) }
        case .half: for x in pair { fill(x, ey + 1, 2, 2, e) }
        case .blink: for x in pair { fill(x, ey + 2, 2, 1, e) }
        case .wide: for x in wide { fill(x, ey - 1, 3, 4, e); set(x, ey - 1, k.eyeShine) }
        case .happy: for x in wide { set(x, ey + 2, e); set(x + 1, ey + 1, e); set(x + 2, ey + 2, e) }
        case .closed: for x in wide { set(x, ey + 1, e); set(x + 1, ey + 2, e); set(x + 2, ey + 1, e) }
        case .worry:
            for x in pair { fill(x, ey + 1, 2, 2, e); set(x, ey + 1, k.eyeShine) }
            set(pair[0], ey - 1, e); set(pair[0] + 1, ey - 2, e)
            set(pair[1], ey - 2, e); set(pair[1] + 1, ey - 1, e)
        case .cross:
            for x in wide { set(x, ey, e); set(x + 2, ey, e); set(x + 1, ey + 1, e); set(x, ey + 2, e); set(x + 2, ey + 2, e) }
        case .glow: for x in pair { fill(x, ey, 2, 2, Palette.glow) }
        case .glowBlink: for x in pair { fill(x, ey + 1, 2, 1, Palette.glow) }
        case .squeeze:
            for (i, x) in wide.enumerated() { set(x + (i == 0 ? 0 : 2), ey, e); set(x + 1, ey + 1, e); set(x + (i == 0 ? 0 : 2), ey + 2, e) }
        case .spiral:
            for x in wide {
                fill(x, ey - 1, 3, 1, e); set(x + 2, ey, e); set(x, ey, e); set(x, ey + 1, e); fill(x, ey + 2, 3, 1, e)
                set(x + 1, ey, k.eyeShine)
            }
        case .down: for x in pair { fill(x, ey + 1, 2, 2, e); set(x, ey + 2, k.eyeShine) }
        case .shy: for x in pair { fill(x - 1, ey + 1, 2, 2, e); set(x - 1, ey + 1, k.eyeShine) }
        }
    }

    mutating func mouth(_ cx: Int, _ y: Int, _ kind: Mouth, _ k: Skin = .lavender) {
        let e = k.eye
        switch kind {
        case .none: break
        case .flat: fill(cx - 1, y, 2, 1, e)
        case .smile: set(cx - 2, y, e); fill(cx - 1, y + 1, 2, 1, e); set(cx + 1, y, e)
        case .open: fill(cx - 1, y, 2, 2, e)
        case .wobble: set(cx - 2, y + 1, e); set(cx - 1, y, e); set(cx, y + 1, e); set(cx + 1, y, e)
        case .yawn: fill(cx - 2, y - 1, 4, 4, e); fill(cx - 1, y + 1, 2, 1, k.blush)
        case .pout: fill(cx - 1, y, 2, 2, e)
        case .tiny: set(cx, y, e)
        }
    }

    /// A small mug with its handle on the right; `steam` 0 for none, 1-2 for a wisp that drifts up.
    mutating func mug(_ x: Int, _ y: Int, steam: Int = 0, tea: Bool = false) {
        fill(x, y, 3, 3, Palette.mug)
        fill(x, y + 2, 3, 1, Palette.mugShade)
        fill(x, y, 3, 1, tea ? Palette.tea : Palette.coffee)
        // A tea bag's string and tag over the rim.
        if tea { set(x + 2, y - 1, Palette.mugShade); set(x + 3, y - 1, Palette.white) }
        set(x + 3, y + 1, Palette.mug)
        if steam > 0 { set(x + 1, y - 1 - steam, Palette.steam); set(x + 2 - steam % 2, y - 2 - steam, Palette.steam) }
    }

    /// A little copy of the pet for subagents: 5x4 in the skin's colors with two dot eyes.
    mutating func miniCube(_ x: Int, _ y: Int, _ skin: Skin) {
        fill(x, y, 5, 4, skin.outline)
        fill(x + 1, y + 1, 3, 2, skin.fill)
        set(x + 1, y + 1, skin.eye); set(x + 3, y + 1, skin.eye)
    }

    /// A battery seen from the side: 6x3 with a nub; `level` 0...4 cells filled.
    mutating func battery(_ x: Int, _ y: Int, level: Int, color: RGBA) {
        fill(x, y, 6, 3, Palette.accessoryDark)
        fill(x + 1, y + 1, 4, 1, Palette.mug)
        if level > 0 { fill(x + 1, y + 1, min(4, level), 1, color) }
        set(x + 6, y + 1, Palette.accessoryDark)
    }

    /// 3x3 agent block; `spin` walks a lighter pixel around its edge.
    mutating func agentCube(_ x: Int, _ y: Int, _ color: RGBA, spin: Int? = nil) {
        fill(x, y, 3, 3, color)
        guard let spin else { return }
        let ring = [(0, 0), (1, 0), (2, 0), (2, 1), (2, 2), (1, 2), (0, 2), (0, 1)]
        let (rx, ry) = ring[spin % ring.count]
        set(x + rx, y + ry, Palette.tealLight)
    }

    mutating func sparkle(_ x: Int, _ y: Int, _ color: RGBA, big: Bool) {
        set(x, y, color)
        guard big else { return }
        set(x - 1, y, color); set(x + 1, y, color); set(x, y - 1, color); set(x, y + 1, color)
    }

    mutating func circle(_ cx: Int, _ cy: Int, radius r: Int, _ color: RGBA) {
        for i in 0..<16 {
            let t = Double(i) / 16 * 2 * .pi
            set(cx + jsRound(cos(t) * Double(r)), cy + jsRound(sin(t) * Double(r)), color)
        }
    }
}
