/// A display: its full frame and the part not covered by the menu bar and Dock.
public struct PetScreen: Equatable, Sendable {
    public var frame: PetRect
    public var visible: PetRect
    public var displayID: String?

    public init(frame: PetRect, visible: PetRect, displayID: String? = nil) {
        self.frame = frame
        self.visible = visible
        self.displayID = displayID
    }
}

/// Offset from the full display origin, independent of the primary display, Dock and menu bar.
public struct DeskPosition: Codable, Equatable, Sendable {
    public let displayID: String
    public let offset: PetPoint

    public init?(origin: PetPoint, size: PetSize, screens: [PetScreen]) {
        guard let screen = Placement.bestScreen(for: origin, size: size, screens: screens),
              let id = screen.displayID else { return nil }
        displayID = id
        offset = PetPoint(x: origin.x - screen.frame.x, y: origin.y - screen.frame.y)
    }

    public func screen(in screens: [PetScreen]) -> PetScreen? {
        screens.first { $0.displayID == displayID }
    }
}

/// Where the pet window goes and how it stays on screen. Bottom-left origin, like AppKit.
public enum Placement {
    public static let margin = 24.0
    /// How far a flick carries the pet: release velocity times this many seconds.
    public static let throwTime = 0.12

    /// The screen whose full frame overlaps the pet most; nil when it is off every screen.
    /// Full frames (not visibleFrame) so a pet parked over a grown Dock still belongs to its screen.
    public static func bestScreen(for origin: PetPoint, size: PetSize, screens: [PetScreen]) -> PetScreen? {
        let pet = PetRect(x: origin.x, y: origin.y, width: size.width, height: size.height)
        let scored = screens.map { ($0, pet.overlapArea(with: $0.frame)) }.filter { $0.1 > 0 }
        return scored.max { $0.1 < $1.1 }?.0
    }

    public static func resolve(saved: PetPoint?, desk: DeskPosition? = nil, size: PetSize, screens: [PetScreen]) -> PetPoint {
        if let desk {
            // While unplugged, use the primary display temporarily. The old point may now belong to a third display.
            if let screen = desk.screen(in: screens) {
                let origin = PetPoint(x: screen.frame.x + desk.offset.x, y: screen.frame.y + desk.offset.y)
                return clamp(origin, size: size, in: screen.visible)
            }
        } else if let saved, let screen = bestScreen(for: saved, size: size, screens: screens) {
            return clamp(saved, size: size, in: screen.visible)
        }
        guard let first = screens.first?.visible else { return PetPoint(x: margin, y: margin) }
        return PetPoint(x: first.maxX - size.width - margin, y: first.y + margin)
    }

    public static func clamp(_ origin: PetPoint, size: PetSize, in area: PetRect) -> PetPoint {
        PetPoint(
            x: min(max(origin.x, area.x), area.maxX - size.width),
            y: min(max(origin.y, area.y), area.maxY - size.height)
        )
    }

    public enum Wall: Sendable { case left, right }

    /// Fast enough to tumble through the air.
    public static func isHardThrow(_ velocity: PetPoint) -> Bool {
        (velocity.x * velocity.x + velocity.y * velocity.y).squareRoot() >= 1200
    }

    /// Where a flick lands, and the side of the screen it runs into, if any (its aim was clamped there).
    public static func throwOutcome(from origin: PetPoint, velocity: PetPoint, size: PetSize,
                                    screens: [PetScreen]) -> (destination: PetPoint, wall: Wall?) {
        let destination = flickDestination(from: origin, velocity: velocity, size: size, screens: screens)
        // Only a hard throw whose aim went well past the side counts: a gentle drop over the edge (or a side
        // Dock) just lands.
        guard isHardThrow(velocity) else { return (destination, nil) }
        let aimed = origin.x + velocity.x * throwTime
        let wall: Wall? = aimed > destination.x + 20 && velocity.x > 0 ? .right
            : aimed < destination.x - 20 && velocity.x < 0 ? .left : nil
        return (destination, wall)
    }

    public static func flickDestination(from origin: PetPoint, velocity: PetPoint, size: PetSize,
                                        screens: [PetScreen]) -> PetPoint {
        let target = PetPoint(x: origin.x + velocity.x * throwTime, y: origin.y + velocity.y * throwTime)
        guard let screen = bestScreen(for: origin, size: size, screens: screens) ?? screens.first else { return target }
        return clamp(target, size: size, in: screen.visible)
    }
}

extension PetRect {
    func overlapArea(with other: PetRect) -> Double {
        let w = min(maxX, other.maxX) - max(x, other.x)
        let h = min(maxY, other.maxY) - max(y, other.y)
        return w > 0 && h > 0 ? w * h : 0
    }
}

/// Maps a point in the pet view (bottom-left origin, points) to a sprite pixel (top-left origin).
public enum SpriteHit {
    public struct Pixel: Equatable, Sendable {
        public let x: Int
        public let y: Int
    }

    public static func pixel(x: Double, y: Double, scale: Double, height: Int) -> Pixel {
        Pixel(x: Int((x / scale).rounded(.down)), y: height - 1 - Int((y / scale).rounded(.down)))
    }
}
