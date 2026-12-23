import PetCore

extension SpriteFactory {
    /// Time for a break: the bubble with a steaming mug, a look out at you and a blink now and then.
    static func breakHint(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.eyes = i == 9 ? .blink : .open
        s.lookX = -1; s.lookY = -1
        s.mouth = .tiny
        s.blush = 2
        c.body(s)
        mugBubble(steam: i % 2, &c)
    }

    /// Keep the break's face and click target while the keyboard follows the ordinary typing score.
    /// No tool bubble or second mug competing with the reminder.
    static func breakDesk(_ i: Int, _ look: Look, _ c: inout PixelCanvas) {
        let step = PetState.breakHint.durations[0] * 1000
        let phase = Int(TypingScript.starts[i] / step) % PetState.breakHint.frameCount
        breakHint(phase, look, &c)
        var lit: [Int] = []
        if case .down(let key) = TypingScript.beats[i].beat { lit = [9 + 2 * key] }
        desk(&c, [], lit: lit)
    }

    /// Keep the bottom edge to the right of the fifth Codex block, even when it rises to row 7.
    static func mugBubble(steam: Int, _ c: inout PixelCanvas) {
        let ink = Palette.keyboard
        c.fill(5, 0, 7, 1, ink)
        c.fill(5, 7, 7, 1, ink)
        c.fill(4, 1, 1, 6, ink)
        c.fill(12, 1, 1, 6, ink)
        c.fill(5, 1, 7, 6, Palette.white)
        c.setIfEmpty(11, 8, ink)
        c.setIfEmpty(12, 9, ink)
        // A teal mug with a dark outline, coffee at the top and a handle, under two wisps of teal steam:
        // the old 4x4 brown mug with grey steam was a blob at 64 pt.
        c.pixelMap([
            "DDDDD.",
            "DCCCDD",
            "DMMMD.D",
            "DMMMDD",
        ], x: 5, y: 3, colors: ["D": Palette.keyboard, "C": Palette.coffee, "M": Palette.note])
        let wisps = steam == 0 ? [(6, 2), (7, 1), (8, 2)] : [(7, 2), (6, 1), (8, 1)]
        for (x, y) in wisps { c.set(x, y, Palette.tealLight) }
    }
}
