import AppKit
import AVFoundation
import Observation
import PetCore
import PetSprites
import SwiftUI

/// Settings mirror the config; every change goes straight back to the pet and is saved.
@MainActor
@Observable
final class SettingsModel {
    @ObservationIgnored private let pet: PetController
    @ObservationIgnored let hooks: HookInstaller

    var scale = 4 { didSet { if !loading, scale != oldValue { pet.setScale(scale) } } }
    var doNotDisturb = false {
        didSet {
            guard !loading, doNotDisturb != oldValue else { return }
            pet.setDoNotDisturb(doNotDisturb)
            // The pet may refuse (e.g. while being dragged); show what actually happened.
            if pet.doNotDisturb != doNotDisturb { refresh() }
        }
    }
    var desktopReactions = true { didSet { update { $0.desktopReactions = desktopReactions } } }
    var sleepAfterMinutes = 10 { didSet { update { $0.sleepAfterMinutes = sleepAfterMinutes } } }
    var uiLanguage = UILanguage.en {
        didSet {
            guard !loading, uiLanguage != oldValue else { return }
            Loc.shared.language = uiLanguage
            update { $0.uiLanguage = uiLanguage.rawValue }
            onLanguage?()
        }
    }
    /// The language changed: windows and menus built in AppKit retitle themselves.
    @ObservationIgnored var onLanguage: (() -> Void)?
    var nativeLanguage = "ru" { didSet { update { $0.nativeLanguage = nativeLanguage } } }
    var foreignLanguage = "en" { didSet { update { $0.foreignLanguage = foreignLanguage } } }
    var speechLanguage = "" { didSet { update { $0.speechLanguage = speechLanguage } } }
    var askModel = "haiku" { didSet { update { $0.askModel = askModel } } }
    var figure = "cube" { didSet { if !loading, figure != oldValue { applyLook() } } }
    var skin = "lavender" { didSet { if !loading, skin != oldValue { applyLook() } } }
    var clipSkin: String? { didSet { if !loading, clipSkin != oldValue { applyLook() } } }
    var selectedSkin: String {
        get { figure == Figure.clip.rawValue ? clipSkin ?? skin : skin }
        set {
            if figure == Figure.clip.rawValue { clipSkin = newValue } else { skin = newValue }
        }
    }
    var accessory = "none" { didSet { if !loading, accessory != oldValue { applyLook() } } }
    var scarfFigures: Set<String> = [] { didSet { if !loading, scarfFigures != oldValue { applyLook() } } }
    var selectedAccessory: String {
        get { figure == Figure.cube.rawValue ? accessory : scarfFigures.contains(figure) ? "scarf" : "none" }
        set {
            if figure == Figure.cube.rawValue { accessory = newValue }
            else if newValue == "scarf" { scarfFigures.insert(figure) }
            else { scarfFigures.remove(figure) }
        }
    }

