/// Small value types so PetCore stays free of AppKit and CoreGraphics.
public struct PetPoint: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct PetSize: Codable, Equatable, Sendable {
    public var width: Double
    public var height: Double
    public init(width: Double, height: Double) { self.width = width; self.height = height }
}

public struct PetRect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public func contains(_ p: PetPoint) -> Bool {
        p.x >= x && p.x < maxX && p.y >= y && p.y < maxY
    }
}

/// Where a card goes next to the pet (AppKit coordinates, y up): above it when there's room, otherwise
/// below, centered on it. When neither fits, beside it on the side with more room, so the card never ends
/// up under the pet; a card that grows (a translation coming in) is placed again the same way.
public enum CardPlacement {
    public static let gap = 4.0
    public static let margin = 8.0

    /// Leave room for non-scrolling controls before SwiftUI measures a card on a new screen.
    public struct HeightLimits: Equatable, Sendable {
        public let status: Double
        public let translation: Double
        public let history: Double

        public init(available: Double) {
            status = max(0, available - 2 * CardPlacement.margin)
            translation = max(64, min(480, available - 260))
            history = max(80, min(420, available - 240))
        }
    }

    /// SwiftUI can resize a hosted panel before layout completes. Its size may be correct while its
    /// bottom is off screen. Use the old frame only to prefer the same side of the pet.
    public static func frame(for content: PetSize, near pet: PetRect, in area: PetRect,
                             current: PetRect? = nil) -> PetRect {
        let size = PetSize(width: min(content.width, area.width), height: min(content.height, area.height))
        let above = current.map { $0.y + $0.height / 2 >= pet.y + pet.height / 2 } ?? true
        let point = origin(for: size, near: pet, in: area, preferAbove: above)
        return PetRect(x: point.x, y: point.y, width: size.width, height: size.height)
    }

    public static func origin(for size: PetSize, near pet: PetRect, in area: PetRect, preferAbove: Bool = true) -> PetPoint {
        let inset = min(margin, max(0, (area.width - size.width) / 2))
        let x = clamp(pet.x + pet.width / 2 - size.width / 2, area.x + inset, area.maxX - size.width - inset)
        let above = pet.maxY + gap, below = pet.y - gap - size.height
        for y in preferAbove ? [above, below] : [below, above] where y >= area.y && y + size.height <= area.maxY {
            return PetPoint(x: x, y: y)
        }
        let roomRight = area.maxX - pet.maxX, roomLeft = pet.x - area.x
        let side = roomRight >= roomLeft ? pet.maxX + gap : pet.x - gap - size.width
        let y = clamp(pet.y + pet.height / 2 - size.height / 2, area.y, area.maxY - size.height)
        return PetPoint(x: clamp(side, area.x, area.maxX - size.width), y: y)
    }

    /// `lower` wins when the range is empty (a card larger than the area): it stays on screen's start.
    private static func clamp(_ v: Double, _ lower: Double, _ upper: Double) -> Double {
        max(lower, min(v, upper))
    }
}
