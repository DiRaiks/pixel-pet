/// Every animation the pet can play, with a duration for each frame. Key poses are held and
/// in-betweens are quick: anticipation and impact read better than with one even frame rate.
public enum PetState: String, CaseIterable, Codable, Sendable {
    case idle, hop, wake, working, alert, celebrate, sleep, lowLimit, error, peek, dragged, drop, talk
    /// Home (notch or burrow) states: hidden with glowing eyes, peeking out to stay, diving back in.
    case burrowed, peekHold, dive
    case homeWork, homeSleep, homeDone, homeAlert, homeQuestion, homeError, homeMeeting
    case hopDesk, purrDesk
    /// Fidgets and reactions: a yawn and stretch, shy when fussed over, cross when clicked too much,
    /// a somersault for big finished tasks, a roll over its edge.
    case yawn, shy, angry, flip, tumble
    /// LM's own idle fidgets in place of the roll: a drop falls on his diamond and splashes; he melts into
    /// a puddle and gathers back up.
    case drip, melt
    /// Ideas under review: waving for attention, a rocket launch, being petted, a sneeze.
    case wave, questionWave, launch, purr, sneeze
    /// The Mac around it (under review): headphones on and off, music playing, on air (mic or camera in
    /// use), running hot, low power, offline, battery full, a screenshot, dark and light mode.
    case headphonesOn, headphonesOff, music, onAir, overheated, lowPower, offline, batteryFull, screenshot,
         darkMode, lightMode
    /// At the keyboard while agents work. The available pauses follow the stage of the desk.
    case workSip, workReadLine, workStretch, workThink, workRush, workExhale, glanceLeft, glanceRight
    /// A hardware key wants a touch (GPG signing): holds up a little YubiKey with its pad blinking, then
    /// a happy check mark once touched.
    case touchKey, touchDone
    /// The same from home: out of the hole, key held under it.
    case touchKeyHome
    /// An agent waits for an answer rather than a permission: a "?" and a tilted head.
    case question
    /// Presentation loops after the permission hop or question tilt. The original state owns clicks.
    case alertWait, questionWait
    /// Limits: the 5-hour window reset (refills from the bottom); a limit reached (lies spent, a clock above).
    case refill, exhausted
    /// Subagents: little copies pop out of the pet, and come back when they're done.
    case spawn, recall
    /// The same at the keyboard: a harder keystroke sends a copy over to the agent blocks, and it flies back
    /// into the keys, so the typing rhythm goes on.
    case spawnDesk, recallDesk
    /// Claude compacts its context: squeezed like an accordion.
    case compact
    /// Battery: low and not charging (droopy, a red battery), and plugged in (a lightning bolt).
    case tired, plugIn
    /// Thrown hard: tumbles through the air; shaken while dragged: dizzy after.
    case thrown, dizzy
    /// Thrown into the side of the screen: flattened against it, slides down, peels off.
    case splatLeft, splatRight
    /// A break with a hookah when no agents work: a long draw, then smoke rings drifting up, or now and
    /// then one big cloud the pet vanishes into.
    case hookah, hookahCloud
    /// A call coming up: headset on, an alarm clock ticking by its head (5 minutes before), then ringing
    /// with the pet bouncing (the last minute).
    case meetingSoon, meetingNow
    /// The weekly recap is in: takes out a newspaper and opens it, then reads until clicked.
    case newspaperOpen, newspaper
    /// A break reminder keeps the keyboard visible while an agent is working.
    case breakHint, breakDesk
    /// A file dragged over the pet (mouth open, looking up at it), swallowed when dropped, or refused.
    case catchOpen, swallow, shakeHead
    /// Listening to the mic (press and hold, ⌃⌥L): perks up and holds a mic out to the side like an
    /// interviewer; waves travel into it while there's sound, three dots while it's quiet; a nod at the end.
    case listenIn, listening, listenQuiet, listenOut
    /// A new version: a box with the update arrow floats down on a balloon, waits by the pet until clicked,
    /// is unpacked while the update downloads and installs, and after the restart the pet pops out of one.
    case updateArrive, updateWait, updateUnpack, updateDone
    /// What the user does on the Mac while no agent works: typing along, the app in front
    /// (a game, a video, code), an app opening or quitting after long use, a USB stick in and out, a new
    /// display, the keyboard layout switching.
    case typingAlong, gamepad, popcorn, coding, appLaunched, appQuit, usbIn, usbOut, newDisplay,
         layoutSwitch

