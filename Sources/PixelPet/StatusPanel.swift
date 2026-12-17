import AppKit
import PetCore
import SwiftUI

/// Card next to the pet (status, translation). A borderless panel rather than NSPopover:
/// glass popovers take their tint from the wallpaper, which fights a solid, readable card.
@MainActor
final class CardPanel<Content: View> {
    private let panel: NSPanel
    /// Called when the card opens, e.g. to refresh what it shows.
    var onShow: (() -> Void)?
    private var monitors: [Any] = []
    private weak var anchor: NSView?
    /// Bumped on every show/close so a fade-out finishing late can't hide a card that was just reopened.
    private var generation = 0
    private var isClosing = false
    private var clock: Timer?
    private var resignObserver: NSObjectProtocol?
    /// Every `tickInterval` while open, for text that depends on the time.
    var onTick: (() -> Void)?
    var tickInterval: TimeInterval = 30
    var onClose: (() -> Void)?

    /// `keyboard: true` lets the card take typing (like Spotlight) without activating the app.
    /// Cards that hold a decision (a permission request) stay open through clicks elsewhere.
    private let staysOpen: Bool

    init(content: Content, keyboard: Bool = false, staysOpen: Bool = false) {
        self.staysOpen = staysOpen
        let panel = CardWindow(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.acceptsKey = keyboard
        self.panel = panel
        if keyboard, Self.closesOnOutsideClick {
            // A typing card closes when the user moves to another app (⌘Tab, Mission Control, a click).
            resignObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            }
        }
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: content)
        panel.onCancel = { [weak self] in self?.close() }
    }

    var isShown: Bool { panel.isVisible && !isClosing }

    func toggle(from view: NSView) {
        isShown ? close() : show(from: view)
    }

    /// `animated: false` for cards opened from a hotkey: those must appear at once.
    func show(from view: NSView, animated: Bool = true) {
        guard let petWindow = view.window else { return }
        generation += 1
        isClosing = false
        anchor = view
        onShow?()
        // Content set just before showing isn't laid out yet: measure it laid out, or the card is placed
        // for a stub and then grows over the pet.
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.setContentSize(panel.contentView?.fittingSize ?? NSSize(width: 340, height: 200))
        let origin = position(for: panel.frame.size, near: petWindow.frame, on: petWindow.screen ?? NSScreen.main)
        // Enter: fade in while settling 6 pt toward the pet, ease-out, under 200 ms.
        if animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let lift: CGFloat = origin.y >= petWindow.frame.maxY ? 6 : -6
            panel.setFrameOrigin(NSPoint(x: origin.x, y: origin.y + lift))
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
                panel.animator().alphaValue = 1
                // The window animator ignores setFrameOrigin (macOS 26+); the whole frame does animate.
                panel.animator().setFrame(NSRect(origin: origin, size: panel.frame.size), display: true)
            }
        } else {
            panel.setFrameOrigin(origin)
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        }
        if panel.canBecomeKey { panel.makeKey() }
        watchOutsideClicks()
        // "Resets in" and "seen N min ago" keep moving while the card is open (only cards that need it).
        clock?.invalidate()
        guard onTick != nil else { return }
        let clock = Timer(timeInterval: tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.onTick?() }
        }
        clock.tolerance = tickInterval / 6
        RunLoop.main.add(clock, forMode: .common)
        self.clock = clock
    }

    func close() {
        guard isShown else { return }
        isClosing = true
        generation += 1
        let closing = generation
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        clock?.invalidate()
        clock = nil
        onClose?()
        // Exit faster than enter (and not at all with Reduce Motion).
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == closing else { return }
                self.isClosing = false
                self.panel.orderOut(nil)
            }
        })
    }

    /// Re-fits the card after its content changed, keeping the edge next to the pet in place, and then
    /// keeping the whole card on screen (a long result grows it past the edge otherwise).
    func refit() {
        guard isShown, let petWindow = anchor?.window, let size = panel.contentView?.fittingSize,
              size != panel.frame.size else { return }
        let pet = petWindow.frame
        // Grown past the edge of the screen where it is: placed again, which may move it to the other side
        // of the pet rather than over it.
        // By the middle, not the edge: SwiftUI may already have resized the window from its top, pulling
        // its bottom edge below the pet's top.
        let above = panel.frame.midY >= pet.midY
        var fitted = size
        if let area = (petWindow.screen ?? NSScreen.main)?.visibleFrame { fitted.height = min(fitted.height, area.height) }
        // On the same side it grows away from the pet, from its edge nearest to it.
        let origin = position(for: fitted, near: pet, on: petWindow.screen, preferAbove: above)
        panel.setFrame(NSRect(origin: origin, size: fitted), display: true)
    }

    /// Above the pet when there's room, otherwise below, otherwise beside it; centered and kept on screen.
    private func position(for size: NSSize, near pet: NSRect, on screen: NSScreen?, preferAbove: Bool = true) -> NSPoint {
        let area = (screen ?? NSScreen.main)?.visibleFrame ?? pet.insetBy(dx: -1000, dy: -1000)
        let p = CardPlacement.origin(for: PetSize(size), near: PetRect(pet), in: PetRect(area), preferAbove: preferAbove)
        return NSPoint(x: p.x, y: p.y)
    }

    /// Debug aid (`--keep-cards`): scripted checks shouldn't be cut short by clicks elsewhere.
    static var closesOnOutsideClick: Bool { !CommandLine.arguments.contains("--keep-cards") }

    /// Clicks in other apps close the card. (No Esc: a global monitor can't consume it, so the frontmost
    /// app would get it too, and it would need Accessibility just for that.)
    private func watchOutsideClicks() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        guard Self.closesOnOutsideClick, !staysOpen else { return }
        let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        // Clicks inside our own windows don't close it: the pet toggles cards itself, and system sheets
        // hosted by the card (Translation's language download) must stay usable.
        monitors = [global].compactMap { $0 }
    }
}