    private func applyLook() {
        pet.setLook(skin: skin, clipSkin: clipSkin, accessory: accessory, figure: figure, scarfFigures: scarfFigures)
    }
    var animationPace = AnimationPace.normal { didSet { update { $0.animationPace = animationPace } } }
    var repeatAlerts = false { didSet { update { $0.repeatAlerts = repeatAlerts } } }
    var simplifySmall = false { didSet { update { $0.simplifySmall = simplifySmall } } }
    var automaticClaudeChecks = false { didSet { update { $0.automaticClaudeChecks = automaticClaudeChecks } } }
    var sessionPaths = SessionPaths.duplicates {
        didSet {
            guard !loading, sessionPaths != oldValue else { return }
            update { $0.sessionPaths = sessionPaths }
            onAgentDisplay?()
        }
    }
    var meterSource = MeterSource.claude {
        didSet {
            guard !loading, meterSource != oldValue else { return }
            update { $0.meterSource = meterSource }
            onAgentDisplay?()
        }
    }
    @ObservationIgnored var onAgentDisplay: (() -> Void)?
    var logEvents = false { didSet { if !loading, logEvents != oldValue { pet.setLogEvents(logEvents) } } }
    var watchCodex = true {
        didSet {
            guard !loading, watchCodex != oldValue else { return }
            update { $0.watchCodex = watchCodex }
            onWatchCodex?(watchCodex)
        }
    }
    @ObservationIgnored var onWatchCodex: ((Bool) -> Void)?
    var approveFromPet = true {
        didSet {
            guard !loading, approveFromPet != oldValue else { return }
            update { $0.approveFromPet = approveFromPet }
            onApproveFromPet?()
        }
    }
    @ObservationIgnored var onApproveFromPet: (() -> Void)?
    var hookah = true { didSet { update { $0.hookah = hookah } } }
    var macReactions = true {
        didSet {
            guard !loading, macReactions != oldValue else { return }
            update { $0.macReactions = macReactions }
            onMacReactions?(macReactions)
        }
    }
    @ObservationIgnored var onMacReactions: ((Bool) -> Void)?
    var activityReactions = true {
        didSet {
            guard !loading, activityReactions != oldValue else { return }
            update { $0.activityReactions = activityReactions }
            onActivityReactions?(activityReactions)
        }
    }
    @ObservationIgnored var onActivityReactions: ((Bool) -> Void)?
    var meetingAlerts = false {
        didSet {
            guard !loading, meetingAlerts != oldValue else { return }
            update { $0.meetingAlerts = meetingAlerts }
            onMeetingAlerts?(meetingAlerts)
        }
    }
    @ObservationIgnored var onMeetingAlerts: ((Bool) -> Void)?
    var listening = false {
        didSet {
            guard !loading, listening != oldValue else { return }
            update { $0.listening = listening }
            onListening?(listening)
        }
    }
    @ObservationIgnored var onListening: ((Bool) -> Void)?
    /// Calendar access and how many calendars are visible, for the settings row.
    var calendarAccess = MeetingMonitor.Access.notAsked
    var calendarCount = 0
    @ObservationIgnored var calendarCountProvider: (() -> Int)?
    /// Settings opened or refocused: let the calendar monitor look at the permission again.
    @ObservationIgnored var onRefresh: (() -> Void)?
    @ObservationIgnored var onRequestCalendar: (() -> Void)?
    var touchHint = true {
        didSet {
            guard !loading, touchHint != oldValue else { return }
            update { $0.touchHint = touchHint }
            onTouchHint?(touchHint)
        }
    }
    @ObservationIgnored var onTouchHint: ((Bool) -> Void)?
    var touchNotification = true {
        didSet {
            guard !loading, touchNotification != oldValue else { return }
            update { $0.touchNotification = touchNotification }
        }
    }
    var notifications = NotificationMode.whenHidden {
        didSet {
            guard !loading, notifications != oldValue else { return }
            update { $0.notifications = notifications }
            onNotifications?(notifications)
        }
    }
    @ObservationIgnored var onNotifications: ((NotificationMode) -> Void)?
    var weeklyRecap = true {
        didSet {
            guard !loading, weeklyRecap != oldValue else { return }
            update { $0.weeklyRecap = weeklyRecap }
            onWeeklyRecap?(weeklyRecap)
        }
    }
    @ObservationIgnored var onWeeklyRecap: ((Bool) -> Void)?
    /// Updates: shown only in a build that can update (`updatesAvailable`).
    var updatesAvailable = false
    var checkUpdates = true {
        didSet {
            guard !loading, checkUpdates != oldValue else { return }
            update { $0.checkUpdates = checkUpdates }
            onCheckUpdates?(checkUpdates)
        }
    }
    @ObservationIgnored var onCheckUpdates: ((Bool) -> Void)?
    var installUpdates = false {
        didSet {
            guard !loading, installUpdates != oldValue else { return }
            onInstallUpdates?(installUpdates)
        }
    }
    @ObservationIgnored var onInstallUpdates: ((Bool) -> Void)?
    var breakMinutes = 60 {
        didSet {
            guard !loading, breakMinutes != oldValue else { return }
            update { $0.breakMinutes = breakMinutes }
            onBreakMinutes?(breakMinutes)
        }
    }
    @ObservationIgnored var onBreakMinutes: ((Int) -> Void)?
    @ObservationIgnored var onClearStats: (() -> Void)?
    /// Whether macOS lets the app post notifications (nil: not asked yet).
    var notificationsAllowed: Bool?
    var launchAtLogin = false
    var hooksConnected = false
    var statusLine = HookSettings.StatusLineState.absent
    var accessibility = false
    var microphone = AVAuthorizationStatus.notDetermined
    var page = SettingsPage.appearance
    var isOpen = false
    private var original: [SettingsPage: [SettingChange]] = [:]
    var message: String?
    @ObservationIgnored private var loading = false

    init(pet: PetController, hooks: HookInstaller) {
        self.pet = pet
        self.hooks = hooks
        refresh()
    }

