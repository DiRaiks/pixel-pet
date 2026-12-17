import AppKit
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
    var accessory = "none" { didSet { if !loading, accessory != oldValue { applyLook() } } }
    private func applyLook() { pet.setLook(skin: skin, accessory: accessory, figure: figure) }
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
        figure = c.figure
        skin = c.skin
        accessory = c.accessory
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
        accessibility = SelectionReader.isTrusted
        message = nil
    }

    /// The cheap check worth polling while a window is open: permissions change in System Settings.
    func refreshAccessibility() {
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

struct SettingsView: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            Section(L("Pet", "Кубик")) {
                Picker("Language / Язык", selection: $model.uiLanguage) {
                    ForEach(UILanguage.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker(L("Size", "Размер"), selection: $model.scale) {
                    ForEach(Array(PetConfig.scaleRange), id: \.self) { Text("×\($0)").tag($0) }
                }
                Picker(L("Character", "Персонаж"), selection: $model.figure) {
                    ForEach(Choices.figures, id: \.name) { Text($0.title).tag($0.name) }
                }
                // LM keeps his own colors; neither he nor the paperclip wears anything on top.
                Picker(L("Color", "Цвет"), selection: $model.skin) {
                    ForEach(Choices.skins, id: \.name) { Text($0.title).tag($0.name) }
                }
                .disabled(model.figure == Figure.lidman.rawValue)
                Picker(L("Accessory", "Аксессуар"), selection: $model.accessory) {
                    ForEach(Choices.accessories, id: \.name) { Text($0.title).tag($0.name) }
                }
                .disabled(model.figure != Figure.cube.rawValue)
                Toggle(L("Do not disturb (⌃⌥P)", "Не беспокоить (⌃⌥P)"), isOn: $model.doNotDisturb)
                Toggle(L("Desktop reactions", "Реагировать на рабочий стол"), isOn: $model.desktopReactions)
                    .help(L("Eyes follow the cursor, glances at the window you switch to, fades over fullscreen apps",
                             "Глаза за курсором, взгляд на новое окно, полупрозрачность над полноэкранными приложениями"))
                Toggle(L("React to the Mac", "Реагировать на Mac"), isOn: $model.macReactions)
                    .help(L("Headphones, music, mic or camera in use, heat, low power, the network, a full battery, screenshots, the theme, Friday evening. Only on/off signals, no content",
                             "Наушники, музыка, занятый микрофон или камера, перегрев, энергосбережение, сеть, полная батарея, скриншоты, тема, вечер пятницы. Только сигналы вкл/выкл, без содержимого"))
                Toggle(L("Notice what I'm doing", "Замечать, чем я занят"), isOn: $model.activityReactions)
                    .help(L("While no agent works: Spaces, typing, games, videos and code in front, apps opening and quitting, USB sticks, a new display, the keyboard layout. Only the time since the last key press is read, never the keys",
                             "Пока агенты стоят: рабочие столы, набор текста, игры, видео и код на переднем плане, запуск и закрытие программ, флешки, новый монитор, раскладка. Читается только время с последнего нажатия, не сами клавиши"))
                Toggle(L("Hookah breaks", "Кальян на перерывах"), isOn: $model.hookah)
                    .help(L("Now and then, when idle or after a big task, the cube smokes a hookah",
                             "Иногда в покое и после больших задач кубик курит кальян"))
                Picker(L("Fall asleep after", "Засыпать без активности"), selection: $model.sleepAfterMinutes) {
                    ForEach(Choices.sleep, id: \.minutes) { Text($0.title).tag($0.minutes) }
                }
                Toggle(L("Launch at login", "Запускать при входе в систему"), isOn: Binding(
                    get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            }
            Section("Claude Code") {
                LabeledContent(L("Hooks", "Хуки")) {
                    HStack {
                        StatusDot(ok: model.hooksConnected)
                        Text(model.hooksConnected ? L("connected", "подключены") : L("not connected", "не подключены")).foregroundStyle(.secondary)
                        Button(model.hooksConnected ? L("Disconnect", "Отключить") : L("Connect…", "Подключить…")) { model.toggleHooks() }
                    }
                }
                LabeledContent(L("Terminal statusline", "Statusline в терминале")) {
                    HStack {
                        switch model.statusLine {
                        case .ours:
                            StatusDot(ok: true)
                            Text(L("the cube's", "кубика")).foregroundStyle(.secondary)
                        case .foreign:
                            StatusDot(ok: true)
                            Text(L("yours, left as is", "ваша, не трогаю")).foregroundStyle(.secondary)
                        case .absent:
                            StatusDot(ok: false)
                            Text(L("none", "нет")).foregroundStyle(.secondary)
                            if model.hooksConnected { Button(L("Add", "Добавить")) { model.addStatusLine() } }
                        }
                    }
                }
                Picker(L("Model for questions (⌃⌥K)", "Модель для вопросов (⌃⌥K)"), selection: $model.askModel) {
                    ForEach(Choices.models, id: \.self) { Text($0).tag($0) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Where to answer permission requests", "Где отвечать на запросы разрешений"))
                    Picker(L("Where to answer permission requests", "Где отвечать на запросы разрешений"),
                           selection: $model.approveFromPet) {
                        Text(L("In the original app", "В исходном приложении")).tag(false)
                        Text(L("In Pixel Pet", "В кубике")).tag(true)
                    }
                    .labelsHidden().pickerStyle(.segmented)
                    Text(model.approveFromPet
                         ? L("Allow or deny in the card. After 60 seconds Claude Code takes over.",
                             "Разрешить или запретить можно в карточке. Через 60 секунд запрос вернётся в Claude Code.")
                         : L("Answer in Claude Code right away. The pet shows which session is waiting.",
                             "Отвечайте сразу в Claude Code. Кубик покажет, какая сессия ждёт."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Toggle(L("Event log (~/.pixelpet/events.log)", "Журнал событий (~/.pixelpet/events.log)"), isOn: $model.logEvents)
                    .help(L("Only session ids, projects and event names, no text", "Только id сессий, проекты и имена событий, без текстов"))
            }
            Section(L("Calls", "Звонки")) {
                Toggle(L("Remind about calls", "Напоминать о звонках"), isOn: $model.meetingAlerts)
                    .help(L("5 minutes before a meeting with a call link the cube puts on a headset, and an alarm rings in the last minute",
                             "За 5 минут до встречи со ссылкой на звонок кубик надевает гарнитуру, в последнюю минуту звенит будильник"))
                if model.meetingAlerts {
                    LabeledContent(L("Calendars", "Календари")) {
                        HStack {
                            switch model.calendarAccess {
                            case .granted:
                                StatusDot(ok: model.calendarCount > 0)
                                Text(model.calendarCount > 0
                                     ? L("visible: \(model.calendarCount)", "видно: \(model.calendarCount)")
                                     : L("none: add an account in Internet Accounts", "ни одного: добавьте аккаунт в «Учётных записях интернета»"))
                                    .foregroundStyle(.secondary)
                            case .denied:
                                StatusDot(ok: false)
                                Text(L("no access", "нет доступа")).foregroundStyle(.secondary)
                                Button(L("Open Settings…", "Открыть настройки…")) { MeetingMonitor.openPrivacySettings() }
                            case .limited:
                                StatusDot(ok: false)
                                Text(L("limited access: full access needed", "доступ ограничен: нужен полный")).foregroundStyle(.secondary)
                                Button(L("Open Settings…", "Открыть настройки…")) { MeetingMonitor.openPrivacySettings() }
                            case .notAsked:
                                Text(L("no access", "нет доступа")).foregroundStyle(.secondary)
                                Button(L("Allow…", "Разрешить…")) { model.onRequestCalendar?() }
                            }
                        }
                    }
                }
            }
            Section(L("Notifications", "Уведомления")) {
                Picker(L("Notifications", "Уведомления"), selection: $model.notifications) {
                    Text(L("Off", "Выключены")).tag(NotificationMode.off)
                    Text(L("When the cube can't be seen", "Когда кубика не видно")).tag(NotificationMode.whenHidden)
                    Text(L("Always", "Всегда")).tag(NotificationMode.always)
                }
                .help(L("Silent banners when an agent needs permission or an answer, finishes a long turn or fails. Only the project and what happened, never commands or files. The YubiKey has its own switch below",
                         "Баннеры без звука, когда агент ждёт разрешения или ответа, закончил долгий ход или упал. Только проект и что случилось, без команд и файлов. У YubiKey свой переключатель ниже"))
                if model.notifications != .off, model.notificationsAllowed == false {
                    HStack {
                        Text(L("Notifications are off for Pixel Pet in System Settings", "Уведомления для Pixel Pet выключены в Системных настройках"))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L("Open…", "Открыть…")) { Notifier.openSystemSettings() }
                    }
                }
            }
            Section(L("Breaks", "Перерывы")) {
                Picker(L("Remind about a break", "Напоминать о перерыве"), selection: $model.breakMinutes) {
                    ForEach(BreakClock.choices, id: \.self) { minutes in
                        Text(minutes == 0 ? L("Off", "Выключено") : L("Every \(minutes) min", "Каждые \(minutes) мин")).tag(minutes)
                    }
                }
                .help(L("After this long at the Mac without 5 minutes away, the cube yawns and holds up a mug. A click puts it off for 15 minutes. Any keyboard or mouse input counts as work; what you do isn't looked at",
                         "Если столько проработать без 5 минут вдали от Mac, кубик зевает и показывает кружку. Клик откладывает на 15 минут. Работой считается любой ввод с клавиатуры и мыши; что именно ты делаешь, не смотрится"))
            }
            if model.updatesAvailable {
                Section(L("Updates", "Обновления")) {
                    Toggle(L("Check for updates", "Проверять обновления"), isOn: $model.checkUpdates)
                        .help(L("Once a day asks GitHub whether there's a newer version. Nothing about you or your agents is sent. Off: no requests at all",
                                 "Раз в день спрашивает у GitHub, нет ли новой версии. Ничего о вас и агентах не отправляется. Выключено: никаких запросов"))
                    Toggle(L("Install updates automatically", "Устанавливать обновления автоматически"), isOn: $model.installUpdates)
                        .disabled(!model.checkUpdates)
                        .help(L("Downloads a new version in the background and installs it when Pixel Pet quits",
                                 "Скачивает новую версию в фоне и ставит её, когда Pixel Pet закрывается"))
                }
            }
            Section(L("Weekly recap", "Итоги недели")) {
                Toggle(L("Keep a weekly recap", "Собирать итоги недели"), isOn: $model.weeklyRecap)
                    .help(L("Day sums in ~/.pixelpet/stats.json: agent time, turns and steps per project folder, waits, the 5-hour limit. No commands, files or text; kept 8 weeks. On Mondays the cube brings a newspaper",
                             "Суммы по дням в ~/.pixelpet/stats.json: время агентов, ходы и шаги по папкам проектов, ожидания, лимит 5 ч. Без команд, файлов и текстов; хранится 8 недель. По понедельникам кубик приносит газету"))
                Button(L("Clear statistics", "Очистить статистику")) { model.onClearStats?() }
            }
            Section("YubiKey") {
                Toggle(L("Show when the key waits for a touch", "Подсказывать касание ключа"), isOn: $model.touchHint)
                    .help(L("When the key waits for a touch to sign with GPG, the cube takes it out and shows it. Reads only that system log message",
                             "Когда ключ ждёт касания для GPG-подписи, кубик достаёт его и показывает. Читает только это сообщение системного журнала"))
                Toggle(L("Also send a notification", "Ещё и уведомлением"), isOn: $model.touchNotification)
                    .disabled(!model.touchHint)
                    .help(L("A silent banner while the key waits, even when the cube is in sight. Off: only the cube shows it",
                             "Баннер без звука, пока ключ ждёт касания, даже когда кубик на виду. Выключено: показывает только кубик"))
            }
            Section("Codex") {
                Toggle(L("Follow Codex agents", "Следить за агентами Codex"), isOn: $model.watchCodex)
                    .help(L("Reads ~/.codex/sessions: Codex cubes on the left, Codex limits in the panel. Installs nothing",
                             "Читает ~/.codex/sessions: кубики Codex слева, лимиты Codex в панели. Ничего не устанавливает"))
            }
            Section(L("Translation (⌃⌥T)", "Перевод (⌃⌥T)")) {
                Picker(L("My language", "Мой язык"), selection: $model.nativeLanguage) {
                    ForEach(Choices.languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                Picker(L("Translate my language into", "Переводить мой язык на"), selection: $model.foreignLanguage) {
                    ForEach(Choices.languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                LabeledContent(L("Access to selected text", "Доступ к выделенному тексту")) {
                    HStack {
                        StatusDot(ok: model.accessibility)
                        Text(model.accessibility ? L("granted", "есть") : L("none", "нет")).foregroundStyle(.secondary)
                        if !model.accessibility { Button(L("Allow…", "Разрешить…")) { model.requestAccessibility() } }
                    }
                }
            }
            Section(L("Listening", "Слушать")) {
                Toggle(L("Listen to the mic (⌃⌥L, or press and hold the cube)", "Слушать микрофон (⌃⌥L или зажать кубик)"),
                       isOn: $model.listening)
                    .help(L("Asks for the microphone the first time it listens",
                             "Попросит доступ к микрофону, когда начнёт слушать в первый раз"))
                if model.listening {
                    Picker(L("I speak", "Я говорю на"), selection: $model.speechLanguage) {
                        Text(L("My language", "Моём языке")).tag("")
                        ForEach(Choices.languages, id: \.code) { Text($0.name).tag($0.code) }
                    }
                    .help(L("Recognized on this Mac; the language model is downloaded once. Nothing is recorded or sent anywhere",
                             "Распознаётся на этом Mac, языковая модель скачивается один раз. Ничего не записывается и никуда не отправляется"))
                }
            }
            if let message = model.message {
                Text(message).font(.callout).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        // Not pinned to its full height: the window caps it to the screen and the form scrolls.
        .frame(width: 480)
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
    var onKey: (() -> Void)?
    var onPoll: (() -> Void)?
    var onClose: (() -> Void)?
    private var timer: Timer?
    private var lastRefresh = Date.distantPast

    /// Measures how tall the content wants to be, laid out at its full height.
    private let measure: NSHostingView<AnyView>

    init(title: String, content: Content) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 400),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
        measure = NSHostingView(rootView: AnyView(content.fixedSize(horizontal: false, vertical: true)))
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
        refresh()
        // As tall as the content wants, but never beyond the screen (minus a margin); width stays fixed.
        let wanted = measure.fittingSize
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 800
        let height = min(wanted.height, (screen * 0.9).rounded())
        window.setContentSize(NSSize(width: wanted.width, height: height))
        window.contentMinSize = NSSize(width: wanted.width, height: min(height, 320))
        window.contentMaxSize = NSSize(width: wanted.width, height: wanted.height)
        if !window.isVisible { window.center() }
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