    /// Seconds per frame. Built once: the frame clock reads it on every tick.
    public var durations: [Double] { Self.table[self]! }
    public var frameCount: Int { durations.count }
    public var totalDuration: Double { durations.reduce(0, +) }

    private static let table: [PetState: [Double]] = Dictionary(
        uniqueKeysWithValues: allCases.map { ($0, $0.millis.map { $0 / 1000 }) })

    private var millis: [Double] {
        switch self {
        case .idle:
            Self.repeating(10, 140) + [70, 55, 70] + Self.repeating(4, 140) + [400] + Self.repeating(4, 170) + [140, 140]
        case .hop, .wake: [110, 150, 110, 50, 40, 50, 120, 120, 50, 40, 110, 90, 80, 160]
        case .working, .breakDesk: TypingScript.beats.map(\.ms)
        case .alert: [80, 80, 70, 60, 60, 70, 80, 120, 90, 90, 90, 90]
        case .celebrate: [140, 90, 60, 50, 50, 60, 90, 90, 60, 50, 50, 110, 90, 80, 160, 200]
        case .sleep: Self.repeating(8, 600) + [120, 400, 300, 300]
        case .lowLimit: Self.repeating(16, 100)
        case .error: Self.repeating(6, 70) + Self.repeating(10, 90)
        case .peek: Self.repeating(12, 83) + Self.repeating(10, 100) + Self.repeating(6, 70)
        case .dragged: Self.repeating(10, 100)
        case .drop: [40, 40, 40, 40, 90, 60, 60, 70, 70, 80, 90, 200]
        case .talk: Self.repeating(8, 100)
        case .burrowed: Self.repeating(16, 250)
        case .homeWork: [480, 480, 960, 960, 480, 440, 120, 480]
        case .homeSleep: [1000]
        case .homeDone: [920]
        case .homeAlert, .homeQuestion, .homeError, .homeMeeting: [60, 120, 60, 1420, 120, 1460]
        case .hopDesk: PetState.hop.millis.map { $0 / 2 }
        case .purrDesk: PetState.purr.millis.map { $0 / 2 }
        case .peekHold: Self.repeating(10, 125)
        case .dive: Self.repeating(6, 70)
        case .yawn: [400, 120, 120, 150, 700, 120, 90, 90, 160, 400]
        case .shy: [200, 150, 150, 150, 200, 250, 250, 300, 300, 400]
        case .angry: [120, 80, 120, 80, 120, 80, 200, 150, 150, 150, 300, 300]
        case .flip: [140, 90, 60, 50, 50, 50, 50, 50, 60, 80, 90, 140, 160, 200, 200, 300]
        case .tumble: [90, 220, 80, 70, 70, 70, 90, 140, 220, 80, 70, 70, 70, 90, 140, 90]
        case .drip: [350, 120, 90, 70, 70, 70, 80, 90, 120, 400, 250, 300]
        case .melt: [300, 120, 100, 100, 100, 500, 120, 300, 80, 90, 90, 90, 100, 300]
        case .wave, .questionWave: [160, 90, 110, 110, 110, 110, 110, 110, 110, 110, 90, 70, 60, 90, 110, 200]
        case .launch: [500, 300, 90, 90, 90, 90, 120, 80, 70, 60, 60, 60, 60, 80, 90, 120, 150, 100, 100, 140, 160, 300]
        case .purr: [140, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 200, 300]
        case .sneeze: [300, 220, 180, 180, 260, 80, 90, 110, 90, 90, 90, 160, 120, 300]
        case .headphonesOn: [250, 120, 90, 80, 70, 60, 90, 110, 140, 160, 160, 300]
        case .headphonesOff: [250, 140, 90, 80, 90, 110, 130, 160, 300]
        case .music: [160, 160, 160, 160, 160, 160, 160, 160]
        case .onAir: [300, 200, 600, 600, 600, 600, 600, 600]
        case .overheated: [180, 180, 180, 180, 180, 180, 180, 180]
        case .lowPower: Self.repeating(8, 420)
        case .offline: Self.repeating(8, 260)
        case .batteryFull: [200, 160, 160, 160, 160, 120, 80, 70, 90, 120, 160, 300]
        case .screenshot: [300, 200, 60, 90, 120, 160, 300, 300, 200, 300]
        case .darkMode: [200, 160, 160, 160, 200, 200, 200, 300, 300, 300]
        case .lightMode: [200, 160, 160, 160, 200, 140, 120, 300, 300, 400]
        case .workSip, .workReadLine: [180, 90, 90, 250, 500, 250, 90, 120, 500, 200]
        case .workStretch: [150, 90, 90, 500, 300, 90, 100, 90, 250, 200]
        case .workThink: [200, 150, 300, 300, 400, 300, 300, 250, 150, 350, 150, 150]
        case .workRush, .workExhale: Self.repeating(16, 50) + [250]
        case .glanceLeft, .glanceRight: [80, 600, 100, 300, 90, 300, 80, 120]
        case .touchKey, .touchKeyHome: Self.repeating(8, 150)
        case .touchDone: [90, 90, 90, 120, 150, 250, 300, 300]
        case .question: Self.repeating(8, 160) + [300, 300]
        case .alertWait, .questionWait: [1880, 120, 1960, 640]
        case .refill: Self.repeating(8, 90) + [150, 200, 250, 300]
        case .exhausted: Self.repeating(8, 400)
        case .spawn: Self.repeating(8, 90) + [200, 250]
        case .recall: Self.repeating(6, 90) + [200, 250]
        case .spawnDesk: [110] + Self.repeating(6, 70) + [130, 160]
        case .recallDesk: [130] + Self.repeating(5, 70) + [110, 160]
        case .compact: [60, 60, 80, 300, 80, 60, 100, 150]
        case .tired: Self.repeating(16, 220)
        case .plugIn: [80, 80, 100, 150, 200, 250, 250, 300]
        case .thrown: [50, 45, 45, 45, 45, 45, 45, 60]
        case .splatLeft, .splatRight: [60, 80, 150, 120, 120, 100, 100, 90, 90, 150]
        case .hookah, .hookahCloud: [300, 250, 250, 300, 500, 250] + Self.repeating(8, 220) + [400, 500]
        case .meetingSoon: [1000, 1000, 1000, 360, 120, 520]
        case .meetingNow: Self.repeating(8, 90)
        case .dizzy: Self.repeating(6, 90) + Self.repeating(8, 120)
        case .newspaperOpen: [300, 200, 200]
        case .breakHint: Self.repeating(16, 280)
        case .catchOpen: [220, 220]
        case .swallow: [100, 100, 100, 150, 150, 150, 150, 400, 500]
        case .shakeHead: [80, 80, 80, 80, 150, 200]
        case .newspaper: Self.repeating(6, 300) + [150, 600, 120, 120, 120, 900]
        case .listenIn: [110, 90, 80, 80, 80]
        case .listening: Self.repeating(10, 110)
        case .listenQuiet: Self.repeating(8, 220)
        case .listenOut: [110, 110, 110, 160, 80, 80, 300]
        case .updateArrive: Self.repeating(11, 130) + [400, 160, 160, 160, 160, 160, 400]
        case .updateWait: Self.repeating(16, 250)
        case .updateUnpack: Self.repeating(12, 120)
        case .updateDone: [220, 220, 220, 300, 110, 110, 110, 110, 110, 110, 160, 150, 150, 120, 120, 200, 400, 900]
        case .typingAlong: Self.repeating(12, 140)
        case .gamepad: [160, 160, 160, 160, 160, 450, 160, 200]
        case .popcorn: [400, 400, 250, 150, 150, 250, 200, 400]
        case .coding: [400, 400, 400, 400, 120, 400]
        case .appLaunched: Self.repeating(10, 70) + [120, 150, 200, 300]
        case .appQuit: [250, 200, 150, 150, 120, 120, 150, 150, 150, 300]
        case .usbIn: [60, 60, 90, 120, 150, 150, 150, 150, 200, 300]
        case .usbOut: [200, 250, 250, 90, 70, 70, 150, 150, 150, 300]
        case .newDisplay: [70, 70, 90, 200, 150, 250, 250, 150, 150, 150, 150, 300]
        case .layoutSwitch: [250, 200, 200, 60, 60, 60, 200, 200, 200, 300]
        }
    }

