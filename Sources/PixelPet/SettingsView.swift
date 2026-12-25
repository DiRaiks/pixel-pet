import AVFoundation
import PetCore
import PetSprites
import SwiftUI

enum SettingsPage: CaseIterable {
    case appearance, behavior, agents, notifications, tools, general

    @MainActor var title: String {
        switch self {
        case .appearance: L("Appearance", "Внешность")
        case .behavior: L("Behavior", "Поведение")
        case .agents: L("Agents", "Агенты")
        case .notifications: L("Notifications", "Уведомления")
        case .tools: L("Tools", "Инструменты")
        case .general: L("General", "Общие")
        }
    }

    var symbol: String {
        switch self {
        case .appearance: "face.smiling"
        case .behavior: "waveform.path.ecg"
        case .agents: "terminal"
        case .notifications: "bell"
        case .tools: "sparkles"
        case .general: "slider.horizontal.3"
        }
    }
}

struct SettingsView: View {
    @Bindable var model: SettingsModel
    @State private var hovered: SettingsPage?
    @State private var confirmClear = false
    @Environment(\.colorScheme) private var scheme

    private var accent: Color {
        scheme == .dark ? Color(red: 0.74, green: 0.70, blue: 1) : Color(red: 0.35, green: 0.28, blue: 0.74)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                HStack {
                    Text(model.page.title).font(.system(size: 21, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if model.canRestore {
                        Button {
                            model.restorePage()
                        } label: {
                            Label(L("Revert changes", "Вернуть как было"), systemImage: "arrow.uturn.backward")
                        }
                        .buttonStyle(.borderless)
                        .help(L("Restore this section to how it was when Settings opened",
                                "Вернуть настройки этого раздела к моменту открытия окна"))
                    }
                }
                .padding(.horizontal, 24).frame(height: 64)
                ScrollView {
                    VStack(alignment: .leading, spacing: 15) {
                        switch model.page {
                        case .appearance: AppearanceSettings(model: model)
                        case .behavior: behavior
                        case .agents: agents
                        case .notifications: notifications
                        case .tools: tools
                        case .general: general
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24).padding(.bottom, 22)
                }
                .id(model.page)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(accent)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 7) {
                if let icon = Self.brand {
                    Image(decorative: icon, scale: 1).resizable().interpolation(.none).frame(width: 40, height: 40)
                }
                Text("Pixel Pet").font(.system(size: 16, weight: .semibold))
            }
            .padding(.leading, 3).frame(height: 62)
            ForEach(SettingsPage.allCases, id: \.self) { page in
                let selected = page == model.page
                Button {
                    model.page = page
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: page.symbol).frame(width: 18).accessibilityHidden(true)
                        Text(page.title).fontWeight(selected ? .semibold : .regular)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11).frame(height: 35)
                    .foregroundStyle(selected ? accent : Color.primary)
                    .background(selected ? accent.opacity(0.13) : Color.primary.opacity(hovered == page ? 0.055 : 0),
                                in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hovered = page } else if hovered == page { hovered = nil }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength: 4)
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                Text("Pixel Pet · \(version)").font(.caption).foregroundStyle(.secondary)
                    .padding(.leading, 12).padding(.bottom, 14)
            }
        }
        .padding(.horizontal, 11).frame(width: 183)
        .background(Color.primary.opacity(0.035))
    }

    private static let brand = SpriteFactory.frame(for: .idle, index: 0, agentCubes: false).makeImage()

    @ViewBuilder private var behavior: some View {
        SettingsGroup(L("Motion", "Движение")) {
            SettingRow(L("Animation pace", "Ритм анимаций")) {
                Picker(L("Animation pace", "Ритм анимаций"), selection: $model.animationPace) {
                    Text(L("Calm", "Спокойный")).tag(AnimationPace.calm)
                    Text(L("Normal", "Обычный")).tag(AnimationPace.normal)
                    Text(L("Lively", "Энергичный")).tag(AnimationPace.lively)
                }
            }
            SettingSwitch(L("Repeat alert animations", "Повторять анимации напоминаний"),
                          L("Repeat the wave every 45 seconds and keep call reminders moving.",
                            "Махать каждые 45 секунд и повторять анимацию напоминания о звонке."), $model.repeatAlerts)
            SettingSwitch(L("Fewer details at ×2", "Меньше деталей при ×2"),
                          L("Always hide desk props. Automatic with four or more busy agents.",
                            "Всегда скрывать предметы на столе. От четырёх работающих агентов они скрываются сами."), $model.simplifySmall)
            SettingRow(L("Fall asleep after", "Засыпать без активности")) {
                Picker(L("Fall asleep after", "Засыпать без активности"), selection: $model.sleepAfterMinutes) {
                    ForEach(Choices.sleep, id: \.minutes) { Text($0.title).tag($0.minutes) }
                    if !Choices.sleep.contains(where: { $0.minutes == model.sleepAfterMinutes }) {
                        Text(L("\(model.sleepAfterMinutes) min", "\(model.sleepAfterMinutes) мин")).tag(model.sleepAfterMinutes)
                    }
                }
            }
        }
        SettingsGroup(L("Reactions", "Реакции")) {
            SettingSwitch(L("Cursor and windows", "Курсор и окна"),
                          L("Follow the pointer and glance at new windows.", "Следить за курсором и смотреть на новые окна."), $model.desktopReactions)
            SettingSwitch(L("React to the Mac", "Реагировать на Mac"),
                          L("Music, battery, network and other system signals.", "Музыка, батарея, сеть и другие сигналы системы."), $model.macReactions)
            SettingSwitch(L("Notice what I’m doing", "Замечать, чем я занят"),
                          L("Games, video and typing. Keystrokes aren’t recorded.", "Игры, видео и набор текста. Нажатые клавиши не записываются."), $model.activityReactions)
            SettingSwitch(L("Hookah breaks", "Кальян на перерыве"), $model.hookah)
        }
    }

    @ViewBuilder private var agents: some View {
        SettingsGroup(L("Claude Code permissions", "Где отвечать на запросы Claude Code")) {
            answerChoice(false, L("In the original app", "Там, где запущен агент"),
                         L("Answer right away. The pet shows which session is waiting.",
                           "Ответ доступен сразу. Кубик покажет, какая сессия ждёт."))
            answerChoice(true, L("In the pet’s card", "В карточке кубика"),
                         L("Claude Code takes over after 60 seconds or if the card is unavailable.",
                           "Через 60 секунд или без карточки запрос вернётся в Claude Code."))
        }
        SettingsGroup(L("Sessions and limits", "Сессии и лимиты")) {
            SettingSwitch(L("Show Codex sessions", "Показывать сессии Codex"), $model.watchCodex)
                .help(L("Reads local files in ~/.codex/sessions.", "Читает локальные файлы в ~/.codex/sessions."))
            SettingRow(L("Show folder path", "Показывать путь к папке")) {
                Picker(L("Show folder path", "Показывать путь к папке"), selection: $model.sessionPaths) {
                    Text(L("For duplicate names", "При совпадении имён")).tag(SessionPaths.duplicates)
                    Text(L("Always", "Всегда")).tag(SessionPaths.always)
                    Text(L("On click", "По нажатию")).tag(SessionPaths.onDemand)
                }
            }
            SettingRow(L("Pet’s limit meter", "Лимит на кубике"),
                       !model.watchCodex && model.meterSource == .codex
                       ? L("Hidden while Codex is off.", "Скрыт, пока Codex выключен.") : nil) {
                Picker(L("Pet’s limit meter", "Лимит на кубике"), selection: $model.meterSource) {
                    Text("Claude").tag(MeterSource.claude)
                    Text("Codex").tag(MeterSource.codex).disabled(!model.watchCodex)
                    Text(L("Off", "Не показывать")).tag(MeterSource.off)
                }
            }
            SettingRow(L("Refresh Claude limits", "Обновлять лимиты Claude"),
                       L("Automatic checks call Haiku and use your Claude quota.",
                         "Автопроверка отправляет запрос к Haiku и расходует квоту Claude.")) {
                Picker(L("Refresh Claude limits", "Обновлять лимиты Claude"), selection: $model.automaticClaudeChecks) {
                    Text(L("Manually", "Вручную")).tag(false)
                    Text(L("Automatically", "Автоматически")).tag(true)
                }
            }
        }
        SettingsGroup(L("Claude Code connection", "Подключение Claude Code")) {
            SettingRow(L("Hooks", "Хуки")) {
                StatusDot(ok: model.hooksConnected)
                Text(model.hooksConnected ? L("Connected", "Подключены") : L("Not connected", "Не подключены")).foregroundStyle(.secondary)
                Button(model.hooksConnected ? L("Disconnect", "Отключить") : L("Connect…", "Подключить…")) { model.toggleHooks() }
            }
            SettingRow(L("Terminal status line", "Строка состояния терминала")) {
                switch model.statusLine {
                case .ours: Text("Pixel Pet")
                case .foreign: Text(L("Custom", "Своя"))
                case .absent:
                    Text(L("None", "Нет")).foregroundStyle(.secondary)
                    if model.hooksConnected { Button(L("Add", "Добавить")) { model.addStatusLine() } }
                }
            }
        }
    }

    private func answerChoice(_ inPet: Bool, _ title: String, _ detail: String) -> some View {
        let selected = model.approveFromPet == inPet
        return Button {
            model.approveFromPet = inPet
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 15)).foregroundStyle(selected ? accent : .secondary)
                SettingLabel(title: title, detail: detail)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var notifications: some View {
        SettingsGroup(L("When to get my attention", "Когда привлекать внимание")) {
            SettingRow(L("Agent banners", "Баннеры агентов")) {
                Picker(L("Agent banners", "Баннеры агентов"), selection: $model.notifications) {
                    Text(L("Off", "Выключены")).tag(NotificationMode.off)
                    Text(L("When the pet is hidden", "Когда кубика не видно")).tag(NotificationMode.whenHidden)
                    Text(L("Always", "Всегда")).tag(NotificationMode.always)
                }
            }
            if model.notifications != .off, model.notificationsAllowed == false {
                SettingRow(L("Notifications are off in macOS", "Уведомления выключены в macOS")) {
                    Button(L("Open Settings…", "Открыть настройки…")) { Notifier.openSystemSettings() }
                }
            }
            SettingSwitch(L("Do not disturb", "Не беспокоить"),
                          L("Hide the pet in its burrow · ⌃⌥P", "Кубик прячется в норку · ⌃⌥P"), $model.doNotDisturb)
            SettingSwitch(L("Show when YubiKey needs a touch", "Подсказывать касание YubiKey"), $model.touchHint)
            if model.touchHint {
                SettingSwitch(L("Also send a YubiKey banner", "Показывать баннер YubiKey"), $model.touchNotification)
            }
        }
        SettingsGroup(L("During the day", "В течение дня")) {
            SettingSwitch(L("Remind me about calls", "Напоминать о звонках"),
                          L("Five minutes before a meeting with a call link.", "За пять минут до встречи со ссылкой на звонок."), $model.meetingAlerts)
            if model.meetingAlerts { calendarStatus }
            SettingRow(L("Break reminder", "Напоминать о перерыве")) {
                Picker(L("Break reminder", "Напоминать о перерыве"), selection: $model.breakMinutes) {
                    ForEach(BreakClock.choices, id: \.self) { minutes in
                        Text(minutes == 0 ? L("Off", "Выключено") : L("Every \(minutes) min", "Каждые \(minutes) мин")).tag(minutes)
                    }
                }
            }
            SettingSwitch(L("Weekly recap", "Итоги недели"),
                          L("Keep eight weeks of totals and bring the paper on Mondays.",
                            "Хранить итоги за восемь недель и приносить газету по понедельникам."), $model.weeklyRecap)
        }
    }

    private var calendarStatus: some View {
        SettingRow(L("Calendars", "Календари")) {
            switch model.calendarAccess {
            case .granted:
                StatusDot(ok: model.calendarCount > 0)
                Text(model.calendarCount > 0 ? L("\(model.calendarCount) visible", "Видно календарей · \(model.calendarCount)")
                                             : L("Add a calendar account", "Добавьте учётную запись"))
            case .denied, .limited:
                Text(L("Full access needed", "Нужен полный доступ")).foregroundStyle(.secondary)
                Button(L("Open Settings…", "Открыть настройки…")) { MeetingMonitor.openPrivacySettings() }
            case .notAsked:
                Button(L("Allow…", "Разрешить…")) { model.onRequestCalendar?() }
            }
        }
    }

    @ViewBuilder private var tools: some View {
        SettingsGroup(L("Questions · ⌃⌥K", "Вопросы · ⌃⌥K")) {
            SettingRow(L("Claude model", "Модель Claude")) {
                Picker(L("Claude model", "Модель Claude"), selection: $model.askModel) {
                    ForEach(Choices.models, id: \.self) { Text($0.capitalized).tag($0) }
                }
            }
        }
        SettingsGroup(L("Translate selection · ⌃⌥T", "Перевод выделенного текста · ⌃⌥T")) {
            language(L("My language", "Мой язык"), $model.nativeLanguage)
            language(L("Second language", "Второй язык"), $model.foreignLanguage)
            SettingRow(L("Access to selected text", "Доступ к выделенному тексту")) {
                StatusDot(ok: model.accessibility)
                if #available(macOS 27.3, *), model.accessibility {
                    Button(L("Manage apps…", "Выбрать приложения…")) { model.requestAccessibility() }
                } else if model.accessibility {
                    Text(L("Granted", "Есть"))
                } else {
                    Button(L("Allow…", "Разрешить…")) { model.requestAccessibility() }
                }
            }
        }
        SettingsGroup(L("Dictation · ⌃⌥L", "Диктовка · ⌃⌥L")) {
            SettingSwitch(L("Listen when held", "Слушать при удержании"),
                          L("Hold the pet to dictate. Speech is recognized on this Mac.",
                            "Зажмите кубик, чтобы говорить. Речь распознаётся на этом Mac."), $model.listening)
            if model.listening {
                language(L("Spoken language", "Язык речи"), $model.speechLanguage, includeDefault: true)
                SettingRow(L("Microphone", "Микрофон")) {
                    switch model.microphone {
                    case .authorized: Text(L("Access granted", "Доступ разрешён"))
                    case .notDetermined: Text(L("Asked on first use", "Запрос при первом запуске"))
                    default: Text(L("Disabled in System Settings", "Выключен в системных настройках"))
                    }
                }
            }
        }
    }

    private func language(_ title: String, _ selection: Binding<String>, includeDefault: Bool = false) -> some View {
        SettingRow(title) {
            Picker(title, selection: selection) {
                if includeDefault { Text(L("My language", "Мой язык")).tag("") }
                ForEach(Choices.languages, id: \.code) { Text($0.name).tag($0.code) }
            }
        }
    }

    @ViewBuilder private var general: some View {
        SettingsGroup(L("Application", "Приложение")) {
            SettingRow("Language / Язык") {
                Picker("Language / Язык", selection: $model.uiLanguage) {
                    ForEach(UILanguage.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            SettingSwitch(L("Launch at login", "Запускать при входе в macOS"), $model.loginEnabled)
            if let message = model.message { Text(message).font(.callout).foregroundStyle(.red) }
            if model.updatesAvailable {
                SettingSwitch(L("Check for updates", "Проверять обновления"),
                              L("Check GitHub once a day.", "Проверять GitHub раз в день."), $model.checkUpdates)
                SettingSwitch(L("Install updates automatically", "Устанавливать автоматически"),
                              L("Install downloaded updates when Pixel Pet quits.", "Устанавливать обновления при выходе из Pixel Pet."), $model.installUpdates)
                    .disabled(!model.checkUpdates)
            }
        }
        SettingsGroup(L("Local data", "Локальные данные")) {
            SettingSwitch(L("Event log", "Журнал событий"),
                          L("Session IDs, folders and event names in ~/.pixelpet/events.log. No message text.",
                            "ID сессий, папки и названия событий в ~/.pixelpet/events.log. Без текста сообщений."), $model.logEvents)
            SettingRow(L("Weekly statistics", "Статистика по неделям")) {
                Button(L("Clear statistics…", "Очистить статистику…")) { confirmClear = true }
                    .confirmationDialog(L("Delete all weekly statistics?", "Удалить всю статистику за недели?"),
                                        isPresented: $confirmClear, titleVisibility: .visible) {
                        Button(L("Delete", "Удалить"), role: .destructive) { model.onClearStats?() }
                        Button(L("Cancel", "Отмена"), role: .cancel) {}
                    } message: {
                        Text(L("This cannot be undone.", "Это действие нельзя отменить."))
                    }
            }
        }
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.headline).accessibilityAddTraits(.isHeader) }
            Group(subviews: content) { rows in
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        if row.id != rows.first?.id { Divider().padding(.horizontal, 15) }
                        row.padding(.horizontal, 15).padding(.vertical, 10)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
                .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.primary.opacity(0.09), lineWidth: 1))
            }
        }
    }
}

private struct SettingLabel: View {
    let title: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
            if let detail { Text(detail).font(.callout).foregroundStyle(.primary.opacity(0.68)) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingRow<Content: View>: View {
    let title: String
    let detail: String?
    let content: Content

    init(_ title: String, _ detail: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.detail = detail
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 8) {
            SettingLabel(title: title, detail: detail)
            Spacer(minLength: 6)
            HStack(spacing: 7) { content }.labelsHidden().fixedSize()
        }
    }
}

private struct SettingSwitch: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    init(_ title: String, _ isOn: Binding<Bool>) {
        self.init(title, nil, isOn)
    }

    init(_ title: String, _ detail: String?, _ isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        SettingRow(title, detail) {
            Toggle(title, isOn: $isOn).toggleStyle(.switch).controlSize(.small)
        }
    }
}
