import AppKit
import PetCore
import PetSprites

/// Owns the pet window: frame clock, rendering, click/drag behavior and persisted placement.
@MainActor
final class PetController {
    static let spriteSize = 32.0

    private let store: ConfigStore
    private let sprites: SpriteLibrary
    private(set) var config: PetConfig
    private var player = PetPlayer(base: .idle)
    /// What agent activity (or the debug menu) asks for, before home and do-not-disturb are applied.
    private var mood = PetState.idle
    /// The state the pet returns to after dragging: `mood` on the desk, its home version at home.
    private(set) var restingState = PetState.idle
    private var hoverDelay: DispatchWorkItem?
    private var homeGaze: Gaze?
    private var dragGaze: Gaze?
    /// The home a drag in progress started from (nil when it started on the desk).
    private var dragHome: HomeSpot?
    /// A status, translation or ask card is open (the pet stays calm under it).
    var isCardOpen: () -> Bool = { false }
    /// Desk-side reactions to the user: recent clicks (too many → cross), lingering cursor (→ shy).
    private var recentClicks: [Date] = []
    private var shyTimer: DispatchWorkItem?
    private var lastShy = Date.distantPast
    /// Rubbing the cursor over the pet pets it.
    private var petting = PettingDetector()
    /// What the agent is doing (the bubble over the keyboard), and the oldest wait for the user (waving).
    private var toolKind: ToolKind?
    private var waitingSince: Date?
    private var lastWave: Date?
    private var waveTimer: DispatchWorkItem?
    /// Rare idle fidgets (yawn, a roll) at random intervals, so the idle loop doesn't feel canned.
    private var nextFidget = Date().addingTimeInterval(PetController.fidgetDelay())
    /// The first pause arrives earlier than subsequent pauses in a stretch of typing.
    private var nextWorkMoment = Date().addingTimeInterval(WorkMoments.delay(first: true))
    private var lastWorkMoment: PetState?
    private var lastAgentGlance = Date.distantPast
    /// What piles up on the desk as work goes on.
    private var workStage = WorkStage.fresh
    /// A call coming up (from the calendar, when that's on).
    private var meetingPhase = MeetingPlan.Phase.none
    /// The Mac's power (nil until read, or without a battery reading).
    private var power: PowerReading?
    private var mac = MacState()
    /// Mac states the user clicked away, until they end.
    private var macDismissed = MacDismissals()
    /// What the user is up to (`ActivitySensor`), and the activity rests clicked away.
    private var activity = ActivityState()
    private var activityDismissed = ActivityDismissals()
    /// The codes the layout badge flips between, carried to its frames in the props.
    private var layoutProps: WorkProps = []
    private var fullCelebrated = false
    /// Redraws the desk when the night light goes on, off, or burns down.
    private var nightCheck: DispatchWorkItem?
    /// A hardware key waiting for a touch: shown above everything else.
    private var touchWait = TouchWait()
    private var touching = false {
        didSet { if touching != oldValue { onTouching?(touching) } }
    }
    /// A hardware key started or stopped waiting for a touch.
    var onTouching: ((Bool) -> Void)?
    /// Work without a break, from the system idle time: the mug comes out after `breakMinutes`.
    private var breakClock: BreakClock
    private var breakCheck: Timer?
    /// A new version: the box waits by the pet while calm until clicked, and is unpacked while it downloads.
    enum Parcel { case waiting, unpacking }
    private(set) var parcel: Parcel?
    /// A click on the box: open the update card.
    var onOpenUpdate: (() -> Void)?
    /// Set before start only when this launch follows an upgrade.
    var onUpdateWelcome: (() -> Void)?
    private var updateWelcome: UpdateWelcome?
    /// The weekly recap is in: reads the newspaper while calm, until clicked.
    private(set) var hasNews = false
    /// A click on the newspaper: open the recap.
    var onOpenNews: (() -> Void)?
    /// Files dragged over the pet: mouth open, looking up at them.
    private var catching = false
    /// Files dropped on the pet.
    var onDropFiles: (([URL]) -> Void)?
    private var touchEnd: DispatchWorkItem?
    /// The pet "talks" while the translation card is open.
    private var talking = false
    /// Listening to the mic: waves while there's sound, dots while it's quiet.
    enum Listening { case sound, quiet }
    private var listening: Listening?
    /// Press and hold: start listening; let go: stop.
    var onHoldBegan: (() -> Bool)?
    var onHoldEnded: (() -> Void)?
    /// When to doze off, and a live reading of how long the user has been away (sampled each time the
    /// rest state is decided, so a keyboard-only return is never judged from an old reading).
    private var sleepAfter: TimeInterval { Double(config.sleepAfterMinutes) * 60 }
    var userIdleProvider: () -> TimeInterval = {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }
    private var cursorGaze: Gaze?
    private var glance: Gaze?
    private var glanceGeneration = 0
    private var dimmed = false
    private var screensAsleep = false
    /// The pet moved, changed screens, went home or out, or was hidden: desktop reactions re-check.
    var onPlacementChange: (() -> Void)?
    /// System Settings → Accessibility → Display → Reduce motion.
    private(set) var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    private var pendingBreak: DispatchWorkItem?
    private var heldGeneration = 0
    private var agents: [AgentCube] = []
    /// Codex agents, drawn in the left column.
    private var codexAgents: [AgentCube] = []
    private var drain = 0
    /// A tap on an alert should reveal the waiting session even when the status card is already open.
    var onTap: ((_ waiting: Bool) -> Void)?
    /// A click while the pet gets ready for a call: dismiss that reminder (the card doesn't open).
    var onDismissMeeting: (() -> Void)?
    var onDragStart: (() -> Void)?
    var anchorView: NSView { view }

    private let panel: PetPanel
    private let view: PetView
    private var timer: Timer?
    private var clockState: PetState?
    private var lastTick = CACurrentMediaTime()
    /// Bumped whenever a flick animation starts or is cancelled, so stale completions don't persist.
    private var moveGeneration = 0
    private var isMoving = false
    private var placementRetry: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []
    var contextMenu: NSMenu?

    init(store: ConfigStore, sprites: SpriteLibrary) {
        self.store = store
        self.sprites = sprites
        config = store.load()
        player.repeatAlerts = config.repeatAlerts
        breakClock = BreakClock(minutes: config.breakMinutes)
        let side = Self.spriteSize * Double(config.scale)
        panel = PetPanel(size: NSSize(width: side, height: side))
        view = PetView(frame: NSRect(x: 0, y: 0, width: side, height: side))
        view.scale = CGFloat(config.scale)
        panel.contentView = view
        sprites.setLook(currentLook())
        wireInput()
    }

