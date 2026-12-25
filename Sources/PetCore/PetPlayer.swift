/// Frame clock for the pet: a looping base state plus an optional one-shot played on top of it.
public struct PetPlayer: Sendable {
    public private(set) var base: PetState
    public private(set) var oneShot: PetState?
    public private(set) var frame = 0
    private var accumulator = 0.0
    /// Reduce Motion can hold a single pose instead of playing a one-shot.
    public private(set) var heldCue: MotionPolicy.Cue?

    /// A wave can temporarily cover a settled reminder without replaying its entrance.
    private var baseCue: MotionPolicy.Cue?
    public var settledCue: MotionPolicy.Cue? { oneShot == nil ? baseCue : nil }
    public var repeatAlerts = false {
        didSet {
            if repeatAlerts, baseCue != nil {
                baseCue = nil
                if oneShot == nil { restart() }
            }
        }
    }

    /// Caps catch-up after the app was suspended so we don't spin through thousands of frames.
    private static let maxCatchUp = 10.0

    public var state: PetState { oneShot ?? base }

    /// Both the break clock and the idle check can notice a return. Only greet an idle user once,
    /// without cutting off a click, a finish or an earlier greeting.
    public func greeting(wasAsleep: Bool) -> PetState? {
        guard state == .idle, heldCue == nil else { return nil }
        return wasAsleep ? .wake : .hop
    }

    /// Quiet loops keep time independently of the entrance that owns the click.
    private var frameDuration: Double {
        if let cue = settledCue { return cue.state.durations[cue.frame] }
        return state.durations[frame]
    }

    /// Time until the current frame ends, for scheduling exactly one wake-up per frame.
    public var timeToNextFrame: Double {
        max(0, frameDuration - accumulator)
    }

    public init(base: PetState) {
        self.base = base
    }

    public mutating func setBase(_ state: PetState) {
        guard state != base else { return }
        // A reminder belongs only to its original wait. A new signal takes over from
        // decorative motion and from a still pose held under Reduce Motion.
        let startingWork = state == .working || state == .breakDesk
        if state.takesPriority(over: oneShot) || oneShot == .wake || oneShot == .wave || oneShot == .questionWave
            || (startingWork && oneShot?.isIdleGesture == true) {
            oneShot = nil
            clearHold()
        }
        base = state
        baseCue = nil
        if oneShot == nil { restart() }
    }

    /// Background reactions must yield before choosing a moving or a held pose.
    /// Dropping files is a direct interaction and still needs its acknowledgement.
    @discardableResult
    public mutating func react(_ shot: PetState, reduceMotion: Bool) -> Bool {
        guard !base.takesPriority(over: shot) || shot == .swallow || shot == .shakeHead
            || (base == .meetingNow && shot == .touchDone) else { return false }
        // Keep the update welcome or the first finish intact, including a reduced-motion smile.
        // Returning false also prevents a later finish from scheduling another break.
        if shot == .celebrate || shot == .flip {
            if oneShot == .updateDone || oneShot == .celebrate || oneShot == .flip || heldCue?.state == .celebrate { return false }
        }
        if oneShot == .homeDone { return false }
        if shot == .peek, oneShot == .peek || heldCue?.state == .peekHold { return false }
        if reduceMotion, !MotionPolicy.allowsOneShot(shot) {
            guard let cue = MotionPolicy.cue(for: shot) else { return false }
            heldCue = cue
        } else {
            play(shot)
        }
        return true
    }

    /// Check again at the end of a throw. The user may have received a request in flight.
    @discardableResult
    public mutating func playMovement(_ shot: PetState, reduceMotion: Bool) -> Bool {
        guard !reduceMotion, !base.needsAttention else { return false }
        play(shot)
        return true
    }

    /// Drop an obsolete gesture without replaying the entrance of the underlying signal.
    @discardableResult
    public mutating func discardIfNeeded(in visibility: ReactionVisibility) -> Bool {
        guard let shot = heldCue?.state ?? oneShot, !visibility.allows(shot, repeatAlerts: repeatAlerts) else {
            return false
        }
        clearHold()
        if oneShot != nil {
            oneShot = nil
            restart()
        }
        return true
    }

    public mutating func clearHold() {
        heldCue = nil
    }

    public mutating func play(_ state: PetState) {
        clearHold()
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
        accumulator = min(accumulator + seconds, Self.maxCatchUp)
        var changed = false
        while accumulator >= frameDuration - 1e-9 {
            accumulator = max(0, accumulator - frameDuration)
            changed = true
            if let cue = settledCue {
                baseCue = MotionPolicy.Cue(state: cue.state, frame: (cue.frame + 1) % cue.state.frameCount)
                continue
            }
            if !repeatAlerts, let cue = MotionPolicy.settle(state, after: frame) {
                baseCue = cue
                frame = 0
                continue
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
