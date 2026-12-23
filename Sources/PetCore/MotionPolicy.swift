/// System Settings → Accessibility → Display → Reduce motion: no jumps, shakes or swings. The pet still
/// shows what's going on through its face and colors (spec §3.2).
public enum MotionPolicy {
    /// States whose animation is mostly movement hold one telling frame instead.
    public static func stillFrame(for state: PetState) -> Int? {
        switch state {
        case .burrowed, .homeWork, .homeSleep, .peekHold, .homeAlert, .homeQuestion, .homeError, .homeMeeting: 0
        case .alert, .alertWait: 0        // wide eyes and the "!"
        case .error: 6        // dizzy: spiral eyes, stars
        case .dragged: 0      // hanging under the cursor, no swing
        case .lowLimit: 8     // drained, worried, sweat drop, no shiver
        case .touchKey, .touchKeyHome: 0     // holding the key up, pad lit
        case .question, .questionWait: 0     // "?" over a tilted head
        case .exhausted: 0    // lying spent, clock above
        case .meetingNow: 0   // headset on, the alarm ringing
        case .music: 0        // eyes shut, notes on both sides, no bob
        case .onAir: 0        // the mic bubble with its red dot
        case .overheated: 2   // thermometer high, flushed, sweating
        case .lowPower: 0     // sleepy beside the yellow battery
        case .offline: 0      // the struck-through Wi-Fi bubble
        case .newspaper: 0    // reading, eyes over the paper
        case .breakHint, .breakDesk: 0    // the mug in its bubble
        case .catchOpen: 0    // mouth open, looking up
        case .listening: 0    // the mic held out, a wave coming in
        case .typingAlong: 1  // a key with a letter over the head
        case .gamepad, .popcorn, .coding: 0   // the gamepad, the bucket, the glasses and terminal
        default: nil
        }
    }

    /// One-shots that are pure movement are skipped altogether.
    public static func allowsOneShot(_ state: PetState) -> Bool {
        switch state {
        case .hopDesk, .purrDesk, .hop, .wake, .celebrate, .drop, .dive, .peek, .flip, .tumble, .drip, .melt, .yawn, .shy, .angry,
             .wave, .questionWave, .launch, .purr, .sneeze, .headphonesOn, .headphonesOff, .batteryFull, .screenshot,
             .darkMode, .lightMode,
             .workSip, .workReadLine, .workStretch, .workThink, .workRush, .workExhale, .glanceLeft, .glanceRight, .touchDone,
             .refill, .spawn, .recall, .spawnDesk, .recallDesk, .compact, .plugIn, .thrown, .dizzy, .splatLeft, .splatRight, .hookah, .hookahCloud,
             .listenIn, .listenOut,
             .appLaunched, .appQuit, .usbIn, .usbOut, .newDisplay, .layoutSwitch: false
        default: true
        }
    }

    /// A presentation frame that leaves the logical state and click action unchanged.
    public struct Cue: Equatable, Sendable {
        public let state: PetState
        public let frame: Int
    }

    /// Keep the mark visible after landing, and look up at the clock after the second bounce.
    static func settle(_ state: PetState, after frame: Int) -> Cue? {
        switch state {
        case .alert where frame == 8: Cue(state: .alertWait, frame: 0)
        case .question where frame == state.frameCount - 1: Cue(state: .questionWait, frame: 0)
        case .meetingNow where frame == state.frameCount - 1: Cue(state: .meetingSoon, frame: 2)
        default: nil
        }
    }

    public static func cue(for oneShot: PetState) -> Cue? {
        switch oneShot {
        case .celebrate, .flip: Cue(state: .celebrate, frame: 12)   // happy face, feet on the ground
        case .peek: Cue(state: .peekHold, frame: 0)          // out of the hole, looking
        case .shy: Cue(state: .shy, frame: 6)                // blushing, eyes away
        case .angry: Cue(state: .angry, frame: 8)            // puffed up, frowning
        case .touchDone: Cue(state: .touchDone, frame: 6)    // happy, check mark
        case .refill: Cue(state: .refill, frame: 10)         // full again, stretching
        case .plugIn: Cue(state: .plugIn, frame: 5)          // lightning bolt, happy
        case .dizzy: Cue(state: .dizzy, frame: 8)            // spiral eyes, stars
        case .usbIn: Cue(state: .usbIn, frame: 4)            // the stick held up, sparkles
        case .usbOut: Cue(state: .usbOut, frame: 2)          // the eject sign
        case .newDisplay: Cue(state: .newDisplay, frame: 6)  // the new screen with a copy on it
        case .layoutSwitch: Cue(state: .layoutSwitch, frame: 7) // the new layout's badge
        default: nil
        }
    }
}

/// The window can be fully visible, dimmed over a fullscreen app, or completely out of sight.
/// This policy applies only to gestures. Status loops and notification preferences are independent.
public enum ReactionVisibility: Sendable {
    case visible, dimmed, hidden

    public func allows(_ shot: PetState, repeatAlerts: Bool = false) -> Bool {
        switch self {
        case .visible: true
        case .hidden: false
        case .dimmed:
            switch shot {
            case .wave, .questionWave: repeatAlerts
            case .touchDone, .swallow, .shakeHead, .listenIn, .listenOut,
                 .hop, .purr, .hopDesk, .purrDesk, .angry, .drop, .dive, .thrown, .splatLeft, .splatRight: true
            default: false
            }
        }
    }
}