    /// Re-reads the config and system state (window shown, app focused, permission granted elsewhere).
    func refresh() {
        loading = true
        defer { loading = false }
        let c = pet.config
        scale = c.scale
        doNotDisturb = c.doNotDisturb
        desktopReactions = c.desktopReactions
        sleepAfterMinutes = c.sleepAfterMinutes
        uiLanguage = UILanguage(rawValue: c.uiLanguage) ?? .en
        nativeLanguage = c.nativeLanguage
        foreignLanguage = c.foreignLanguage
        speechLanguage = c.speechLanguage
        askModel = c.askModel
        figure = Figure(rawValue: c.figure)?.rawValue ?? Figure.cube.rawValue
        skin = c.skin == Look.daily ? c.skin : Skin.named(c.skin).name
        clipSkin = c.clipSkin.flatMap { name in Choices.skins.contains { $0.name == name } ? name : nil }
        animationPace = c.animationPace
        repeatAlerts = c.repeatAlerts
        simplifySmall = c.simplifySmall
        sessionPaths = c.sessionPaths
        meterSource = c.meterSource
        automaticClaudeChecks = c.automaticClaudeChecks
        scarfFigures = c.scarfFigures
        accessory = c.accessory == Look.daily ? c.accessory : (Accessory(rawValue: c.accessory) ?? .none).rawValue
        logEvents = c.logEvents
        watchCodex = c.watchCodex
        approveFromPet = c.approveFromPet
        touchHint = c.touchHint
        touchNotification = c.touchNotification
        checkUpdates = c.checkUpdates
        notifications = c.notifications
        weeklyRecap = c.weeklyRecap
        breakMinutes = c.breakMinutes
        hookah = c.hookah
        macReactions = c.macReactions
        activityReactions = c.activityReactions
        meetingAlerts = c.meetingAlerts
        listening = c.listening
        onRefresh?()
        calendarAccess = MeetingMonitor.access
        calendarCount = calendarCountProvider?() ?? 0
        launchAtLogin = LaunchAtLogin.isEnabled
        hooksConnected = hooks.isInstalled
        statusLine = hooks.statusLineState
        refreshAccessibility()
        message = nil
    }

    /// The cheap check worth polling while a window is open: permissions change in System Settings.
    func refreshAccessibility() {
        let access = AVCaptureDevice.authorizationStatus(for: .audio)
        if access != microphone { microphone = access }
        let trusted = SelectionReader.isTrusted
        if trusted != accessibility { accessibility = trusted }
    }

    func setLaunchAtLogin(_ on: Bool) {
        message = LaunchAtLogin.set(on)
        launchAtLogin = LaunchAtLogin.isEnabled
    }

    func toggleHooks() {
        if hooksConnected {
            HookActions.disconnect(hooks)
        } else {
            HookActions.connect(hooks)
        }
        refresh()
    }

    func addStatusLine() {
        HookActions.addStatusLine(hooks)
        refresh()
    }

    func requestAccessibility() {
        SelectionReader.requestPermission()
    }

    private func update(_ change: (inout PetConfig) -> Void) {
        guard !loading else { return }
        pet.updateConfig(change)
    }
}

enum Choices {
    static let languages: [(code: String, name: String)] = [
        ("ru", "Русский"), ("en", "English"), ("uk", "Українська"), ("de", "Deutsch"), ("fr", "Français"),
        ("es", "Español"), ("it", "Italiano"), ("pt", "Português"), ("pl", "Polski"), ("tr", "Türkçe"),
        ("zh", "中文"), ("ja", "日本語"), ("ko", "한국어"),
    ]
    static let models = ["haiku", "sonnet", "opus"]
    @MainActor static var figures: [(name: String, title: String)] {
        [(Figure.cube.rawValue, L("Cube", "Кубик")), (Figure.lidman.rawValue, "LM"),
         (Figure.clip.rawValue, L("Paperclip", "Скрепка"))]
    }
    @MainActor static var skins: [(name: String, title: String)] {
        [
            ("lavender", L("Lavender", "Лавандовый")), ("mint", L("Mint", "Мятный")), ("peach", L("Peach", "Персиковый")),
            ("mono", L("Graphite", "Графитовый")), ("sky", L("Sky", "Небесный")), ("sakura", L("Sakura", "Сакура")),
            ("vanilla", L("Vanilla", "Ваниль")), ("night", L("Night", "Ночной")),
            (Look.daily, L("New every day", "Каждый день новый")),
        ]
    }
    @MainActor static var accessories: [(name: String, title: String)] {
        [
            ("none", L("None", "Без аксессуара")), ("glasses", L("Glasses", "Очки")),
            ("sunglasses", L("Sunglasses", "Солнечные очки")), ("headphones", L("Headphones", "Наушники")),
            ("cap", L("Cap", "Кепка")), ("beanie", L("Beanie", "Шапка-бини")), ("crown", L("Crown", "Корона")),
            ("bow", L("Bow", "Бантик")), ("flower", L("Flower", "Цветок")),
            ("propeller", L("Propeller hat", "Шапка с пропеллером")), ("scarf", L("Scarf", "Шарф")),
            ("mustache", L("Mustache", "Усы")),
            (Look.daily, L("New every day", "Каждый день новый")),
        ]
    }
    @MainActor static var sleep: [(minutes: Int, title: String)] {
        [
            (0, L("never", "никогда")), (5, L("5 min", "через 5 мин")), (10, L("10 min", "через 10 мин")),
            (15, L("15 min", "через 15 мин")), (30, L("30 min", "через 30 мин")), (60, L("1 hour", "через час")),
        ]
    }
}