    private static func repeating(_ count: Int, _ ms: Double) -> [Double] { Array(repeating: ms, count: count) }

    /// Where a loop starts again after its first pass: the frames before it are an intro played once on
    /// entering the state (the red flash and shake of an error), not every couple of seconds for as long as
    /// it lasts.
    public var loopStart: Int {
        switch self {
        case .error, .lowLimit: 6
        case .homeAlert, .homeQuestion, .homeError, .homeMeeting: 3
        default: 0
        }
    }

    /// The gesture carries the same mark and click target as the underlying wait.
    public var waitWave: PetState? {
        switch self {
        case .alert: .wave
        case .question: .questionWave
        default: nil
        }
    }

    /// Spontaneous gestures can yield to the desk. A click, a stroke and a finish keep their feedback.
    var isIdleGesture: Bool {
        switch self {
        case .yawn, .tumble, .drip, .melt, .sneeze, .hookah, .hookahCloud: true
        default: false
        }
    }

    /// Signals that need attention, including their at-home poses.
    public var needsAttention: Bool {
        waitWave != nil || self == .error || self == .touchKey || self == .touchKeyHome
            || self == .peekHold || self == .meetingNow
            || self == .homeAlert || self == .homeQuestion || self == .homeError || self == .homeMeeting
    }

