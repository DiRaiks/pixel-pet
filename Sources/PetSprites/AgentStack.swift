import PetCore

/// Columns of 3x3 agent blocks beside the pet, drawn on their own 32x32 overlay: Claude Code on the right,
/// Codex mirrored on the left.
public enum AgentStack {
    public static let x = 27
    static let holidayX = x + 1
    public static let leftX = 2
    public static let bottomY = 24
    public static let step = 4
    public static let maxVisible = PetBrain.stackCapacity

    public static func needsAnimation(_ cubes: [AgentCube], repeatAlerts: Bool) -> Bool {
        cubes.prefix(cubes.count > maxVisible ? maxVisible - 1 : maxVisible).contains {
            $0.status == .working || $0.status == .failed || (repeatAlerts && $0.status == .waiting)
        }
    }

    public static func canvas(for cubes: [AgentCube], left: [AgentCube] = [], tick: Int,
                              repeatAlerts: Bool = false, candleOnRight: Bool = false) -> PixelCanvas {
        var c = PixelCanvas()
        column(cubes, blockX: candleOnRight ? holidayX : x, mirrored: false, tick: tick, repeatAlerts: repeatAlerts, on: &c)
        column(left, blockX: leftX, mirrored: true, tick: tick, repeatAlerts: repeatAlerts, on: &c)
        return c
    }

    private static func column(_ cubes: [AgentCube], blockX: Int, mirrored: Bool, tick: Int,
                               repeatAlerts: Bool, on c: inout PixelCanvas) {
        let overflow = cubes.count > maxVisible
        let shown = overflow ? Array(cubes.prefix(maxVisible - 1)) : cubes
        for (k, cube) in shown.enumerated() {
            draw(cube, slot: k, x: blockX, dot: mirrored ? -1 : 3,
                 tick: tick, repeatAlerts: repeatAlerts, on: &c)
        }
        // The ellipsis spans five pixels. Keep it anchored above the flame so all three dots fit.
        if overflow {
            let y = bottomY - (maxVisible - 1) * step + 1
            let color = shown.allSatisfy { $0.status == .waiting } ? Palette.amber : Palette.shade
            for dx in stride(from: 0, through: 4, by: 2) { c.set(mirrored ? leftX + 2 - dx : x + dx, y, color) }
        }
    }

    /// `dot`: where the subagent dot sits relative to the block, on the outer side.
    private static func draw(_ cube: AgentCube, slot k: Int, x: Int, dot: Int, tick: Int,
                             repeatAlerts: Bool, on c: inout PixelCanvas) {
        var y = bottomY - k * step
        switch cube.status {
        case .idle:
            c.agentCube(x, y, Palette.agentIdle)
        case .done:
            c.agentCube(x, y, Palette.agentDone)
        case .working:
            c.agentCube(x, y, Palette.teal, spin: tick + k * 2)
        case .waiting:
            if repeatAlerts && (tick + k * 3) % 12 < 3 { y -= 1 }
            c.agentCube(x, y, Palette.amber)
            if repeatAlerts && tick % 4 < 2 { c.set(x + 1, y + 1, Palette.amberDark) }
        case .failed:
            c.agentCube(x, y, Palette.errorFill)
            if tick % 4 < 2 { c.set(x + 1, y + 1, Palette.errorDark) }
        }
        if cube.subagents > 0 { c.set(x + dot, y, Palette.tealLight) }
    }
}