struct StatusDot: View {
    let ok: Bool
    var body: some View {
        Circle().fill(ok ? Color(red: 0.11, green: 0.62, blue: 0.46) : Color.secondary.opacity(0.5)).frame(width: 8, height: 8)
    }
}

/// A regular titled window that brings the accessory app forward while it's open.
@MainActor
final class AppWindow<Content: View>: NSObject, NSWindowDelegate {
    let window: NSWindow
    var onOpen: (() -> Void)?
    var onKey: (() -> Void)?
    var onPoll: (() -> Void)?
    var onClose: (() -> Void)?
    private var timer: Timer?
    private var lastRefresh = Date.distantPast

    /// Measures how tall the content wants to be, laid out at its full height.
    private let measure: NSHostingView<AnyView>?
    private let preferredSize: NSSize?

    init(title: String, content: Content, preferredSize: NSSize? = nil) {
        self.preferredSize = preferredSize
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 400),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
        measure = preferredSize == nil ? NSHostingView(rootView: AnyView(content.fixedSize(horizontal: false, vertical: true))) : nil
        super.init()
        window.title = title
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: content)
        // The window decides the height; the content scrolls inside it when it's taller.
        host.sizingOptions = []
        window.contentView = host
        window.delegate = self
    }

    func show() {
        if !window.isVisible {
            lastRefresh = .distantPast
            refresh()
            onOpen?()
            let wanted = preferredSize ?? measure?.fittingSize ?? window.frame.size
            let screen = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1024, height: 800)
            let height = min(wanted.height, (screen.height * 0.9).rounded())
            let width = min(wanted.width, screen.width - 24)
            window.setContentSize(NSSize(width: width, height: height))
            window.contentMinSize = NSSize(width: width, height: min(height, 320))
            window.contentMaxSize = NSSize(width: width, height: wanted.height)
            window.center()
        } else {
            refresh()
        }
        // Activation is only a request for a background app; float the window above others until the
        // user focuses it, so a welcome shown at launch isn't buried under the frontmost app.
        window.level = .floating
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        timer?.invalidate()
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.onPoll?() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func close() { window.close() }

    func windowDidBecomeKey(_ notification: Notification) {
        window.level = .normal
        refresh()
    }

    /// Full refresh (reads settings.json, login items) at most once a second.
    private func refresh() {
        guard Date().timeIntervalSince(lastRefresh) > 1 else { return }
        lastRefresh = Date()
        onKey?()
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        onClose?()
    }
}

/// Only preferences participate in undo. Hook installation, system permission grants and deleting
/// statistics are separate actions and deliberately have no automatic inverse.
private struct SettingChange {
    let changed: @MainActor (SettingsModel) -> Bool
    let restore: @MainActor (SettingsModel) -> Void
}

extension SettingsModel {
    /// Capture once per window opening. Permission dialogs and switching apps can both trigger refresh().
    func beginEditing() {
        func remember<T: Equatable>(_ key: ReferenceWritableKeyPath<SettingsModel, T>) -> SettingChange {
            let value = self[keyPath: key]
            return SettingChange(changed: { $0[keyPath: key] != value }, restore: { $0[keyPath: key] = value })
        }
        original = [
            .appearance: [remember(\.figure), remember(\.skin), remember(\.clipSkin), remember(\.accessory), remember(\.scarfFigures), remember(\.scale)],
            .behavior: [remember(\.animationPace), remember(\.repeatAlerts), remember(\.simplifySmall), remember(\.sleepAfterMinutes),
                        remember(\.desktopReactions), remember(\.macReactions), remember(\.activityReactions), remember(\.hookah)],
            .agents: [remember(\.automaticClaudeChecks), remember(\.sessionPaths), remember(\.meterSource),
                      remember(\.watchCodex), remember(\.approveFromPet)],
            .notifications: [remember(\.doNotDisturb), remember(\.notifications), remember(\.meetingAlerts),
                             remember(\.touchHint), remember(\.touchNotification), remember(\.breakMinutes), remember(\.weeklyRecap)],
            .tools: [remember(\.askModel), remember(\.nativeLanguage), remember(\.foreignLanguage),
                     remember(\.listening), remember(\.speechLanguage)],
            .general: [remember(\.uiLanguage), remember(\.loginEnabled), remember(\.logEvents),
                       remember(\.checkUpdates), remember(\.installUpdates)],
        ]
        isOpen = true
    }

    var loginEnabled: Bool {
        get { launchAtLogin }
        set { setLaunchAtLogin(newValue) }
    }

    var canRestore: Bool { original[page]?.contains { $0.changed(self) } == true }

    func restorePage() {
        for setting in original[page] ?? [] where setting.changed(self) { setting.restore(self) }
    }

    func endEditing() {
        isOpen = false
        original.removeAll()
    }
}
