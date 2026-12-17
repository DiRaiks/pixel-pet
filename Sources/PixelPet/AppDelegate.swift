import AppKit
import Carbon
import PetCore
import PetIntegrations
import PetSprites

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var pet: PetController?
    private var agents: AgentMonitor?
    private var menu: StatusMenu?
    private var panel: StatusPanel?
    private var recap: RecapPanel?
    private var updates: UpdateCenter?
    /// The update card; kept here, the closures only hold it weakly.
    private var updateCard: UpdatePanel?
    /// After a restart into a new version: the pop out of the box, run once the pet has started.
    private var welcomeUpdate: (() -> Void)?
    private var stats: StatsKeeper?
    private var recapClock: Timer?
    private var hotKeys: [HotKey] = []
    /// SIGTERM (`pkill`, `kill`) quits like the menu does, so the pet's own `claude` runs are stopped too.
    private var terminationSignal: DispatchSourceSignal?
    private var translator: Translator?
    private var asker: Asker?
    private var listener: Listener?
    private var desktop: DesktopSensor?
    private var settings: AppWindow<SettingsView>?
    private var welcome: AppWindow<OnboardingView>?
    private var touch: TouchWatcher?
    private var power: PowerMonitor?
    private var meetings: MeetingMonitor?
    private var mac: MacMonitor?
    private var activity: ActivitySensor?
    private var permissions: PermissionDesk?
    private let notifier = Notifier()
    private var settingsModel: SettingsModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        signal(SIGTERM, SIG_IGN)
        let terminationSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        terminationSignal.setEventHandler { NSApp.terminate(nil) }
        terminationSignal.resume()
        self.terminationSignal = terminationSignal
        let exportArgs = CommandLine.arguments
        // Debug aid for screenshots: the cards in light or dark whatever the system uses.
        if let i = exportArgs.firstIndex(of: "--appearance"), i + 1 < exportArgs.count {
            NSApp.appearance = NSAppearance(named: exportArgs[i + 1] == "dark" ? .darkAqua : .aqua)
        }
        if let i = exportArgs.firstIndex(of: "--export-sprites"), i + 1 < exportArgs.count {
            // The skin may name a character instead ("lidman", "clip"), or both: "clip:mint".
            let named = i + 2 < exportArgs.count ? exportArgs[i + 2].split(separator: ":").map(String.init) : []
            let figure = named.first.flatMap(Figure.init(rawValue:)) ?? .cube
            let skin = Skin.named(named.last ?? "lavender")
            let accessory = i + 3 < exportArgs.count ? Accessory(rawValue: exportArgs[i + 3]) ?? .none : .none
            SpriteExport.run(to: URL(fileURLWithPath: exportArgs[i + 1]), look: Look(skin: skin, accessory: accessory, figure: figure))
            NSApp.terminate(nil)
            return
        }
        if let i = exportArgs.firstIndex(of: "--export-work"), i + 1 < exportArgs.count {
            ReadmeExport.work(to: URL(fileURLWithPath: exportArgs[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if let i = exportArgs.firstIndex(of: "--export-readme"), i + 1 < exportArgs.count {
            ReadmeExport.run(to: URL(fileURLWithPath: exportArgs[i + 1]))
            NSApp.terminate(nil)
            return
        }
        if let i = exportArgs.firstIndex(of: "--export-dmg-background"), i + 1 < exportArgs.count {
            DMGBackground.run(to: URL(fileURLWithPath: exportArgs[i + 1]))
            NSApp.terminate(nil)
            return
        }
        // One pet at a time: a second copy would fight over the socket and the screen.
        let me = NSRunningApplication.current
        if NSRunningApplication.runningApplications(withBundleIdentifier: me.bundleIdentifier ?? "")
            .contains(where: { $0 != me && !$0.isTerminated }) {
            NSApp.terminate(nil)
            return
        }
        NSApp.mainMenu = Self.editMenu()
        // Leftover quick-ask sessions from a previous run.
        AskSessions.removeAll()
        let hooks = HookInstaller()
        do {
            try hooks.upgradeIfOlderInstall()
        } catch {
            NSLog("PixelPet: failed to add new hook events: \(error.localizedDescription)")
        }
        do {
            try hooks.refreshScriptIfInstalled()
        } catch {
            NSLog("PixelPet: failed to refresh hook script: \(error.localizedDescription)")
        }
        let store = ConfigStore()
        Loc.shared.language = UILanguage(rawValue: store.load().uiLanguage) ?? .en
        // Sprites are drawn once, straight in the saved look.
        let pet = PetController(store: store, sprites: SpriteLibrary(look: PetController.look(from: store.load())))
        let agents = AgentMonitor(pet: pet, hooks: hooks)
        // Permission requests answered from a card by the pet.
        let permissions = PermissionDesk(pet: pet, status: agents.status)
        agents.onPermission = { data, reply in permissions.receive(data, reply: reply) }
        agents.onSessionEnd = { permissions.sessionEnded($0) }
        permissions.onSettledElsewhere = { agents.permissionSettled($0) }
        agents.onPermissionAnswered = { permissions.answeredElsewhere($0) }
        let notifier = notifier
        agents.onNotice = { [weak pet] key, session, action, codex in
            guard let pet else { return }
            switch action {
            case .clear: notifier.clear(key)
            case .post(let notice):
                guard let session, pet.mayNotify else { return notifier.clear(key) }
                // The card by the pet already asks.
                if notice == .permission, !codex, permissions.isAsking(session.id) { return notifier.clear(key) }
                let project = session.project ?? String(session.id.prefix(8))
                notifier.post(key, title: NoticeText.title(notice, project: project),
                              body: NoticeText.body(notice, session: session, codex: codex))
            }
        }
        // The key waits on the user right now: its notification goes out whether or not the pet can be seen
        // and under do-not-disturb too, unless it's turned off (then only the pet shows it).
        pet.onTouching = { [weak pet] waiting in
            guard let pet else { return }
            if waiting, pet.config.touchNotification {
                notifier.post("key-touch", title: NoticeText.touchTitle(), body: NoticeText.touchBody())
            } else {
                notifier.clear("key-touch")
            }
        }
        self.permissions = permissions
        let panel = StatusPanel(model: agents.status)
        agents.status.breakWorked = { [weak pet] in pet?.breakWorked(now: $0) }
        let menu = StatusMenu(pet: pet, hooks: hooks)
        agents.onChange = { [weak menu] active, limits, codexLimits in
            menu?.update(active: active, limits: limits, codexLimits: codexLimits)
            DispatchQueue.main.async { panel.refit() }
        }
        let showPanel = { [weak agents, weak pet] in
            guard let agents, let pet, !pet.isHidden else { return }
            if !panel.isShown { agents.panelWillShow() }
            panel.toggle(from: pet.anchorView)
        }
        pet.onTap = { [weak permissions, weak pet] waiting in
            if let permissions, permissions.isShown { return permissions.bringForward() }
            guard waiting, panel.isShown, let pet else { return showPanel() }
            panel.show(from: pet.anchorView, animated: false)
        }

        notifier.onSession = { [weak agents, weak pet, weak permissions] key in
            guard let agents, let pet, let row = agents.status.sessions.row(id: key) else { return }
            if SessionNavigation.activate(row.target) { return }
            if let permissions, permissions.isShown { return permissions.bringForward() }
            // Even while hidden, the pet's window remains an anchor for an explicitly requested card.
            agents.panelWillShow()
            agents.status.revealOnOpen = key
            panel.show(from: pet.anchorView, animated: !panel.isShown)
        }
        menu.onShowPanel = showPanel
        self.panel = panel
        let translator = Translator(pet: pet)
        translator.onLimits = { [weak agents] in agents?.absorb($0) }
        self.translator = translator
        let asker = Asker(pet: pet)
        asker.onLimits = { [weak agents] in agents?.absorb($0) }
        self.asker = asker
        pet.onDropFiles = { [weak asker] in asker?.attach($0) }
        // Only one card at a time.
        translator.panel.onShow = { [weak panel, weak asker] in
            panel?.close()
            asker?.panel.close()
        }
        asker.panel.onShow = { [weak panel, weak translator] in
            panel?.close()
            translator?.panel.close()
        }
        let statusShow = panel.onShow
        panel.onShow = { [weak translator, weak asker] in
            translator?.panel.close()
            asker?.panel.close()
            statusShow?()
        }
        menu.onAsk = { [weak asker] in asker?.toggle() }
        // Press and hold the pet, or ⌃⌥L: listen to the mic; the text goes on to Claude or the translator.
        let listener = Listener(pet: pet)
        self.listener = listener
        listener.onAsk = { [weak asker] text in asker?.ask(text) }
        listener.onTranslate = { [weak translator] text in translator?.translate(text) }
        listener.questionOpen = { [weak asker] in asker?.panel.isShown ?? false }
        listener.questionDraft = { [weak asker] in asker?.model.draft ?? "" }
        listener.onDraft = { [weak asker] text in asker?.model.draft = text }
        listener.panel.onShow = { [weak panel, weak translator, weak asker] in
            panel?.close()
            translator?.panel.close()
            asker?.panel.close()
        }
        // Any other card opening ends the take.
        let showTranslator = translator.panel.onShow, showAsker = asker.panel.onShow, showStatus = panel.onShow
        translator.panel.onShow = { [weak listener] in showTranslator?(); listener?.stop() }
        asker.panel.onShow = { [weak listener] in showAsker?(); listener?.stop() }
        panel.onShow = { [weak listener] in showStatus?(); listener?.stop() }
        pet.onHoldBegan = { [weak listener] in listener?.begin(handsFree: false) ?? false }
        pet.onHoldEnded = { [weak listener] in listener?.end() }
        menu.onListen = { [weak listener] in listener?.toggle() }
        menu.onTranslate = { [weak translator] in translator?.translateSelection() }
        pet.isCardOpen = { [weak panel, weak translator, weak asker, weak permissions, weak listener] in
            (panel?.isShown ?? false) || (translator?.panel.isShown ?? false) || (asker?.panel.isShown ?? false)
                || (permissions?.isShown ?? false) || (listener?.panel.isShown ?? false)
        }
        // A permission request is what needs you now: the other cards make way for it.
        permissions.onShow = { [weak panel, weak translator, weak asker, weak listener] in
            panel?.close()
            translator?.panel.close()
            asker?.panel.close()
            listener?.stop()
        }
        // The weekly recap: day sums kept as agents work, a card from the menu or the Monday newspaper.
        let stats = StatsKeeper(enabled: pet.config.weeklyRecap)
        agents.stats = stats
        permissions.onAnswered = { stats.record { $0.recordAnswerInPet(at: Date()) } }
        let recapModel = RecapModel()
        let recap = RecapPanel(model: recapModel)
        let showRecap = { [weak pet] in
            guard let pet, !pet.isHidden else { return }
            pet.setNews(false)
            recapModel.stats = stats.stats
            recapModel.lastWeek = true
            recap.toggle(from: pet.anchorView)
        }
        pet.onOpenNews = showRecap
        if CommandLine.arguments.contains("--show-recap") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { showRecap() }
        }
        menu.onShowRecap = showRecap
        let recapShow = recap.onShow
        recap.onShow = { [weak panel, weak translator, weak asker] in
            panel?.close()
            translator?.panel.close()
            asker?.panel.close()
            recapShow?()
        }
        let statusShows = panel.onShow, translatorShows = translator.panel.onShow, askerShows = asker.panel.onShow
        panel.onShow = { [weak recap] in statusShows?(); recap?.close() }
        translator.panel.onShow = { [weak recap] in translatorShows?(); recap?.close() }
        asker.panel.onShow = { [weak recap] in askerShows?(); recap?.close() }
        let permissionsShow = permissions.onShow
        permissions.onShow = { [weak recap] in
            permissionsShow?()
            recap?.close()
        }
        let cardOpen = pet.isCardOpen
        pet.isCardOpen = { [weak recap] in cardOpen() || (recap?.isShown ?? false) }
        self.recap = recap
        self.stats = stats
        setUpUpdates(pet: pet, menu: menu, closeOthers: { [weak panel, weak translator, weak asker, weak recap] in
            panel?.close(); translator?.panel.close(); asker?.panel.close(); recap?.close()
        })
        pet.onDragStart = { [weak translator, weak asker, weak recap, weak listener] in
            listener?.stop()
            panel.close()
            translator?.panel.close()
            asker?.panel.close()
            recap?.close()
        }
        // ⌃⌥P: do not disturb (home, quiet). ⌃⌥T: translate the selection. ⌃⌥K: ask Claude. ⌃⌥L: listen.
        // Shown next to the menu items too.
        hotKeys = [
            HotKey(keyCode: kVK_ANSI_P, modifiers: controlKey | optionKey, id: 1) { [weak menu] in menu?.toggleDND() },
            HotKey(keyCode: kVK_ANSI_T, modifiers: controlKey | optionKey, id: 2) { [weak translator] in
                translator?.translateSelection()
            },
            HotKey(keyCode: kVK_ANSI_K, modifiers: controlKey | optionKey, id: 3) { [weak asker] in asker?.toggle() },
            HotKey(keyCode: kVK_ANSI_L, modifiers: controlKey | optionKey, id: 4) { [weak listener] in listener?.toggle() },
        ]
        // Debug aid: `open PixelPet.app --args --show-panel` opens the panel once limits had time to load.
        if let i = CommandLine.arguments.firstIndex(of: "--translate-text"), i + 1 < CommandLine.arguments.count {
            let text = CommandLine.arguments[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { translator.translate(text) }
            if CommandLine.arguments.contains("--with-claude") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { translator.translateWithClaude() }
            }
            // A second translation in the same languages once the first is done (it used to hang).
            if let j = CommandLine.arguments.firstIndex(of: "--translate-again"), j + 1 < CommandLine.arguments.count {
                let again = CommandLine.arguments[j + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { translator.translate(again) }
            }
        }
        let args = CommandLine.arguments
        // Debug aid: drop a file on the pet without a mouse (with `--ask`, the question goes after it).
        let dropped = args.firstIndex(of: "--drop-file").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        if let dropped {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { asker.attach([URL(fileURLWithPath: dropped)]) }
        }
        if let i = args.firstIndex(of: "--ask"), i + 1 < args.count {
            let question = args[i + 1]
            let followUp = args.firstIndex(of: "--ask-followup").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
            let delay = args.firstIndex(of: "--ask-delay").flatMap { $0 + 1 < args.count ? Double(args[$0 + 1]) : nil }
            DispatchQueue.main.asyncAfter(deadline: .now() + (delay ?? (dropped == nil ? 1 : 3))) { asker.ask(question) }
            if let followUp {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    while asker.model.conversation.isStreaming { try? await Task.sleep(for: .milliseconds(200)) }
                    asker.ask(followUp)
                }
            }
        }
        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { showPanel() }
        }
        pet.contextMenu = menu.menu
        self.pet = pet
        self.agents = agents
        self.menu = menu
        pet.start()
        // Just updated: the first thing on screen is the box the new version pops out of.
        welcomeUpdate?()
        welcomeUpdate = nil
        agents.start()
        let settingsModel = SettingsModel(pet: pet, hooks: hooks)
        self.settingsModel = settingsModel
        settingsModel.onWatchCodex = { [weak agents] on in agents?.setWatchingCodex(on) }
        settingsModel.onAgentDisplay = { [weak agents] in agents?.preferencesChanged() }
        settingsModel.onApproveFromPet = { [weak self] in self?.permissions?.settingsChanged() }
        let settings = AppWindow(title: L("Pixel Pet Settings", "Pixel Pet — настройки"),
                                 content: SettingsView(model: settingsModel),
                                 preferredSize: NSSize(width: 760, height: 600))
        settings.onOpen = { settingsModel.beginEditing() }
        settings.onClose = { settingsModel.endEditing() }
        settings.onKey = { settingsModel.refresh() }
        settings.onPoll = { settingsModel.refreshAccessibility() }
        var openSettings: () -> Void = {}
        var finishWelcome: () -> Void = {}
        let welcome = AppWindow(title: "Pixel Pet", content: OnboardingView(
            model: settingsModel, onSettings: { openSettings() }, onDone: { finishWelcome() }))
        welcome.onKey = { settingsModel.refresh() }
        welcome.onPoll = { settingsModel.refreshAccessibility() }
        // Seen once is enough, however the window was closed.
        welcome.onClose = { [weak pet] in
            guard let pet, !pet.config.onboarded else { return }
            pet.updateConfig { $0.onboarded = true }
        }
        openSettings = { [weak settings] in settings?.show() }
        finishWelcome = { [weak welcome] in welcome?.close() }
        menu.onSettings = { [weak settings] in settings?.show() }
        menu.onWelcome = { [weak welcome] in welcome?.show() }
        self.settings = settings
        self.welcome = welcome
        // The welcome window's title is just the app name, the same in every language.
        settingsModel.onLanguage = { [weak settings] in
            settings?.window.title = L("Pixel Pet Settings", "Pixel Pet — настройки")
        }
        if CommandLine.arguments.contains("--show-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak settings] in settings?.show() }
        }
        if !pet.config.onboarded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak welcome] in welcome?.show() }
        }
        let power = PowerMonitor { [weak pet] reading in pet?.setPower(reading) }
        power.start()
        self.power = power
        // The Mac around the pet: headphones, music, mic and camera, heat, power, network, screenshots, theme.
        let mac = MacMonitor()
        mac.onChange = { [weak pet] state, animate in pet?.setMac(state, animate: animate) }
        mac.onScreenshot = { [weak pet] in pet?.screenshotTaken() }
        mac.onTheme = { [weak pet] dark in pet?.themeChanged(dark: dark) }
        mac.setRunning(pet.config.macReactions)
        self.mac = mac
        settingsModel.onMacReactions = { [weak mac, weak pet] on in
            mac?.setRunning(on)
            pet?.macReactionsChanged()
        }
        // What the user does while no agent works: Spaces, typing, the app in front, devices, the layout.
        let activity = ActivitySensor(pet: pet)
        activity.setRunning(pet.config.activityReactions)
        self.activity = activity
        settingsModel.onActivityReactions = { [weak activity] on in activity?.setRunning(on) }
        settingsModel.calendarCountProvider = { [weak self] in self?.meetings?.calendarCount ?? 0 }
        settingsModel.onMeetingAlerts = { [weak self, weak settingsModel] on in
            self?.setMeetingAlerts(on, askForAccess: true)
            settingsModel?.refresh()
        }
        settingsModel.onRequestCalendar = { [weak self] in self?.meetings?.requestAccess() }
        // Turning listening off ends a take in progress; begin() refuses new ones while it's off.
        settingsModel.onListening = { [weak self] on in if !on { self?.listener?.stop() } }
        setMeetingAlerts(pet.config.meetingAlerts, askForAccess: false)
        setTouchHint(pet.config.touchHint)
        settingsModel.onTouchHint = { [weak self] on in self?.setTouchHint(on) }
        settingsModel.notificationsAllowed = notifier.allowed
        notifier.onAllowedChange = { [weak settingsModel] in settingsModel?.notificationsAllowed = $0 }
        settingsModel.onNotifications = { [notifier] mode in
            if mode == .off { notifier.clearAll() }
        }
        settingsModel.onRefresh = { [weak self, notifier] in
            self?.meetings?.reload()
            Task { await notifier.refreshAllowed() }
        }
        settingsModel.onWeeklyRecap = { [weak self, weak pet] on in
            self?.stats?.enabled = on
            if !on { pet?.setNews(false) }
        }
        settingsModel.onClearStats = { [weak self] in self?.stats?.clear() }
        if let updates, updates.isAvailable {
            settingsModel.updatesAvailable = true
            settingsModel.installUpdates = updates.installsAutomatically
            settingsModel.onCheckUpdates = { updates.checksAutomatically = $0 }
            settingsModel.onInstallUpdates = { updates.installsAutomatically = $0 }
        }
        settingsModel.onBreakMinutes = { [weak pet] in pet?.setBreakMinutes($0) }
        // Monday's newspaper: looked for at launch and every few minutes after.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.checkRecap() }
        let recapClock = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkRecap() }
        }
        recapClock.tolerance = 30
        RunLoop.main.add(recapClock, forMode: .common)
        self.recapClock = recapClock
        let desktop = DesktopSensor(pet: pet)
        pet.onPlacementChange = { [weak desktop, weak self] in
            desktop?.reconfigure()
            self?.permissions?.settingsChanged()
        }
        desktop.start()
        self.desktop = desktop
    }

    /// Calendar reminders on or off; turning them on asks for calendar access the first time.
    private func setMeetingAlerts(_ on: Bool, askForAccess: Bool) {
        guard on != (meetings != nil), let pet else { return }
        if on {
            let monitor = MeetingMonitor()
            monitor.onPhase = { [weak pet] phase in pet?.setMeetingPhase(phase) }
            monitor.onUpcoming = { [weak self] meeting in self?.agents?.status.nextMeeting = meeting }
            monitor.onAccessChange = { [weak self] in self?.settingsModel?.refresh() }
            pet.onDismissMeeting = { [weak monitor] in monitor?.dismissCurrent() }
            meetings = monitor
            monitor.start(askForAccess: askForAccess)
        } else {
            meetings?.stop()
            meetings = nil
            pet.onDismissMeeting = nil
        }
    }

    /// Updates, in the signed release build: Sparkle finds and installs them, the pet shows a box and the
    /// card holds the choices. After a restart into the version chosen before, the pet pops out of the box
    /// and the card says what's new.
    private func setUpUpdates(pet: PetController, menu: StatusMenu, closeOthers: @escaping () -> Void) {
        let updates = UpdateCenter()
        let card = UpdatePanel(content: UpdateView(model: updates.model))
        updateCard = card
        self.updates = updates
        // Hidden or not, the card shows by where the pet is: Sparkle waits on its buttons.
        let open = { [weak pet, weak card, weak updates] in
            guard let pet, let card, let updates else { return }
            updates.model.look = pet.look
            if card.isShown { card.refit() } else { closeOthers(); card.show(from: pet.anchorView) }
        }
        // Every way the card closes (its buttons, a click elsewhere, Esc, another card) ends up here.
        card.onClose = { [weak updates] in updates?.cardClosed() }
        updates.model.onPhaseChange = { [weak card] in DispatchQueue.main.async { card?.refit() } }
        updates.onCard = { [weak card] show in show ? open() : card?.close() }
        updates.onParcel = { [weak pet, weak menu, weak updates] parcel in
            pet?.setParcel(parcel)
            menu?.setPendingUpdate(parcel == nil ? nil : updates?.model.version)
        }
        pet.onOpenUpdate = { open() }
        menu.onOpenUpdate = { open() }
        let cardOpen = pet.isCardOpen
        pet.isCardOpen = { [weak card] in cardOpen() || (card?.isShown ?? false) }
        updates.start(checks: pet.config.checkUpdates)
        guard updates.isAvailable else { return }
        menu.onCheckUpdates = { [weak updates] in updates?.checkNow() }
        // Trying updates out (scripts/update-test.sh): the daily check, right away.
        if CommandLine.arguments.contains("--update-check-now") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak updates] in updates?.checkInBackground() }
        }
        if updates.welcome(after: pet.config.lastVersion) {
            // Played by `welcomeUpdate` right after `pet.start()`: started any earlier, the pet's first
            // resting state would replace it.
            welcomeUpdate = { [weak pet] in
                pet?.celebrateUpdate()
                DispatchQueue.main.asyncAfter(deadline: .now() + PetState.updateDone.totalDuration + 0.3) { open() }
            }
        }
        if pet.config.lastVersion != updates.model.current {
            pet.updateConfig { $0.lastVersion = updates.model.current }
        }
    }

    /// Follow the system log for a YubiKey waiting for a touch, or stop.
    private func setTouchHint(_ on: Bool) {
        guard on != (touch != nil), let pet else { return }
        if on {
            let watcher = TouchWatcher { [weak pet] at in
                DispatchQueue.main.async { MainActor.assumeIsolated { pet?.keySignal(at: at) } }
            }
            watcher.start()
            touch = watcher
        } else {
            touch?.stop()
            touch = nil
            pet.clearTouch()
        }
    }

    /// The newspaper comes out once a week, when there's a recap worth reading and the pet can be seen.
    private func checkRecap() {
        guard let pet, let stats, pet.config.weeklyRecap, pet.isOnScreen else { return }
        let now = Date()
        guard RecapPlan.due(now: now, shownFor: pet.config.recapShownFor, stats: stats.stats) else { return }
        pet.updateConfig { $0.recapShownFor = RecapPlan.weekKey(now) }
        pet.setNews(true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        ClaudeProcesses.terminateAll()
        stats?.stop()
        touch?.stop()
        agents?.stop()
        AskSessions.removeAll()
    }

    /// An accessory app shows no menu bar of its own, but text fields still need the standard Edit key
    /// equivalents (⌘X/⌘C/⌘V/⌘A/⌘Z), which AppKit routes through the main menu.
    private static func editMenu() -> NSMenu {
        let main = NSMenu()
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        return main
    }
}