struct StatusPanelView: View {
    let model: StatusModel

    private func meetingLine(_ meeting: Meeting) -> String {
        let minutes = Int((meeting.start.timeIntervalSince(model.now) / 60).rounded(.up))
        let when = minutes <= 0 ? L("Call starting", "Звонок начинается") : L("Call in \(minutes) min", "Звонок через \(minutes) мин")
        return meeting.title.isEmpty ? when : "\(when): \(meeting.title)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let meeting = model.nextMeeting {
                Label {
                    Text(meetingLine(meeting)).font(.callout).lineLimit(1)
                } icon: {
                    Image(systemName: "alarm")
                }
                Divider()
            }
            if let worked = model.breakWorked?(model.now) {
                HStack {
                    Label(L("No break for", "Без перерыва"), systemImage: "cup.and.saucer").font(.callout)
                    Spacer()
                    Text(Format.duration(worked)).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
                Divider()
            }
            SessionsSection(model: model)
            Divider()
            LimitsSection(model: model)
        }
        .padding(16)
        .frame(width: 384)
        .environment(\.controlActiveState, .key)
        .frame(maxHeight: model.maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
    }
}

private struct LimitsSection: View {
    let model: StatusModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("Limits", "Лимиты")).font(.headline)
                Spacer()
                // With Codex on, each group says how fresh it is instead.
                if !model.codexEnabled, let observed = model.limits?.observedAt {
                    Text(Format.ago(observed, now: model.now)).font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    model.onRefreshLimits?()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .disabled(model.isProbing)
                .help(L("Refresh limits (uses a Haiku request)", "Обновить лимиты с помощью запроса к Haiku"))
            }
            if model.codexEnabled {
                LimitGroup(title: "Claude", limits: model.limits, probing: model.isProbing, now: model.now)
                LimitGroup(title: "Codex", limits: model.codexLimits, probing: false, now: model.now)
            } else {
                LimitGroup(title: nil, limits: model.limits, probing: model.isProbing, now: model.now)
            }
        }
    }
}

private struct LimitGroup: View {
    let title: String?
    let limits: UsageLimits?
    let probing: Bool
    let now: Date

