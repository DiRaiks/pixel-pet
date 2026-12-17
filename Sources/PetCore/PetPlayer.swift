/// Frame clock for the pet: a looping base state plus an optional one-shot played on top of it.
public struct PetPlayer: Sendable {
    public private(set) var base: PetState
    public private(set) var oneShot: PetState?
    public private(set) var frame = 0
    private var accumulator = 0.0

    /// A wave can temporarily cover a settled reminder without replaying its entrance.
    private var baseCue: MotionPolicy.Cue?
    public var settledCue: MotionPolicy.Cue? { oneShot == nil ? baseCue : nil }
    public var repeatAlerts = false {
        didSet { if repeatAlerts { baseCue = nil } }
    }

    /// Caps catch-up after the app was suspended so we don't spin through thousands of frames.
    private static let maxCatchUp = 10.0

    public var state: PetState { oneShot ?? base }

    /// Time until the current frame ends, for scheduling exactly one wake-up per frame.
    public var timeToNextFrame: Double {
        settledCue == nil ? max(0, state.durations[frame] - accumulator) : .infinity
    }

    public init(base: PetState) {
        self.base = base
    }

    public mutating func setBase(_ state: PetState) {
        guard state != base else { return }
        base = state
        baseCue = nil
        if oneShot == nil { restart() }
    }

    public mutating func play(_ state: PetState) {
        if state.loops {
            oneShot = nil
            base = state
            baseCue = nil
        } else {
            oneShot = state
        }
        restart()
    }

    /// Returns true when the visible frame changed.
    @discardableResult
    public mutating func advance(by seconds: Double) -> Bool {
        guard settledCue == nil else { return false }
        accumulator = min(accumulator + seconds, Self.maxCatchUp)
        var changed = false
        while accumulator >= state.durations[frame] - 1e-9 {
            accumulator -= state.durations[frame]
            changed = true
            if !repeatAlerts, let cue = MotionPolicy.settle(state, after: frame) {
                baseCue = cue
                restart()
                break
            }
            if frame + 1 < state.frameCount {
                frame += 1
            } else if oneShot != nil {
                // Hand back to the base on its first frame; leftover one-shot time must not skip it.
                oneShot = nil
                restart()
                break
            } else {
                frame = state.loopStart
            }
        }
        return changed
    }

    private mutating func restart() {
        frame = 0
        accumulator = 0
    }
}