    /// Keep a call as the current base during the update welcome. Only a still-active call
    /// will ring when the box finishes, without a second timer or a pending reminder.
    public func takesPriority(over reaction: PetState?) -> Bool {
        needsAttention && !(self == .meetingNow && reaction == .updateDone)
    }

    /// One-shots play once and hand control back to the base state.
    public var loops: Bool {
        switch self {
        case .hopDesk, .purrDesk, .homeDone, .hop, .wake, .celebrate, .peek, .drop, .dive, .yawn, .shy, .angry, .flip, .tumble, .drip, .melt,
             .wave, .questionWave, .launch, .purr, .sneeze, .headphonesOn, .headphonesOff, .batteryFull, .screenshot,
             .darkMode, .lightMode,
             .workSip, .workReadLine, .workStretch, .workThink, .workRush, .workExhale, .glanceLeft, .glanceRight, .touchDone,
             .refill, .spawn, .recall, .spawnDesk, .recallDesk, .compact, .plugIn, .thrown, .dizzy, .splatLeft, .splatRight, .hookah, .hookahCloud, .newspaperOpen,
             .swallow, .shakeHead, .listenIn, .listenOut, .updateArrive, .updateDone,
             .appLaunched, .appQuit, .usbIn, .usbOut, .newDisplay, .layoutSwitch: false
        default: true
        }
    }
}
