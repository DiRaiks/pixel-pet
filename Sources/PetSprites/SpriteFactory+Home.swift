import PetCore

extension SpriteFactory {
    static func homeEyes(_ state: PetState, _ i: Int, _ props: Bool, _ c: inout PixelCanvas) {
        drawHole(&c, props: props)
        for x in [12, 18] {
            if state == .homeWork {
                let dx = [-1, 0, 1, 0, -1, 0, 0, 0][i]
                c.fill(x - 1 + dx, 2, 3, i == 6 ? 1 : 2, Palette.glow)
                c.set(x + 1 + dx, 2, RGBA(0x7BE6D1))
            } else {
                let y = state == .homeSleep ? 3 : 2
                c.set(x - 1, 5 - y, Palette.glow)
                c.fill(x, y, 2, 1, Palette.glow)
                c.set(x + 2, 5 - y, Palette.glow)
            }
        }
    }

    /// Keep a single outlined mark clear of the face on both light and dark desktops.
    static func homeSignal(_ state: PetState, _ i: Int, _ props: Bool, _ look: Look, _ c: inout PixelCanvas) {
        var s = BodyStyle(look: look)
        s.inHole = true; s.shadow = false
        s.dx = s.wideAccessory ? -3 : -2
        let rows: [String], color: RGBA
        switch state {
        case .homeAlert:
            s.by = 17; s.eyes = .wide; s.mouth = .tiny
            rows = ["..##...", "..##...", "..##...", "..##...", "..##...", ".......", "..##..."]
            color = RGBA(0xFFC457)
        case .homeQuestion:
            s.by = 18; s.lookX = 1; s.mouth = .open
            rows = [".####..", "##..##.", "....##.", "...##..", "..##...", ".......", "..##..."]
            color = RGBA(0xFFC457)
        case .homeError:
            s.by = 18; s.eyes = .squeeze; s.mouth = .wobble
            rows = ["##...##", ".##.##.", "..###..", "...#...", "..###..", ".##.##.", "##...##"]
            color = RGBA(0xFF937D)
        default:
            s.by = 17; s.lookX = -1; s.eyes = .down; s.mouth = .tiny
            rows = ["..###..", ".#...#.", "#..#..#", "#..##.#", "#.....#", ".#...#.", "..###.."]
            color = RGBA(0x9FE5FA)
        }
        if i == 1 { s.by += 1 }
        if i == 4 { s.eyes = .blink }
        if look.figure == .clip { s.by += clipPeekDrop }
        if look.figure == .lidman { s.by -= lidManPeekRaise }
        c.body(s)
        drawHole(&c, props: props)
        for (dy, row) in rows.enumerated() {
            for (dx, pixel) in row.enumerated() where pixel == "#" {
                let x = dx + 24, y = dy + 9
                for (u, v) in [(-1, 0), (1, 0), (0, 1), (0, -1)] {
                    c.setIfEmpty(x + u, y + v, RGBA(0x282044))
                }
                c.set(x, y, color)
            }
        }
    }
}