    func start() {
        let breakCheck = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkBreak() }
        }
        breakCheck.tolerance = 5
        RunLoop.main.add(breakCheck, forMode: .common)
        self.breakCheck = breakCheck
        scheduleNightCheck()
        scheduleDayChange()
        if config.isHome { panel.level = .statusBar }
        restingState = resolvedRest()
        player.play(restingState)
        placeOnScreen()
        render()
        if !config.isHidden { panel.orderFrontRegardless() }
        updateClock()
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.restorePlacement()
                }
            },
            // Covered, hidden or on a sleeping display: stop waking up for frames nobody sees.
            center.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.visibilityChanged()
                    if self.config.isHome, self.panel.occlusionState.contains(.visible) { self.settlePlacement() }
                }
            },
        ]
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                self.sprites.setLook(self.currentLook())
                self.scheduleWave()
                if self.reduceMotion, let shot = self.player.oneShot, !MotionPolicy.allowsOneShot(shot) {
                    self.player.play(self.restingState)
                }
                self.render()
                self.renderAgents()
                self.updateClock()
            }
        })
        // Screen parameters can change silently while the Mac is locked or asleep.
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.scheduleNightCheck()
                self?.scheduleDayChange()
                self?.restorePlacement()
                // Woke up on another day: today's look.
                if let self { self.sprites.setLook(self.currentLook()) }
                self?.render()
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleNightCheck() }
        })
        // A sleeping display can leave the window marked visible.
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let asleep = note.name == NSWorkspace.screensDidSleepNotification
                MainActor.assumeIsolated {
                    self?.screensAsleep = asleep
                    self?.visibilityChanged()
                    if asleep { self?.placementRetry?.cancel() } else { self?.restorePlacement() }
                }
            })
        }
        for name in [NSWorkspace.sessionDidBecomeActiveNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restorePlacement() }
            })
        }
        observers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.restorePlacement() }
        })
        if onUpdateWelcome != nil { celebrateUpdate() }
    }

    // MARK: Commands (menu)

    var isHidden: Bool { config.isHidden }
    /// How the pet looks right now, for pictures of it elsewhere (the update card).
    var look: Look { currentLook() }

    func setHidden(_ hidden: Bool) {
        config.isHidden = hidden
        hidden ? panel.orderOut(nil) : panel.orderFrontRegardless()
        visibilityChanged()
        persist()
        onPlacementChange?()
    }

    /// Saved only when the numbers change; statusline snapshots arrive several times a second.
    func rememberLimits(_ limits: UsageLimits?) {
        if let limits, let saved = config.lastLimits, limits.sameWindows(as: saved) { return }
        config.lastLimits = limits
        persist()
    }

    func rememberCodexLimits(_ limits: UsageLimits?) {
        if let limits, let saved = config.lastCodexLimits, limits.sameWindows(as: saved) { return }
        config.lastCodexLimits = limits
        persist()
    }

    /// Settings changes: save, re-decide the resting state, let desktop reactions re-check.
    func updateConfig(_ change: (inout PetConfig) -> Void) {
        let previousPace = config.animationPace
        let previousDetails = config.simplifySmall
        change(&config)
        persist()
        applyRest()
        if player.repeatAlerts != config.repeatAlerts {
            player.repeatAlerts = config.repeatAlerts
            player.discardIfNeeded(in: reactionVisibility)
            scheduleWave()
            renderAgents()
            render()
            updateClock()
        } else if previousPace != config.animationPace {
            updateClock()
        }
        if previousDetails != config.simplifySmall { render() }
        onPlacementChange?()
    }

    func setLogEvents(_ enabled: Bool) {
        config.logEvents = enabled
        persist()
    }

    func setScale(_ scale: Int) {
        guard PetConfig.scaleRange.contains(scale), scale != config.scale else { return }
        if isMoving { cancelFlick() }
        let anchor = NSPoint(x: panel.frame.midX, y: panel.frame.minY)
        config.scale = scale
        let side = Self.spriteSize * Double(scale)
        view.scale = CGFloat(scale)
        panel.setFrame(NSRect(x: anchor.x - side / 2, y: anchor.y, width: side, height: side), display: true)
        // Resizing at home or on a temporary display must not replace the preferred desk.
        let displays = screens()
        let size = PetSize(panel.frame.size)
        let current: PetScreen?
        if let desk = config.deskPosition {
            current = desk.screen(in: displays)
        } else {
            current = Placement.bestScreen(for: config.origin ?? PetPoint(panel.frame.origin), size: size, screens: displays)
        }
        if !config.isHome, let current {
            let origin = Placement.clamp(PetPoint(panel.frame.origin), size: size, in: current.visible)
            config.origin = origin
            config.deskPosition = DeskPosition(origin: origin, size: size, screens: displays)
        }
        placeOnScreen()
        persist()
        onPlacementChange?()
        render()
    }

    // MARK: Agents

    /// Agent activity decides the resting state; while dragged the pet keeps dangling and picks it up on drop.
    func setMood(_ state: PetState) {
        mood = state
        applyRest()
    }

    /// Map the reaction to its surroundings before handing it to the player.
    /// Returns whether something was shown.
    @discardableResult
    func react(_ oneShot: PetState) -> Bool {
        guard player.state != .dragged, reactionVisibility.allows(oneShot, repeatAlerts: config.repeatAlerts) else {
            return false
        }
        if oneShot == .celebrate || oneShot == .flip {
            guard !mood.needsAttention, meetingPhase != .now, listening == nil, !catching else { return false }
        }
        let shown = config.isHome ? PetBrain.homeReaction(to: oneShot, doNotDisturb: config.doNotDisturb)
            : oneShot.atDesk(over: restingState)
        guard let shown, !(config.isHome && player.state == .dive) else { return false }
        guard player.react(shown, reduceMotion: reduceMotion) else { return false }
        if player.heldCue != nil { releaseHoldLater() }
        render()
        updateClock()
        return true
    }

    private func releaseHoldLater() {
        heldGeneration += 1
        let generation = heldGeneration
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard let self, generation == heldGeneration, player.heldCue != nil else { return }
            player.clearHold()
            render()
        }
    }

    private var idleAdjustedMood: PetState {
        let idle = mood == .idle && sleepAfter > 0 ? userIdleProvider() : 0
        return PetBrain.restState(mood: mood, userIdle: idle, sleepAfter: sleepAfter)
    }

    private func resolvedRest() -> PetState {
        // The key waiting for a touch is what the user is waiting on right now, even under do-not-disturb.
        if touching { return config.isHome ? .touchKeyHome : .touchKey }
        // A file held over it: ready to catch, whatever else is going on.
        if catching, !config.isHome { return .catchOpen }
        // Listening is what the user is doing right now.
        if let listening, !config.isHome { return listening == .quiet ? .listenQuiet : .listening }
        if config.isHome {
            let busy = mood == .lowLimit && (agents + codexAgents).contains { $0.status == .working }
            return PetBrain.homeState(for: busy ? .working : idleAdjustedMood, doNotDisturb: config.doNotDisturb,
                                      meetingNow: meetingPhase == .now)
        }
        // Talking (translation card open) yields to errors and waiting agents.
        if talking && mood != .error && mood != .alert && mood != .question { return .talk }
        // A call coming up beats working and resting, but not an agent that needs you or an error.
        if meetingPhase != .none, mood != .error, mood != .alert, mood != .question {
            return meetingPhase == .now ? .meetingNow : .meetingSoon
        }
        // Time for a break: over work and rest, never over an agent that needs you, an error, a fullscreen
        // app or do-not-disturb.
        if breakClock.showing, !dimmed, !config.doNotDisturb, mood != .error, mood != .alert, mood != .question {
            // A low limit may also be shown while an agent is still working.
            let busy = mood == .working || (mood == .lowLimit && (agents + codexAgents).contains { $0.status == .working })
            return busy ? .breakDesk : .breakHint
        }
        // Unpacking an update the user asked for: over work and rest, not over an agent that needs them.
        if parcel == .unpacking, mood != .error, mood != .alert, mood != .question { return .updateUnpack }
        let rest = idleAdjustedMood
        // The recap waits behind anything going on: only while idle and awake.
        if hasNews, rest == .idle, !config.doNotDisturb { return .newspaper }
        // So does a new version.
        if parcel == .waiting, rest == .idle, !config.doNotDisturb { return .updateWait }
        // Idle on a nearly flat battery: droopy instead. Otherwise the Mac may give it something to do.
        if rest == .idle && power?.isLow == true { return .tired }
        // Then what the user is doing (a game, typing, code): only over plain idling.
        let macRest = mac.rest(insteadOf: rest, skipping: macDismissed.states)
        guard config.activityReactions else { return macRest }
        return activity.rest(insteadOf: macRest, skipping: activityDismissed.states)
    }

    // MARK: Desktop reactions

    /// Input, system wake and the break timer can all notice the same return.
    func checkUserIdle(systemWake: Bool = false) {
        let wasAsleep = restingState == .sleep
        applyRest()
        guard (wasAsleep && restingState != .sleep) || (systemWake && config.desktopReactions) else { return }
        breakClock.noteWake()
        if config.isHome && !dimmed {
            react(.hop) // The usual peek on system wake.
        } else {
            greet(wasAsleep: wasAsleep)
        }
    }

    /// Eyes follow the cursor when it's near (nil: far away, the pet keeps its own glances).
    func setCursorGaze(_ gaze: Gaze?) {
        guard gaze != cursorGaze else { return }
        let before = currentGaze
        cursorGaze = gaze
        if currentGaze != before, isOnScreen, !config.isHome, player.state == .idle { render() }
    }

    /// A short look toward a point on screen, e.g. the window the user just switched to.
    /// Returns false when there's nothing to look at (straight ahead or at home).
    @discardableResult
    func glance(at point: PetPoint, for duration: TimeInterval = 1.5) -> Bool {
        guard !config.isHome, reactionVisibility == .visible,
              let gaze = Gaze.toward(point, from: center, radius: .infinity),
              gaze != Gaze(x: 0, y: 0) else { return false }
        glanceGeneration += 1
        let generation = glanceGeneration
        glance = gaze
        if isOnScreen, player.state == .idle { render() }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard let self, generation == glanceGeneration else { return }
            glance = nil
            if isOnScreen, player.state == .idle { render() }
        }
        return true
    }

    /// Fades out of the way over fullscreen apps (video, presentations) instead of hiding.
    func setDimmed(_ on: Bool) {
        guard on != dimmed else { return }
        dimmed = on
        applyRest()
        visibilityChanged()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = on ? 0.3 : 1
        }
    }

    var center: PetPoint { PetPoint(x: panel.frame.midX, y: panel.frame.midY) }
    var screenFrame: NSRect? { panel.screen?.frame }

    private func greet(wasAsleep: Bool) {
        guard !dimmed, let shot = player.greeting(wasAsleep: wasAsleep) else { return }
        react(shot)
    }

    /// Reactions off (or pet hidden/home): forget where the cursor was and undo dimming.
    func resetDesktopReactions() {
        cursorGaze = nil
        homeGaze = nil
        glance = nil
        setDimmed(false)
        if isOnScreen { render() }
    }

    private var currentGaze: Gaze? {
        glance ?? cursorGaze
    }

    func setTalking(_ on: Bool) {
        talking = on
        applyRest()
    }

    /// Starts with a perk-up and ends with a nod (`nod: false` when nothing came of it); in between, sound
    /// and quiet only swap the loop.
    func setListening(_ phase: Listening?, nod: Bool = true) {
        let was = listening
        listening = phase
        applyRest()
        guard !config.isHome, (was == nil) != (phase == nil) else { return }
        if phase != nil {
            react(.listenIn)
        } else if nod {
            react(.listenOut)
        }
    }

    private func applyRest() {
        let rest = resolvedRest()
        guard rest != restingState else { return }
        restingState = rest
        if rest != .burrowed { homeGaze = nil }
        if rest.needsAttention {
            pendingBreak?.cancel()
            pendingBreak = nil
        }
        guard player.state != .dragged else { return }
        // Typing starts: the first moment comes a while later, not right away.
        if rest == .working { nextWorkMoment = Date().addingTimeInterval(WorkMoments.delay(first: true)) }
        // A keyboard moment belongs to the typing; when that stops (talking, an alert, done) it stops too.
        if player.state.isAtDesk && player.state != .working {
            player.play(rest)
        } else {
            player.setBase(rest)
        }
        render()
        updateClock()
    }

    // MARK: Hardware key

    /// One "waiting for a touch" line from the system log.
    func keySignal(at now: Date = Date()) {
        // A signal queued just before the setting was switched off.
        guard config.touchHint else { return }
        touchWait.signal(at: now)
        let waiting = touchWait.isWaiting(now: now)
        if waiting != touching {
            touching = waiting
            applyRest()
        }
        // Check again once the signals would have stopped.
        touchEnd?.cancel()
        guard touching, let end = touchWait.endsAt else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.checkTouchEnded() }
        }
        touchEnd = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.05, end.timeIntervalSinceNow + 0.05), execute: work)
    }

    private func checkTouchEnded() {
        guard touching else { return }
        if touchWait.isWaiting(now: Date()) {
            // Not over yet after all (timers and the wall clock can disagree): look again a bit later.
            let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.checkTouchEnded() } }
            touchEnd = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
            return
        }
        touching = false
        applyRest()
        // Touched: a happy check mark (from home just a quick peek). A wait that ran into gpg's timeout
        // most likely wasn't touched, so nothing to celebrate.
        if touchWait.duration < TouchWait.likelyTimeout { react(.touchDone) }
    }

    /// Whether a system notification may go out now: the mode allows it with the pet as it is, and it isn't
    /// told to keep quiet.
    var mayNotify: Bool {
        NoticePlan.posts(mode: config.notifications, petVisible: isOnScreen, doNotDisturb: doNotDisturb)
    }

    /// The dropped files were taken (swallowed) or none could be (a shake of the head).
    func caughtFiles(_ taken: Bool) {
        react(taken ? .swallow : .shakeHead)
    }

    // MARK: Breaks

    private func checkBreak() {
        switch breakClock.update(now: Date(), userIdle: userIdleProvider()) {
        case .show:
            applyRest()
            // A yawn and a stretch first, when the mug actually shows.
            if restingState == .breakHint || restingState == .breakDesk { react(.yawn) }
        case .hide: applyRest()
        case .welcomeBack:
            // The clock noticed the return before the mouse or the idle timer.
            let wasAsleep = restingState == .sleep
            applyRest()
            greet(wasAsleep: wasAsleep)
        case nil: break
        }
    }

    /// Settings changed the interval (0 turns it off; a showing mug goes on the next look).
    func setBreakMinutes(_ minutes: Int) {
        breakClock.minutes = minutes
        checkBreak()
    }

    /// How long this stretch of work has gone, once the reminder is near (for the status card).
    func breakWorked(now: Date) -> TimeInterval? { breakClock.workedNearReminder(now: now) }

    /// A new version arrived (the box floats down when it can be seen), is being unpacked, or is gone.
    func setParcel(_ next: Parcel?) {
        guard next != parcel else { return }
        let arriving = parcel == nil && next == .waiting
        parcel = next
        applyRest()
        if arriving, restingState == .updateWait { react(.updateArrive) }
    }

    /// orderFrontRegardless() can return before AppKit reports the panel as visible.
    private func celebrateUpdate() {
        updateWelcome = UpdateWelcome(now: CACurrentMediaTime())
        resolveUpdateWelcome()
        guard updateWelcome != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + UpdateWelcome.timeout) { [weak self] in
            self?.resolveUpdateWelcome()
        }
    }

    private func resolveUpdateWelcome() {
        guard updateWelcome != nil else { return }
        let eligible = !config.isHome && !config.isHidden && !screensAsleep && !dimmed
            && !restingState.takesPriority(over: .updateDone) && player.state != .dragged
        let decision = updateWelcome?.resolve(reactionVisibility, eligible: eligible, now: CACurrentMediaTime())
        guard let decision else { return }
        updateWelcome = nil
        if decision == .play { react(.updateDone) }
        // Count from the actual start of the animation. Keep the card even when motion was skipped.
        let showCard = onUpdateWelcome
        onUpdateWelcome = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + PetState.updateDone.totalDuration + 0.3) { showCard?() }
    }

    /// The recap came in (unfolds the paper when it can be seen), or was read elsewhere (menu, setting off).
    func setNews(_ on: Bool) {
        guard on != hasNews else { return }
        hasNews = on
        applyRest()
        if on, restingState == .newspaper { react(.newspaperOpen) }
    }

    /// The setting was switched off mid-wait.
    func clearTouch() {
        touchEnd?.cancel()
        touchWait = TouchWait()
        guard touching else { return }
        touching = false
        applyRest()
    }

    // MARK: Personality

    static let clickWindow: TimeInterval = 3
    static let clicksToAnnoy = 5
    static let shyAfter: TimeInterval = 2
    static let shyCooldown: TimeInterval = 60

    /// Only while typing on the desk, never over another moment, and not too often.
    private var canHaveWorkMoment: Bool {
        !config.isHome && config.desktopReactions && reactionVisibility == .visible
            && player.state == .working && restingState == .working
            && !reduceMotion && player.heldCue == nil && !isCardOpen()
    }

    private func glanceAtAgents(_ side: PetState) {
        let now = Date()
        guard canHaveWorkMoment, now.timeIntervalSince(lastAgentGlance) >= WorkMoments.glanceCooldown else { return }
        lastAgentGlance = now
        // Keep a moment from following right on the heels of the look.
        nextWorkMoment = max(nextWorkMoment, now.addingTimeInterval(WorkMoments.glanceCooldown))
        player.play(side)
        render()
        updateClock()
    }

    private func maybeWorkMoment() {
        guard Date() >= nextWorkMoment else { return }
        nextWorkMoment = Date().addingTimeInterval(WorkMoments.delay())
        guard canHaveWorkMoment else { return }
        let moment = WorkMoments.pick(after: lastWorkMoment, roll: Int.random(in: 0..<1000),
                                      stage: workStage, mugVisible: workProps.contains(.mug))
        lastWorkMoment = moment
        player.play(moment)
        render()
    }

    /// The agent monitor accumulates work across turns and short pauses.
    func setWorkStage(_ stage: WorkStage) {
        guard stage != workStage else { return }
        workStage = stage
        if player.state.isAtDesk { render() }
    }

    private var workProps: WorkProps {
        var props: WorkProps
        switch workStage {
        case .fresh: props = []
        case .mug: props = [.mug]
        case .headband: props = [.mug, .headband]
        }
        props.formUnion(.strain(PetBrain.strain(agents + codexAgents), reduceMotion: reduceMotion))
        props.formUnion(layoutProps)
        let now = Date()
        if NightDesk.isLate(at: now) {
            props.insert(.tea)
            // The pumpkin and the fir stand where the candle would.
            let candle = NightDesk.light(at: now) == .candle && Holiday.on(now) == nil
            props.formUnion(candle ? .candle(melted: NightDesk.candleMelt(at: now)) : .lamp)
        }
        switch toolKind {
        case .run: props.insert(.toolRun)
        case .search: props.insert(.toolSearch)
        case .read: props.insert(.toolRead)
        case .edit: props.insert(.toolEdit)
        case nil: break
        }
        switch Holiday.on(Date()) {
        case .halloween: props.insert(.pumpkin)
        case .newYear: props.insert(.fir)
        case nil: break
        }
        return props.forDisplay(scale: config.scale, simplifySmall: config.simplifySmall)
    }

    /// The tool the latest working Claude session runs, shown in a bubble while typing. It lingers 2.5 s
    /// after the tool ends, so the bubble doesn't blink between back-to-back tools.
    func setTool(_ kind: ToolKind?) {
        toolClear?.cancel()
        toolClear = nil
        guard kind != toolKind else { return }
        if kind == nil {
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.toolKind = nil
                    if self.player.state.isAtDesk { self.render() }
                }
            }
            toolClear = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.toolLinger, execute: work)
            return
        }
        toolKind = kind
        if player.state.isAtDesk { render() }
    }

    static let toolLinger: TimeInterval = 2.5
    private var toolClear: DispatchWorkItem?

    /// One reminder per uninterrupted wait, even if the oldest pending request changes.
    func setWaitingSince(_ since: Date?) {
        guard since != waitingSince else { return }
        waitingSince = since
        if since == nil { lastWave = nil }
        scheduleWave()
    }

    private var canWave: Bool {
        !config.isHome && !reduceMotion && reactionVisibility.allows(.wave, repeatAlerts: config.repeatAlerts)
    }

    private func scheduleWave(retry: Bool = false) {
        waveTimer?.cancel()
        waveTimer = nil
        guard let since = waitingSince, canWave,
              let next = WaitNudge.next(since: since, lastWave: lastWave, repeating: config.repeatAlerts) else { return }
        let due = retry ? Date().addingTimeInterval(5) : next
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.waitingSince == since, self.canWave else { return }
                guard let wave = self.restingState.waitWave, self.player.state == self.restingState,
                      self.player.heldCue == nil, !self.isCardOpen() else {
                    self.scheduleWave(retry: true)
                    return
                }
                self.player.play(wave)
                self.render()
                self.updateClock()
                self.lastWave = Date()
                self.scheduleWave()
            }
        }
        waveTimer = work
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + max(1, due.timeIntervalSinceNow), execute: work)
    }

    /// Rubbing the cursor back and forth over the pet on the desk: eyes shut, hearts.
    private func mouseMoved(x: Double) {
        if config.isHome {
            if restingState == .homeSleep { checkUserIdle() }
            if homeGaze != nil { followAtHome(x: x) }
            return
        }
        // Only a pet free to react counts strokes, so a rub it couldn't answer doesn't use up the cooldown.
        guard config.desktopReactions,
              [.idle, .working, .tired].contains(restingState) || Self.macRests.contains(restingState),
              player.state == restingState, !isCardOpen() else { return petting.reset() }
        guard petting.move(x: x, at: ProcessInfo.processInfo.systemUptime) else { return }
        shyTimer?.cancel()
        shyTimer = nil
        react(.purr)
    }

    /// Redraws when the desk light changes: the lamp or candle at 22:00 and 05:00, and every hour between
    /// as the candle burns down.
    private func scheduleNightCheck() {
        nightCheck?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.player.state.isAtDesk { self.render() }
                self.scheduleNightCheck()
            }
        }
        nightCheck = work
        // Wall-clock deadline: it keeps counting while the Mac sleeps (wake and time zone changes also
        // reschedule, see `start`).
        let wait = NightDesk.nextRedraw(after: Date()).timeIntervalSinceNow + 1
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + max(1, wait), execute: work)
    }

    // MARK: Power and events

    func setMeetingPhase(_ phase: MeetingPlan.Phase) {
        guard phase != meetingPhase else { return }
        meetingPhase = phase
        applyRest()
    }

    /// Battery level or power source changed.
    func setPower(_ reading: PowerReading) {
        let before = power
        power = reading
        applyRest()
        if PowerReading.pluggedIn(from: before, to: reading) { moment(.plugIn) }
        // Once per plug-in: a battery held near full can flicker between 99 and 100.
        if !reading.onAC { fullCelebrated = false }
        if config.macReactions, !fullCelebrated, PowerReading.becameFull(from: before, to: reading) {
            fullCelebrated = true
            moment(.batteryFull)
        }
    }

    // MARK: The Mac

    /// Headphones, music, the mic or camera, heat, power and the network, from `MacMonitor`.
    /// `animate` is false for the first reading and the reset when the setting goes off: no put-on then.
    func setMac(_ state: MacState, animate: Bool) {
        let before = mac
        mac = state
        macDismissed.update(with: state)
        applyRest()
        if before.headphones != state.headphones { followHeadphones(animate: animate) }
    }

    /// What the look shows: headphones settle for 1.5 s first, so a Bluetooth reconnect flapping on and off
    /// doesn't rebuild every sprite each time.
    private var headphonesWorn = false
    private var headphonesChange: DispatchWorkItem?

    private func followHeadphones(animate: Bool) {
        headphonesChange?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.mac.headphones != self.headphonesWorn else { return }
                let before = MacState(headphones: self.headphonesWorn)
                self.headphonesWorn = self.mac.headphones
                self.sprites.setLook(self.currentLook())
                self.render()
                if animate, let moment = MacState.headphonesMoment(from: before, to: self.mac) { self.moment(moment) }
            }
        }
        headphonesChange = work
        if animate {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
        } else {
            work.perform()
        }
    }

    func screenshotTaken() { moment(.screenshot) }

    /// What the user does changed (`ActivitySensor`).
    func setActivity(_ next: ActivityState) {
        guard next != activity else { return }
        activity = next
        activityDismissed.update(with: next, at: Date())
        applyRest()
    }

    /// A one-off about what the user does: only while no agent works (and the setting is on), like other
    /// moments otherwise.
    @discardableResult
    func activityMoment(_ state: PetState) -> Bool {
        guard config.activityReactions, mood == .idle, !config.doNotDisturb else { return false }
        return moment(state)
    }

    /// The keyboard layout switched: the badge flips from one code to the other. Returns whether it played.
    @discardableResult
    func layoutChanged(from old: String, to new: String) -> Bool {
        layoutProps = .layout(from: old, to: new)
        let shown = activityMoment(.layoutSwitch)
        if !shown { layoutProps = [] }
        return shown
    }

    func themeChanged(dark: Bool) { moment(dark ? .darkMode : .lightMode) }

    /// The "React to the Mac" setting changed: the party hat may come or go.
    func macReactionsChanged() {
        sprites.setLook(currentLook())
        render()
    }

    /// After the somersault for a big task, sometimes a hookah break: once the flip has played, if the pet
    /// is idling on the desk by then and the setting allows it.
    func maybeHookahBreak() {
        pendingBreak?.cancel()
        guard player.state == .flip, config.hookah, Int.random(in: 0..<Breaks.afterBigTaskShare) == 0 else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.reactionVisibility == .visible, self.config.hookah, !self.config.isHome,
                      self.config.desktopReactions, !self.reduceMotion,
                      self.player.state == .idle, self.restingState == .idle, !self.isCardOpen(),
                      self.userIdleProvider() < BreakClock.breakAfter else { return }
                self.player.play(Breaks.hookah(cloudRoll: Int.random(in: 0..<1000)))
                self.render()
                self.updateClock()
            }
        }
        pendingBreak = work
        DispatchQueue.main.asyncAfter(deadline: .now() + PetState.flip.totalDuration + 0.8, execute: work)
    }

    /// A one-off about agents, limits or power: only on the desk, over a calm or working pet, not on top of
    /// another moment. At home these pass quietly.
    @discardableResult
    func moment(_ state: PetState) -> Bool {
        guard !config.isHome, player.state != .dragged,
              [.idle, .working, .tired].contains(restingState)
                || Self.macRests.subtracting([.onAir]).contains(restingState)
                || ActivityState.rests.contains(restingState),
              player.state == restingState else { return false }
        return react(state)
    }

    /// Resting states the Mac gives an idle pet; one-offs and petting play over them like over idle, except
    /// one-offs during a call (on air), when it keeps quiet.
    static let macRests: Set<PetState> = [.music, .onAir, .overheated, .lowPower, .offline]

    /// 1.5–4 minutes between fidgets: rare enough to stay a surprise.
    static func fidgetDelay() -> TimeInterval { Double.random(in: 90...240) }

    private func maybeFidget() {
        guard Date() >= nextFidget else { return }
        nextFidget = Date().addingTimeInterval(Self.fidgetDelay())
        // Only a pet idling on the desk fidgets; never over another animation, at home or with Reduce Motion.
        guard reactionVisibility == .visible, !config.isHome, config.desktopReactions,
              player.state == .idle, restingState == .idle, !reduceMotion,
              player.heldCue == nil, glance == nil, !isCardOpen(), userIdleProvider() < BreakClock.breakAfter else { return }
        player.play(Breaks.fidget(hookahAllowed: config.hookah, roll: Int.random(in: 0..<1000),
                                  cloudRoll: Int.random(in: 0..<1000), lidMan: config.figure == Figure.lidman.rawValue))
        render()
    }

    /// The cursor resting on the pet for a while makes it shy (at most once a minute).
    private func scheduleShy() {
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.player.state == .idle, self.config.desktopReactions, !self.isCardOpen(),
                      Date().timeIntervalSince(self.lastShy) > Self.shyCooldown else { return }
                if self.react(.shy) { self.lastShy = Date() }
            }
        }
        shyTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.shyAfter, execute: work)
    }

    /// Character, skin or accessory changed in settings: redraw everything in the new look.
    func setLook(skin: String, clipSkin: String?, accessory: String, figure: String, scarfFigures: Set<String>) {
        config.skin = skin
        config.clipSkin = clipSkin
        config.accessory = accessory
        config.scarfFigures = scarfFigures
        config.figure = figure
        persist()
        sprites.setLook(currentLook())
        render()
    }

    /// The look for the settings and the day, plus what the Mac puts on the pet: headphones while they're
    /// connected, a party hat on Friday evening.
    static func look(from config: PetConfig, on date: Date = Date(), headphones: Bool = false) -> Look {
        var look = Look.resolve(skin: config.activeSkin, accessory: config.activeAccessory, figure: config.figure, on: date)
        if headphones { look.extras.insert(.headphones) }
        if config.macReactions, PartyTime.isOn(at: date) { look.extras.insert(.partyHat) }
        return look
    }

    private func currentLook() -> Look {
        var look = Self.look(from: config, headphones: headphonesWorn)
        look.reduceMotion = reduceMotion
        return look
    }

    /// With "New every day", the look changes at midnight; the party hat goes on at 17:00 on Fridays.
    private var dayChange: DispatchWorkItem?

    private func scheduleDayChange() {
        dayChange?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.sprites.setLook(self.currentLook())
                self.render()
                self.scheduleDayChange()
            }
        }
        dayChange = work
        let calendar = Calendar.autoupdatingCurrent
        let midnight = calendar.nextDate(after: Date(), matching: DateComponents(hour: 0, minute: 0, second: 0),
                                         matchingPolicy: .nextTime) ?? Date().addingTimeInterval(86400)
        let next = [midnight, PartyTime.nextStart(after: Date(), calendar: calendar)].compactMap { $0 }.min() ?? midnight
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + max(1, next.timeIntervalSinceNow + 1), execute: work)
    }

    // MARK: Home

    var isHome: Bool { config.isHome }
    var doNotDisturb: Bool { config.doNotDisturb }

    /// Do-not-disturb sends the pet home. Only errors and hardware key prompts bring it out.
    func setDoNotDisturb(_ on: Bool) {
        guard player.state != .dragged else { return }
        if on, config.isHome {
            hover(false)
            // A peek or smile may already be visible when quiet mode is selected.
            if player.discardIfNeeded(in: .hidden) {
                render()
                updateClock()
            }
        }
        config.doNotDisturb = on
        persist()
        if on, !config.isHome, let home = nearestHome() {
            goHome(home, dive: true)
        } else {
            applyRest()
            onPlacementChange?()
        }
    }

    func toggleHome() {
        guard player.state != .dragged else { return }
        if config.isHome {
            leaveHome(clearDoNotDisturb: true)
            // Back to where it last sat on the desk, or a little below the hole.
            let size = PetSize(panel.frame.size)
            let fallback = PetPoint(x: panel.frame.minX, y: panel.frame.minY - 160)
            let desk = Placement.resolve(saved: config.origin ?? fallback, desk: config.deskPosition, size: size, screens: screens())
            player.playMovement(.drop, reduceMotion: reduceMotion)
            render()
            updateClock()
            animateMove(to: desk, persistDesk: config.origin == nil)
        } else if let home = nearestHome() {
            goHome(home, dive: true)
        }
    }

    struct Home {
        let spot: HomeSpot
        let display: UInt32?
    }

    private func homeDisplay() -> UInt32? { config.homeDisplay ?? NSScreen.screens.first.flatMap(Self.displayID) }

    private func homeSpots() -> [Home] {
        NSScreen.screens.map { screen in
            Home(spot: HomeGeometry.home(on: PetScreen(frame: PetRect(screen.frame), visible: PetRect(screen.visibleFrame)),
                                         notch: Self.notchRect(screen)),
                 display: Self.displayID(screen))
        }
    }

    static func displayID(_ screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    static func notchRect(_ screen: NSScreen) -> PetRect? {
        HomeGeometry.notch(screen: PetRect(screen.frame), left: screen.auxiliaryTopLeftArea.map(PetRect.init),
                           right: screen.auxiliaryTopRightArea.map(PetRect.init), safeTop: screen.safeAreaInsets.top)
    }

    /// Home on the screen the pet is on now, falling back to the remembered one and then the menu-bar screen.
    private func nearestHome() -> Home? {
        let homes = homeSpots()
        let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        let current = NSScreen.screens.first { $0.frame.contains(center) }.flatMap(Self.displayID)
        return homes.first { $0.display == current } ?? homes.first { $0.display == homeDisplay() } ?? homes.first
    }

    private func goHome(_ home: Home, dive: Bool) {
        config.isHome = true
        scheduleWave()
        config.homeDisplay = home.display
        panel.level = .statusBar
        persist()
        restingState = resolvedRest()
        player.play(restingState)
        if dive { player.playMovement(.dive, reduceMotion: reduceMotion) }
        render()
        renderAgents()
        updateClock()
        animateMove(to: HomeGeometry.windowOrigin(for: home.spot, size: PetSize(panel.frame.size)), persistDesk: false)
        onPlacementChange?()
    }

    /// Leaving clears do-not-disturb only when the pet really ends up on the desk; a drag that snaps back
    /// home keeps it (that decision is made on drop).
    private func leaveHome(clearDoNotDisturb: Bool) {
        guard config.isHome else { return }
        hover(false)
        config.isHome = false
        scheduleWave()
        if clearDoNotDisturb { config.doNotDisturb = false }
        panel.level = .floating
        persist()
        restingState = resolvedRest()
        player.play(restingState)
        renderAgents()
        onPlacementChange?()
    }

    private func followAtHome(x: Double) {
        guard config.isHome, !config.doNotDisturb, config.desktopReactions, !reduceMotion,
              reactionVisibility == .visible, player.state == .burrowed else { return }
        let gaze = Gaze.home(offset: x - center.x, scale: config.scale)
        guard gaze != homeGaze else { return }
        homeGaze = gaze
        render()
    }

    private func hover(_ inside: Bool) {
        hoverDelay?.cancel()
        hoverDelay = nil
        shyTimer?.cancel()
        shyTimer = nil
        petting.reset()
        if homeGaze != nil {
            homeGaze = nil
            render()
        }
        if inside, !config.isHome { scheduleShy() }
        guard inside, config.isHome else { return }
        if restingState == .homeSleep { checkUserIdle() }
        guard player.state == .burrowed else { return }
        // A trip across the menu bar shouldn't interrupt the pet.
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.followAtHome(x: NSEvent.mouseLocation.x) }
        }
        hoverDelay = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    func setDrain(_ rows: Int) {
        guard rows != drain else { return }
        drain = rows
        render()
    }

    func setAgents(_ cubes: [AgentCube], codex: [AgentCube] = [], noticing: Bool = true) {
        guard cubes != agents || codex != codexAgents else { return }
        // Something changed among the blocks: look over at that side (Codex left, Claude right).
        let side: PetState? = !noticing ? nil
            : WorkMoments.noticeable(old: codexAgents, new: codex) ? .glanceLeft
            : WorkMoments.noticeable(old: agents, new: cubes) ? .glanceRight : nil
        let strain = PetBrain.strain(agents + codexAgents)
        agents = cubes
        codexAgents = codex
        if mood == .lowLimit && (breakClock.showing || config.isHome) { applyRest() }
        if let side { glanceAtAgents(side) }
        // More or fewer agents at work: the pet at the desk works harder or eases off.
        if PetBrain.strain(cubes + codex) != strain, player.state.isAtDesk { render() }
        renderAgents()
        updateClock()
    }

    /// Looping states become the resting state; one-shots play once on top of it.
    /// Debug menu: mood states go through the same home rules as agent activity; home-only states just play.
    func preview(_ state: PetState) {
        let homeOnly: Set<PetState> = [.burrowed, .peekHold, .dive, .homeWork, .homeSleep, .homeDone,
                                       .homeAlert, .homeQuestion, .homeError, .homeMeeting]
        if !homeOnly.contains(state) {
            if state.loops {
                mood = state
                applyRest()
            } else {
                react(state)
            }
            return
        }
        player.play(state)
        render()
        updateClock()
    }

    // MARK: Input

    private func wireInput() {
        view.onFilesOver = { [weak self] over in
            guard let self, over != catching else { return }
            catching = over
            applyRest()
        }
        view.onFilesDropped = { [weak self] urls in self?.onDropFiles?(urls) }
        view.onPress = { [weak self] in self?.cancelFlick() }
        view.onHoldBegan = { [weak self] in self?.onHoldBegan?() ?? false }
        view.onHoldEnded = { [weak self] in self?.onHoldEnded?() }
        view.onHover = { [weak self] inside in self?.hover(inside) }
        view.onMouseMove = { [weak self] x in self?.mouseMoved(x: x) }
        view.onClick = { [weak self] in
            guard let self else { return }
            let visible = player.heldCue?.state ?? player.state
            switch PetClick(visible: visible, hasParcel: parcel != nil) {
            case .waiting:
                onTap?(true)
                return
            case .dismissMeeting:
                // "Got it": the headset comes off, a little hop, and the card stays shut this time.
                onDismissMeeting?()
                react(.hop)
                return
            case .snoozeBreak:
                // "Later": the mug goes away for 15 minutes.
                if breakClock.snooze(now: Date()) != nil { applyRest() }
                react(.hop)
                return
            case .update:
                onOpenUpdate?()
                return
            case .news:
                hasNews = false
                applyRest()
                react(.hop)
                onOpenNews?()
                return
            case .standard: break
            }
            if Self.macRests.contains(restingState), !config.isHome {
                // "Got it": back to idling (or the next thing in line) until this one ends.
                macDismissed.dismiss(restingState)
                applyRest()
                react(.hop)
                return
            }
            if ActivityState.rests.contains(restingState), !config.isHome {
                // The same for the gamepad, the popcorn, the glasses and the keys: away while it lasts.
                activityDismissed.dismiss(restingState)
                applyRest()
                react(.hop)
                return
            }
            let now = Date()
            recentClicks = config.isHome ? [] : recentClicks.filter { now.timeIntervalSince($0) < Self.clickWindow } + [now]
            if recentClicks.count >= Self.clicksToAnnoy {
                recentClicks.removeAll()
                react(.angry)
            } else {
                react(.hop)
            }
            onTap?(false)
        }
        view.onDragBegan = { [weak self] in
            guard let self else { return }
            placementRetry?.cancel()
            onDragStart?()
            dragHome = config.isHome ? nearestHome()?.spot : nil
            leaveHome(clearDoNotDisturb: false)
            dragGaze = nil
            player.play(.dragged)
            render()
            updateClock()
        }
        view.onDragDirection = { [weak self] direction in
            guard let self, !reduceMotion, player.state == .dragged, direction != dragGaze?.x else { return }
            dragGaze = Gaze(x: direction, y: -1)
            render()
        }
        view.onDragEnded = { [weak self] velocity, shaken in self?.endDrag(velocity: velocity, shaken: shaken) }
        view.onContextMenu = { [weak self] event in
            guard let self, let menu = contextMenu else { return }
            NSMenu.popUpContextMenu(menu, with: event, for: view)
        }
    }

    private func endDrag(velocity: PetPoint, shaken: Bool = false) {
        let size = PetSize(panel.frame.size)
        let homes = homeSpots()
        let origin = PetPoint(panel.frame.origin)
        // A flick toward a home counts too: check where it's thrown, not only where it was let go.
        let thrown = PetPoint(x: origin.x + velocity.x * Placement.throwTime, y: origin.y + velocity.y * Placement.throwTime)
        let leaving = dragHome
        dragHome = nil
        let spot = HomeGeometry.snapTarget(windowOrigin: origin, size: size, homes: homes.map(\.spot), leaving: leaving)
            ?? HomeGeometry.snapTarget(windowOrigin: thrown, size: size, homes: homes.map(\.spot), leaving: leaving)
        if let spot, let home = homes.first(where: { $0.spot == spot }) {
            goHome(home, dive: true)
            return
        }
        if config.doNotDisturb {
            config.doNotDisturb = false
            persist()
            restingState = resolvedRest()
        }
        let outcome = Placement.throwOutcome(from: PetPoint(panel.frame.origin), velocity: velocity,
                                             size: size, screens: screens())
        player.play(restingState)
        // A hard throw tumbles through the air, then lands against the side it hit, or on the floor;
        // a shaken pet lands dizzy.
        let landing: PetState = shaken ? .dizzy
            : outcome.wall == .right ? .splatRight : outcome.wall == .left ? .splatLeft : .drop
        let hard = Placement.isHardThrow(velocity)
        let moving = player.playMovement(hard ? .thrown : landing, reduceMotion: reduceMotion)
        render()
        updateClock()
        animateMove(to: outcome.destination, landing: hard && moving ? landing : nil)
    }

    /// Eases the window to a point; on the desk the final position is remembered.
    /// `landing`: a one-shot to play once the window arrives (the end of a throw).
    private func animateMove(to destination: PetPoint, persistDesk: Bool = true, landing: PetState? = nil) {
        moveGeneration += 1
        let generation = moveGeneration
        // Capture the intended display before the animation. Its global coordinates may change in flight.
        let desk = persistDesk ? DeskPosition(origin: destination, size: PetSize(panel.frame.size), screens: screens()) : nil
        if reduceMotion {
            // No sliding or throwing: the pet is simply where it lands.
            cancelFlick()
            finishMove(to: destination, desk: desk, persistDesk: persistDesk)
            return
        }
        // Animate the whole frame: on macOS 26+ the window animator ignores setFrameOrigin, which left the
        // pet wherever it was let go (even above the top edge, out of sight, when dropped into its home).
        isMoving = true
        let target = NSRect(origin: destination.ns, size: panel.frame.size)
        let complete: @MainActor @Sendable () -> Void = { [weak self] in
            guard let self, self.isMoving, generation == self.moveGeneration else { return }
            self.finishMove(to: destination, desk: desk, persistDesk: persistDesk)
            if let landing, self.player.state != .dragged, !self.config.isHome,
               self.player.playMovement(landing, reduceMotion: self.reduceMotion) {
                self.render()
                self.updateClock()
            }
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            panel.animator().setFrame(target, display: true)
        }, completionHandler: {
            MainActor.assumeIsolated { complete() }
        })
        // A disappearing window can miss its completion. Never block future placement checks on it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: complete)
    }

    /// Grabbing the pet mid-flight stops the flick where it is, so the cursor and the animation don't fight.
    private func cancelFlick() {
        isMoving = false
        moveGeneration += 1
        let frame = panel.frame
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().setFrame(frame, display: false)
        }
    }

    // MARK: Frames

    var isOnScreen: Bool {
        !config.isHidden && panel.occlusionState.contains(.visible)
    }

    private var reactionVisibility: ReactionVisibility {
        guard !screensAsleep, isOnScreen else { return .hidden }
        return dimmed ? .dimmed : .visible
    }

    /// The base and agent blocks stay current while covered. Never queue a greeting or a finish
    /// for the next time the window appears. Only a still-open request may re-arm its reminder.
    private func visibilityChanged() {
        let visibility = reactionVisibility
        let previousGaze = config.isHome ? homeGaze : currentGaze
        if visibility != .visible {
            pendingBreak?.cancel()
            pendingBreak = nil
            glance = nil
            homeGaze = nil
        }
        if player.discardIfNeeded(in: visibility) || (config.isHome ? homeGaze : currentGaze) != previousGaze { render() }
        scheduleWave()
        updateClock()
        resolveUpdateWelcome()
    }

    private var animatedCubes: Bool {
        guard !config.isHome, !reduceMotion else { return false }
        return AgentStack.needsAnimation(agents, repeatAlerts: config.repeatAlerts)
            || AgentStack.needsAnimation(codexAgents, repeatAlerts: config.repeatAlerts)
    }

    private var animationRate: Double {
        config.animationPace.rate(for: player.state, reduceMotion: reduceMotion)
    }

    /// Runs the frame timer only while the pet is visible, at the current state's frame rate.
    /// One wake-up per frame, exactly when the current frame ends (every frame has its own duration).
    /// While agent cubes are on screen the clock also keeps their 10 Hz beat.
    private func updateClock(fromTick: Bool = false) {
        // A frozen state under Reduce Motion has nothing to animate: no frame timer at all.
        let frozen = player.state == .homeSleep || (reduceMotion && MotionPolicy.stillFrame(for: player.state) != nil)
        let wasRunning = timer != nil
        timer?.invalidate()
        timer = nil
        guard reactionVisibility != .hidden, !frozen else { return }
        let now = CACurrentMediaTime()
        let sameState = clockState == player.state
        clockState = player.state
        if !fromTick {
            // Don't charge the new gesture for time spent holding the previous pose.
            if wasRunning && sameState {
                // Account for time already spent in this frame, so outside calls never stretch it.
                if player.advance(by: (now - lastTick) * animationRate) { render() }
            } else if !wasRunning {
                // Resuming after being hidden or occluded: no instant catch-up fidget either.
                nextFidget = Date().addingTimeInterval(Self.fidgetDelay())
                nextWorkMoment = Date().addingTimeInterval(WorkMoments.delay(first: true))
            }
            lastTick = now
        }
        let untilFrame = player.timeToNextFrame / animationRate
        let delay = max(0.008, animatedCubes ? min(untilFrame, 0.1) : untilFrame)
        guard delay.isFinite else { return }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = min(0.05, delay * 0.25)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let changed = player.advance(by: (now - lastTick) * animationRate)
        lastTick = now
        if changed { render() }
        if animatedCubes { renderAgents() }
        maybeFidget()
        maybeWorkMoment()
        updateClock(fromTick: true)
    }

    private func render() {
        // At home the top of the body is inside the hole, so a drained band would only show as a stray stripe.
        let pose = player.heldCue ?? (reduceMotion ? nil : player.settledCue)
        let state = pose?.state ?? player.state
        let index = pose?.frame ?? (reduceMotion ? (MotionPolicy.stillFrame(for: state) ?? player.frame) : player.frame)
        let gaze: Gaze? = switch state {
        case .dragged: reduceMotion ? nil : dragGaze
        case .burrowed: reduceMotion ? nil : homeGaze
        default: currentGaze
        }
        let frame = sprites.frame(state, index, drain: config.isHome ? 0 : drain,
                                  gaze: gaze, props: workProps)
        view.show(frame.image, canvas: frame.canvas)
    }

    /// The stack animates on a shared 10 Hz beat so it doesn't speed up or slow down with the pet's state.
    private func renderAgents() {
        // At home the stack would sit in the menu bar; the menu-bar counter covers it there.
        // Reduce Motion: the cubes keep their colors but stop spinning and bouncing.
        let tick = reduceMotion ? 0 : Int(CACurrentMediaTime() * 10)
        let canvas = AgentStack.canvas(for: config.isHome ? [] : agents, left: config.isHome ? [] : codexAgents,
                                       tick: tick, repeatAlerts: config.repeatAlerts && !reduceMotion)
        view.showAgents(canvas.opaquePixelCount > 0 ? canvas.makeImage() : nil, canvas: canvas)
    }

    // MARK: Placement

    private func screens() -> [PetScreen] {
        NSScreen.screens.map { screen in
            let id = Self.displayID(screen).map { id -> String in
                guard let uuid = CGDisplayCreateUUIDFromDisplayID(id) else { return "display-\(id)" }
                return CFUUIDCreateString(nil, uuid.takeRetainedValue()) as String
            }
            return PetScreen(frame: PetRect(screen.frame), visible: PetRect(screen.visibleFrame), displayID: id)
        }
    }

    /// The external display can return after the first wake notification, with no further screen event.
    /// Coalesce bursts and check at 1 and 2.5 seconds, without keeping a polling timer alive.
    private func restorePlacement() {
        placementRetry?.cancel()
        guard !screensAsleep else { return }
        settlePlacement()
        placementRetry = Task { [weak self] in
            for delay in [1000, 1500] {
                try? await Task.sleep(for: .milliseconds(delay))
                guard !Task.isCancelled else { return }
                self?.settlePlacement()
            }
        }
    }

    private func settlePlacement() {
        guard !screensAsleep, !isMoving, player.state != .dragged else { return }
        let previous = panel.frame
        placeOnScreen()
        if previous != panel.frame { onPlacementChange?() }
    }

    private func placeOnScreen() {
        let size = PetSize(panel.frame.size)
        let displays = screens()
        guard !displays.isEmpty else { return }
        // Upgrade a legacy position only when its screen is present, never from a fallback window.
        if config.deskPosition == nil, let saved = config.origin,
           let desk = DeskPosition(origin: saved, size: size, screens: displays) {
            config.deskPosition = desk
            persist()
        }
        let origin: PetPoint
        if config.isHome {
            let homes = homeSpots()
            guard let home = homes.first(where: { $0.display == homeDisplay() }) ?? homes.first else { return }
            origin = HomeGeometry.windowOrigin(for: home.spot, size: size)
        } else {
            origin = Placement.resolve(saved: config.origin, desk: config.deskPosition, size: size, screens: displays)
        }
        if panel.frame.origin != origin.ns { panel.setFrameOrigin(origin.ns) }
        // A Space or Dock change can affect the card even when the pet hasn't moved.
        NotificationCenter.default.post(name: PetPanel.placementDidChange, object: panel)
    }

    private func finishMove(to destination: PetPoint, desk: DeskPosition?, persistDesk: Bool) {
        isMoving = false
        if persistDesk, !config.isHome {
            config.origin = destination
            config.deskPosition = desk
            persist()
        }
        placeOnScreen()
        onPlacementChange?()
    }

    private func persist() {
        do {
            try store.save(config)
        } catch {
            NSLog("PixelPet: failed to save config: \(error.localizedDescription)")
        }
    }
}