    var body: some View {
        let current = limits?.current(at: now)
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                HStack {
                    Text(title).font(.subheadline.weight(.medium))
                    Spacer()
                    if let observed = limits?.observedAt {
                        Text(Format.ago(observed, now: now)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if let current, !current.isEmpty {
                LimitRow(title: L("5h", "5 ч"), window: current.fiveHour, low: UsageLimits.fiveHourLow, now: now)
                LimitRow(title: L("7d", "7 дн"), window: current.sevenDay, low: UsageLimits.sevenDayLow, now: now)
            } else {
                Text(probing ? L("Checking limits…", "Узнаю лимиты…") : L("Limits not known yet", "Лимиты пока неизвестны"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

private struct LimitRow: View {
    let title: String
    let window: LimitWindow?
    let low: Double
    let now: Date

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.callout).frame(width: 34, alignment: .leading)
            if let window {
                ProgressView(value: min(window.usedPercent, 100), total: 100)
                    // The pet's own purple; the system accent turns gray while the app is inactive, which it always is.
                    .tint(window.usedPercent >= low ? Color(red: 0.89, green: 0.29, blue: 0.29) : Color(red: 0.5, green: 0.47, blue: 0.87))
                Text("\(Int(window.usedPercent.rounded()))%")
                    .font(.callout.monospacedDigit()).frame(width: 38, alignment: .trailing)
                Text(Format.duration(window.resetsAt.timeIntervalSince(now)))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    .frame(width: 84, alignment: .trailing)
                    .help(L("Resets in \(Format.duration(window.resetsAt.timeIntervalSince(now)))",
                             "Сброс через \(Format.duration(window.resetsAt.timeIntervalSince(now)))"))
            } else {
                Text(L("no data", "нет данных")).font(.callout).foregroundStyle(.secondary)
                Spacer()
            }
        }
    }
}

private struct SessionsSection: View {
    let model: StatusModel

    var body: some View {
        let list = model.sessions
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("Sessions", "Сессии")).font(.headline)
                Spacer()
                if list.waitingCount > 0 {
                    let count = list.waitingCount
                    Text(L("\(count) waiting", "\(count) \(Format.ru(count, "ждёт", "ждут", "ждут")) ответа"))
                        .font(.callout.weight(.medium).monospacedDigit())
                }
            }
            if list.rows.isEmpty && list.finished.isEmpty {
                Text(emptyText).font(.callout).foregroundStyle(.secondary)
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(list.rows) { row($0) }
                            if !list.finished.isEmpty {
                                Button {
                                    model.showFinished.toggle()
                                    model.onResize?()
                                } label: {
                                    Label(L("Finished · \(list.finished.count)", "Завершённые · \(list.finished.count)"),
                                          systemImage: model.showFinished ? "chevron.down" : "chevron.right")
                                }
                                .buttonStyle(.plain)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                if model.showFinished {
                                    ForEach(list.finished) { row($0) }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .onAppear {
                        if let id = model.expandedID { reader.scrollTo(id, anchor: .top) }
                    }
                }
                .id(model.opening)
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: 320)
            }
        }
    }

    private func row(_ entry: SessionList.Row) -> some View {
        SessionRow(entry: entry, model: model).id(entry.id)
    }
}

private extension SessionsSection {
    var emptyText: String {
        let claude = model.hooksConnected ? "Claude Code" : nil
        let codex = model.codexEnabled ? "Codex" : nil
        switch (claude, codex) {
        case (nil, nil): return L("Connect the cube to Claude Code from the menu bar", "Подключите кубика к Claude Code в меню-баре")
        case (nil, _): return L("No Codex sessions right now. Claude Code can be connected from the menu bar",
                                "Сейчас нет сессий Codex. Claude Code можно подключить в меню-баре")
        default:
            let names = [claude, codex].compactMap { $0 }
            return L("No \(names.joined(separator: " or ")) sessions right now",
                     "Сейчас нет сессий " + names.joined(separator: " и "))
        }
    }
}

private struct SessionRow: View {
    let entry: SessionList.Row
    let model: StatusModel
    private var session: AgentSession { entry.session }
    private var now: Date { model.now }
    private var codex: Bool { entry.source == .codex }
    private var expanded: Bool { model.expandedID == entry.id }
    private var waiting: Bool { session.status == .waiting }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                model.expandedID = expanded ? nil : entry.id
                model.onResize?()
            } label: {
                HStack(spacing: 8) {
                    Circle().fill(color).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text(verbatim: PermissionPrompt.visible(session.project ?? entry.shortID ?? session.id))
                                .font(.callout.weight(.semibold)).truncationMode(.middle)
                            Text(status).font(.callout).foregroundStyle(waiting ? .primary : .secondary)
                                .layoutPriority(1)
                            Spacer(minLength: 0)
                            if let since = timerStart {
                                Text(Format.clock(now.timeIntervalSince(since)))
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                            }
                        }
                        HStack(spacing: 5) {
                            Text(verbatim: context).truncationMode(.middle)
                            if let id = entry.shortID, session.project != nil {
                                Text(verbatim: "· " + id).monospaced().layoutPriority(1)
                            }
                        }
                        .font(.caption).foregroundStyle(.secondary)
                    }
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.semibold)).foregroundStyle(.secondary).frame(width: 10)
                }
                .lineLimit(1)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(expanded ? L("Collapse details", "Свернуть подробности") : L("Show session details", "Показать подробности сессии"))

            if let activity {
                activity.font(.caption).lineLimit(expanded ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true).padding(.leading, 16)
            }
            if waiting || expanded {
                SessionActions(target: entry.target, showCopy: expanded) { model.onActivated?() }
                    .padding(.leading, 16)
            }
            if expanded {
                VStack(alignment: .leading, spacing: 3) {
                    if let meta { Text(meta) }
                    if let turn { Text(turn) }
                    if let path = entry.target.path {
                        Text(verbatim: PermissionPrompt.visible(path)).textSelection(.enabled).fontDesign(.monospaced)
                    }
                    Text(verbatim: "ID · " + PermissionPrompt.visible(session.id)).textSelection(.enabled).fontDesign(.monospaced)
                }
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true).padding(.leading, 16)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, waiting || expanded ? 9 : 3)
        .background {
            if waiting || expanded {
                RoundedRectangle(cornerRadius: 8).fill(waiting ? color.opacity(0.10) : Color.primary.opacity(0.04))
            }
        }
    }

    private var context: String {
        let host = SessionNavigation.name(entry.target.host)
        let agent = codex ? "Codex" : "Claude Code"
        return [agent, host, entry.shortPath.map(PermissionPrompt.visible)].compactMap { $0 }.joined(separator: " · ")
    }

    private var color: Color {
        switch session.status {
        case .working: Color(red: 0.11, green: 0.62, blue: 0.46)
        case .waiting: Color(red: 0.94, green: 0.62, blue: 0.15)
        case .failed: Color(red: 0.89, green: 0.29, blue: 0.29)
        case .idle: Color.secondary.opacity(0.5)
        }
    }

    private var status: String {
        switch session.status {
        case .working: return L("Working", "Работает")
        case .waiting where session.waitingFor == .permission: return L("Needs permission", "Ждёт разрешения")
        case .waiting: return L("Needs an answer", "Ждёт ответа")
        case .failed: return L("Error", "Ошибка")
        case .idle:
            guard let finished = session.finishedAt else { return L("Idle", "Простаивает") }
            let ago = Format.ago(finished, now: now)
            return L("Done \(ago)", "Готово \(ago)")
        }
    }

    private var activity: Text? {
        switch session.status {
        case .working where !codex:
            return session.step.map(Format.step) ?? Text(L("Thinking", "Думает"))
        case .waiting where session.waitingFor == .permission:
            if let object = session.step?.object { return Format.code(object) }
            if let step = session.step { return Format.step(step) }
            return session.currentTool.map { Text(verbatim: PermissionView.toolName($0)) }
        default: return nil
        }
    }

    /// The step's (or the wait's) own clock.
    private var timerStart: Date? {
        switch session.status {
        case .working: codex ? session.workingSince : session.stepSince
        case .waiting: session.waitingSince
        default: nil
        }
    }

    /// The whole turn: how long and how many steps.
    private var turn: String? {
        if session.status == .idle, let took = session.lastTurn {
            return L("Took \(Format.duration(took))", "Работал \(Format.duration(took))")
        }
        guard !codex, waiting || session.status == .working, let start = session.turnStartedAt else { return nil }
        let long = Format.duration(now.timeIntervalSince(start))
        let time = session.status == .working ? L("working \(long)", "работает \(long)") : L("worked \(long)", "работал \(long)")
        return session.steps > 0 ? time + " · " + Format.steps(session.steps) : time
    }

    private var meta: String? {
        let parts = [AgentSession.shortModel(session.model),
                     session.contextPercent.map { "ctx \(Int($0.rounded()))%" },
                     session.subagents.isEmpty ? nil : L("+\(session.subagents.count) sub.", "+\(session.subagents.count) саб.")]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

@MainActor
enum Format {
    static func ago(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        return seconds < 60 ? L("just now", "только что") : L("\(duration(seconds)) ago", "\(duration(seconds)) назад")
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds / 60))
        if minutes < 1 { return L("<1 min", "<1 мин") }
        if minutes < 60 { return L("\(minutes) min", "\(minutes) мин") }
        let hours = minutes / 60
        if hours < 24 {
            return minutes % 60 == 0 ? L("\(hours) h", "\(hours) ч") : L("\(hours) h \(minutes % 60) min", "\(hours) ч \(minutes % 60) мин")
        }
        return L("\(hours / 24) d \(hours % 24) h", "\(hours / 24) д \(hours % 24) ч")
    }

    /// "mcp__terminal__run_in_terminal" -> "run_in_terminal".
    /// m:ss, or h:mm:ss past an hour.
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        return s < 3600 ? String(format: "%d:%02d", s / 60, s % 60) : String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }

    static func steps(_ n: Int) -> String {
        L(n == 1 ? "1 step" : "\(n) steps", "\(n) \(ru(n, "шаг", "шага", "шагов"))")
    }

    /// The Russian word for `n`: 1 (and 21, 31…), 2–4 (and 22–24…), or the rest (with 11–14).
    static func ru(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        if n % 10 == 1 && n % 100 != 11 { return one }
        return (2...4).contains(n % 10) && !(12...14).contains(n % 100) ? few : many
    }

    static func code(_ text: String) -> Text {
        Text(text).font(.caption.monospaced())
    }

    /// "Runs `npm test`", "Edits `App.swift`", "terminal: run_in_terminal".
    static func step(_ step: AgentStep) -> Text {
        let verb: String = switch step.action {
        case .run: L("Runs", "Выполняет")
        case .read: L("Reads", "Читает")
        case .edit: L("Edits", "Правит")
        case .write: L("Writes", "Пишет")
        case .search: L("Searches", "Ищет")
        case .findFiles: L("Finds files", "Ищет файлы")
        case .fetch: L("Opens", "Открывает")
        case .webSearch: L("Searches the web", "Ищет в сети")
        case .subagent: L("Subagent", "Сабагент")
        case .tool(let name): PermissionView.toolName(name)
        }
        guard let object = step.object else { return Text(verb) }
        let separator = step.action == .subagent ? ": " : " "
        return Text("\(verb)\(separator)\(code(object))")
    }
}

/// Borderless windows can't become key unless told; only cards with a text field ask for it.
final class CardWindow: NSPanel {
    var acceptsKey = false
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { acceptsKey }
    override var canBecomeMain: Bool { false }

    /// Esc, wherever focus is inside the card (even with the text field disabled while streaming).
    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// The status card: limits and sessions.
typealias StatusPanel = CardPanel<StatusPanelView>

extension CardPanel where Content == StatusPanelView {
    convenience init(model: StatusModel) {
        self.init(content: StatusPanelView(model: model))
        onShow = { [weak self] in
            model.now = Date()
            model.expandedID = model.revealOnOpen
            model.showFinished = model.sessions.finished.contains { $0.id == model.revealOnOpen }
            model.revealOnOpen = nil
            model.opening += 1
            if let screen = self?.anchor?.window?.screen ?? NSScreen.main {
                model.maxHeight = screen.visibleFrame.height - 16
            }
        }
        model.onActivated = { [weak self] in self?.close() }
        model.onResize = { [weak self] in
            DispatchQueue.main.async { self?.refit() }
        }
        onTick = { model.now = Date() }
        // The step timers count seconds.
        tickInterval = 1
    }
}
