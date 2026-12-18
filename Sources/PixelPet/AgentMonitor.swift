import AppKit
import PetCore
import PetIntegrations

/// Listens for Claude Code hook events and Codex session files, and drives the pet's mood and agent stacks
/// (Claude Code on the right, Codex on the left).
@MainActor
final class AgentMonitor {
    static var socketPath: String {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".pixelpet/pet.sock").path
    }

    /// Rows of body interior the 5-hour limit can drain.
    static let drainInterior = 12

    private let pet: PetController
    private let hooks: HookInstaller
    let status = StatusModel()
    private var registry = SessionRegistry()
    private var lastLaunch = Date.distantPast
    static let launchCooldown: TimeInterval = 60
    private var limits: UsageLimits?
    private var probePolicy = ProbePolicy()
    private var launchProbe: Task<Void, Never>?
    private var server: EventServer?
    private var consumer: Task<Void, Never>?
    private var refreshTimer: Timer?
    /// Codex reports interrupts itself, so quiet turns (a long build) stay "working".
    private var codexRegistry = SessionRegistry(silentWorkTimeout: nil)
    /// Bumped whenever Codex watching starts or stops, so batches from an old watcher are dropped.
    private var codexGeneration = 0
    private var codexLimits: UsageLimits?
    private var codexProbePolicy = ProbePolicy()
    private var codexWatcher: CodexWatcher?
    /// How long the agents have been at it across turns, for the desk props.
    private var workSession = WorkSession()
    /// For noticing changes between refreshes: subagents coming and going, the 5-hour window resetting.
    private var subagentMoments = SubagentMoments()
    private var lastFiveHour: LimitWindow?
    var onChange: ((_ active: Int, _ limits: UsageLimits?, _ codexLimits: UsageLimits?) -> Void)?
    /// A permission request whose hook waits for an answer on the open connection.
    var onPermission: ((Data, HookReply) -> Void)?
    /// A session ended: its waiting requests can't be answered any more.
    var onSessionEnd: ((String) -> Void)?
    /// Each session's last `PreToolUse`: a permission request that follows is about that call.
    private var lastToolUse: [String: (tool: String, id: String)] = [:]
    /// Sessions waiting for a permission, watched in their transcripts: an answer in Claude Code reaches no
    /// hook (a denial that stops the turn least of all), but the call's result is written there at once.
    private var permissionTails: [String: TranscriptTail] = [:]
    /// A request was answered where the session runs; takes the session id.
    var onPermissionAnswered: ((String) -> Void)?
    /// A session's notification should be posted or cleared: its key ("claude-…" / "codex-…"), the session
    /// as it is now (nil when gone), what to do, and whether it's a Codex session.
    var onNotice: ((_ key: String, _ session: AgentSession?, _ action: NoticePlan.Action, _ codex: Bool) -> Void)?
    /// Sessions whose notification may still be up, so a session dropped by `prune` gets its cleared too.
    private var noticed: Set<String> = []
    /// Day sums for the weekly recap.
    var stats: StatsKeeper?
    /// Esc stops a turn without a hook: quiet sessions get their transcript checked for the interrupt line.
    private var interruptCheck: Timer?
    /// Transcript size at the last check, so an unchanged file isn't read again.
    private var checkedSizes: [String: UInt64] = [:]
    /// Sessions whose transcript is being read right now.
    private var checking: Set<String> = []
    static let interruptQuiet: TimeInterval = 4

    /// One hook connection: the payload, and the way back for a hook that waits.
    private struct Incoming: @unchecked Sendable {
        let data: Data
        let reply: HookReply?
    }

    init(pet: PetController, hooks: HookInstaller) {
        self.pet = pet
        self.hooks = hooks
        status.onRefreshLimits = { [weak self] in
            self?.probeLimits(.manual)
            self?.probeCodexLimits(.manual)
        }
        limits = pet.config.lastLimits
        codexLimits = pet.config.lastCodexLimits
    }

    func start() {
        let interruptCheck = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkInterrupts() }
        }
        interruptCheck.tolerance = 1
        RunLoop.main.add(interruptCheck, forMode: .common)
        self.interruptCheck = interruptCheck
        let path = Self.socketPath
        // One stream, one consumer: hook events reach the state machine in the order they arrived.
        let (events, continuation) = AsyncStream.makeStream(of: Incoming.self, bufferingPolicy: .bufferingNewest(1000))
        consumer = Task { @MainActor [weak self] in
            for await incoming in events {
                guard let self else {
                    incoming.reply?.send(nil)
                    continue
                }
                if let reply = incoming.reply {
                    if let onPermission { onPermission(incoming.data, reply) } else { reply.send(nil) }
                }
                receive(incoming.data)
            }
        }
        do {
            let dir = (path as NSString).deletingLastPathComponent
            try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            // Also tighten a folder left by an older build; only this user should reach the socket.
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir)
            let server = EventServer(path: path) { data, reply in continuation.yield(Incoming(data: data, reply: reply)) }
            try server.start()
            self.server = server
        } catch {
            NSLog("PixelPet: event server failed to start: \(String(describing: error))")
        }
        setWatchingCodex(pet.config.watchCodex)
        refresh()
        // Learn the limits shortly after launch, once things settle (skipped if the remembered ones are fresh).
        launchProbe = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.probeLimits(.launch)
            self?.probeCodexLimits(.launch)
        }
    }

    /// Settings toggle: follow Codex sessions or forget them.
    func setWatchingCodex(_ on: Bool) {
        guard on != (codexWatcher != nil) else { return }
        codexGeneration += 1
        let generation = codexGeneration
        if on {
            let watcher = CodexWatcher { [weak self] batch in
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.receive(batch, generation: generation) } }
            }
            watcher.start()
            codexWatcher = watcher
        } else {
            codexWatcher?.stop()
            codexWatcher = nil
            codexRegistry = SessionRegistry(silentWorkTimeout: nil)
        }
        refresh()
    }

    func stop() {
        interruptCheck?.invalidate()
        interruptCheck = nil
        permissionTails.values.forEach { $0.stop() }
        permissionTails.removeAll()
        codexWatcher?.stop()
        codexWatcher = nil
        server?.stop()
        server = nil
        consumer?.cancel()
        consumer = nil
        launchProbe?.cancel()
        launchProbe = nil
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    var sessions: [AgentSession] { registry.ordered }

    private func watchTranscript(for data: Data, session: String) {
        permissionTails.removeValue(forKey: session)?.stop()
        guard let prompt = PermissionPrompt.parse(data), let path = prompt.transcriptPath,
              let useID = prompt.toolUseID ?? lastToolUse[session].flatMap({ $0.tool == prompt.tool ? $0.id : nil })
        else { return }
        var answered = false
        permissionTails[session] = TranscriptTail(path: path) { [weak self] line in
            guard let self, let signal = PermissionPrompt.transcriptSignal(line, toolUseID: useID) else { return }
            if !answered {
                answered = true
                onPermissionAnswered?(session)
            }
            switch signal {
            // Keep watching: a denial's "interrupted" line follows its result.
            case .answered: apply(AgentEvent(sessionID: session, cwd: nil, kind: .permissionSettled))
            case .stopped: permissionSettled(session, stopped: true)
            }
        }
    }

    /// A finished turn and an answered wait, for the weekly recap.
    private func count(before: AgentSession?, after: AgentSession?, codex: Bool, at now: Date) {
        guard let stats else { return }
        if let after, let done = after.finishedAt, done != before?.finishedAt {
            let project = after.project ?? "-"
            stats.record { $0.recordTurn(project: project, agent: codex ? .codex : .claude, active: after.lastWork,
                                         steps: after.lastSteps, at: now) }
        }
        if let before, before.status == .waiting, after?.status != .waiting, let since = before.waitingSince {
            stats.record { $0.recordWait(now.timeIntervalSince(since), at: now) }
        }
    }

    /// Sessions that look busy but have gone quiet: when the transcript grew and its last exchange is
    /// "[Request interrupted by user]", the turn is over. The file is read off the main thread.
    private func checkInterrupts() {
        let now = Date()
        for s in registry.ordered where s.status == .working || s.status == .waiting {
            guard now.timeIntervalSince(s.lastEventAt) >= Self.interruptQuiet, let path = s.transcriptPath,
                  !checking.contains(s.id) else { continue }
            checking.insert(s.id)
            let (id, previous, seen) = (s.id, checkedSizes[s.id], s.lastEventAt)
            Task.detached(priority: .utility) { [weak self] in
                let size = TranscriptTail.size(path)
                let grew = size != nil && size != previous
                let interrupted = grew && PermissionPrompt.endsInterrupted(TranscriptTail.lastLines(path))
                await self?.finishInterruptCheck(id, size: size, interrupted: interrupted, seen: seen)
            }
        }
        checkedSizes = checkedSizes.filter { registry.sessions[$0.key] != nil }
    }

    private func finishInterruptCheck(_ id: String, size: UInt64?, interrupted: Bool, seen: Date) {
        checking.remove(id)
        checkedSizes[id] = interrupted ? nil : size
        // Something happened meanwhile (a new prompt, a tool): that's newer than what the file said.
        guard interrupted, let s = registry.sessions[id], s.lastEventAt == seen,
              s.status == .working || s.status == .waiting else { return }
        permissionSettled(id, stopped: true)
    }

    /// A request was answered where the session runs; `stopped` when that also ended the turn.
    func permissionSettled(_ sessionID: String, stopped: Bool = false) {
        permissionTails.removeValue(forKey: sessionID)?.stop()
        apply(AgentEvent(sessionID: sessionID, cwd: nil, kind: stopped ? .interrupted : .permissionSettled))
    }

    private func apply(_ event: AgentEvent) {
        if pet.config.logEvents { EventLog.append(event.logLine) }
        let before = registry.sessions[event.sessionID]
        let reaction = registry.apply(event, at: Date())
        notice(event.sessionID, before: before, reaction: reaction, codex: false)
        refresh()
    }

    private func notice(_ id: String, before: AgentSession?, reaction: AgentReaction?, codex: Bool, posting: Bool = true,
                        at now: Date = Date()) {
        let after = (codex ? codexRegistry : registry).sessions[id]
        // Catch-up lines (Codex files read late) were counted when they happened, or are too old to matter.
        if posting { count(before: before, after: after, codex: codex, at: now) }
        guard let action = NoticePlan.action(before: before, after: after, reaction: reaction) else { return }
        if case .post = action, !posting { return }
        let key = (codex ? "codex-" : "claude-") + id
        if case .post = action { noticed.insert(key) } else { noticed.remove(key) }
        onNotice?(key, after ?? before, action, codex)
    }

    private func receive(_ data: Data) {
        let now = Date()
        var celebration: PetState?
        switch Inbound.parse(data, at: now) {
        case .hook(let event):
            switch event.kind {
            case .permissionRequested: watchTranscript(for: data, session: event.sessionID)
            case .notification: break
            default: permissionTails.removeValue(forKey: event.sessionID)?.stop()
            }
            switch event.kind {
            case .sessionEnded:
                lastToolUse[event.sessionID] = nil
                onSessionEnd?(event.sessionID)
            case .toolStarted(let name, let useID?): lastToolUse[event.sessionID] = (name, useID)
            default: break
            }
            if pet.config.logEvents { EventLog.append(event.logLine) }
            // A successful `git push`: a rocket, at most once a minute.
            if event.pushed, now.timeIntervalSince(lastLaunch) >= Self.launchCooldown, pet.moment(.launch) {
                lastLaunch = now
            }
            let before = registry.sessions[event.sessionID]
            let reaction = registry.apply(event, at: now)
            notice(event.sessionID, before: before, reaction: reaction, codex: false)
            if let shot = reaction?.celebration { celebration = shot }
            if reaction == .compacted { pet.moment(.compact) }
        case .statusline(let snapshot):
            if pet.config.logEvents { EventLog.append(snapshot.logLine) }
            registry.apply(snapshot, at: now)
            if let observed = snapshot.limits { merge(observed) }
        case nil:
            return
        }
        refresh(celebration: celebration)
    }

    /// Codex lines, in the order they were written. Catch-up batches update the picture without reactions.
    private func receive(_ batch: CodexWatcher.Batch, generation: Int) {
        guard codexWatcher != nil, generation == codexGeneration else { return }
        let now = Date()
        var celebration: PetState?
        for output in batch.outputs {
            switch output {
            case .event(let event, let at):
                // "Still working" comes with nearly every line; it would flood the log.
                if pet.config.logEvents, event.kind != .stillWorking { EventLog.append("codex " + event.logLine) }
                let before = codexRegistry.sessions[event.sessionID]
                let reaction = codexRegistry.apply(event, at: at)
                // Only what just happened earns a reaction (or a notification), not turns found in a file read late.
                let live = !batch.isReplay && CodexRollout.isLive(at, now: now)
                notice(event.sessionID, before: before, reaction: reaction, codex: true, posting: live, at: at)
                guard live else { continue }
                if let shot = reaction?.celebration { celebration = shot }
                if reaction == .compacted { pet.moment(.compact) }
            case .limits(let observed):
                mergeCodex(observed)
            }
        }
        refresh(noticing: !batch.isReplay, celebration: celebration)
    }

    private func mergeCodex(_ observed: UsageLimits) {
        codexLimits = codexLimits.map { $0.merged(with: observed) } ?? observed
        pet.rememberCodexLimits(codexLimits)
    }

    /// Codex limits from a short `codex app-server` call: no model request, so it costs nothing.
    func probeCodexLimits(_ reason: ProbePolicy.Reason) {
        let now = Date()
        guard codexWatcher != nil,
              codexProbePolicy.allows(reason, now: now, limitsObservedAt: codexLimits?.observedAt) else { return }
        codexProbePolicy.started(at: now)
        guard let codex = CodexLocator.find() else {
            codexProbePolicy.finished(success: false)
            return
        }
        Task { @MainActor [weak self] in
            let observed = await CodexLimitsProbe.run(codex: codex)
            guard let self else { return }
            codexProbePolicy.finished(success: observed != nil)
            // Codex may have been switched off meanwhile.
            if let observed, codexWatcher != nil { mergeCodex(observed) }
            refresh()
        }
    }

    /// Subagents starting (copies pop out) or all finished (they come back), and the 5-hour window
    /// resetting after real use (the pet fills back up).
    private func noticeMoments(sessions: [AgentSession], fiveHour: LimitWindow?, now: Date) {
        if let moment = subagentMoments.update(count: PetBrain.subagentCount(sessions), now: now) { pet.moment(moment) }
        if UsageLimits.refilled(before: lastFiveHour, after: fiveHour) { pet.moment(.refill) }
    }

    /// Limits seen elsewhere (e.g. a Claude translation run).
    func absorb(_ observed: UsageLimits) {
        merge(observed)
        refresh()
    }

    private func merge(_ observed: UsageLimits) {
        limits = limits.map { $0.merged(with: observed) } ?? observed
        if let window = limits?.current(at: Date()).fiveHour {
            stats?.record { $0.recordLimit(window, at: Date()) }
        }
        pet.rememberLimits(limits)
    }

    /// Runs the cheap `claude -p` probe for fresh limits when the policy allows it (one at a time,
    /// cooldown after success, growing backoff after failures).
    func probeLimits(_ reason: ProbePolicy.Reason) {
        let now = Date()
        guard probePolicy.allows(reason, now: now, limitsObservedAt: limits?.observedAt,
                                 automatic: pet.config.automaticClaudeChecks) else { return }
        probePolicy.started(at: now)
        guard let claude = ClaudeLocator.find() else {
            probePolicy.finished(success: false)
            return
        }
        status.isProbing = true
        Task { @MainActor [weak self] in
            let observed = await LimitsProbe.run(claude: claude)
            guard let self else { return }
            probePolicy.finished(success: observed != nil)
            status.isProbing = false
            if let observed { merge(observed) }
            refresh()
        }
    }

    func preferencesChanged() {
        refresh(noticing: false)
    }

    /// `noticing: false` for catch-up: blocks may change, but the pet doesn't look over at history.
    private func refresh(noticing: Bool = true, celebration: PetState? = nil) {
        let now = Date()
        registry.prune(now: now)
        codexRegistry.prune(now: now)
        let sessions = registry.ordered
        let codex = codexRegistry.ordered
        let present = Set(sessions.map { "claude-" + $0.id } + codex.map { "codex-" + $0.id })
        for key in noticed.subtracting(present) {
            noticed.remove(key)
            onNotice?(key, nil, .clear, key.hasPrefix("codex-"))
        }
        let current = limits?.current(at: now)
        // Changing the meter never changes either service's readings in the card or the menu.
        let meter = pet.config.meterSource.limits(claude: current, codex: codexWatcher == nil ? nil : codexLimits?.current(at: now))
        pet.setMood(PetBrain.baseState(for: sessions + codex, limits: meter, now: now))
        // Resolve both registries first. A wait or error in this same batch owns the pose.
        if let celebration {
            let shown = pet.react(celebration)
            if shown && celebration == .flip { pet.maybeHookahBreak() }
        }
        pet.setAgents(PetBrain.cubes(for: sessions, now: now), codex: PetBrain.cubes(for: codex, now: now),
                      noticing: noticing)
        pet.setDrain(meter?.drainRows(interior: Self.drainInterior) ?? 0)
        // Desk props grow over the whole stretch of work, across turns and short pauses.
        workSession.update(working: (sessions + codex).contains { $0.status == .working }, now: now)
        pet.setWorkStage(WorkStage.stage(worked: workSession.worked(now: now)))
        pet.setTool(ToolKind.current(in: sessions))
        pet.setWaitingSince((sessions + codex).filter { $0.status == .waiting }.compactMap(\.waitingSince).min())
        let active = PetBrain.activeCount(sessions + codex)
        onChange?(active, current, codexWatcher == nil ? nil : codexLimits?.current(at: now))
        status.sessions = SessionList(claude: sessions, codex: codex, now: now, paths: pet.config.sessionPaths)
        status.limits = limits
        if noticing {
            noticeMoments(sessions: sessions + codex, fiveHour: meter?.fiveHour, now: now)
        } else {
            subagentMoments.prime(count: PetBrain.subagentCount(sessions + codex))
        }
        lastFiveHour = meter?.fiveHour
        status.codexLimits = codexLimits
        status.codexEnabled = codexWatcher != nil
        status.hooksConnected = hooks.isInstalled
        status.now = now
        if noticing, PetBrain.activeCount(sessions) > 0 { probeLimits(.busy) }
        scheduleRefresh(sessions + codex, now, extra: workSession.nextChange(now: now))
    }

    /// Called when the panel opens: refresh the picture, and the limits if they're older than a few minutes.
    func panelWillShow() {
        refresh()
        probeLimits(.panel)
        probeCodexLimits(.panel)
    }

    /// Wakes up only when something changes without an event: a flash or error window ends,
    /// an interrupted session settles, or a session goes stale.
    private func scheduleRefresh(_ sessions: [AgentSession], _ now: Date, extra: Date? = nil) {
        refreshTimer?.invalidate()
        refreshTimer = nil
        let visual = [PetBrain.nextChange(for: sessions, now: now), extra].compactMap { $0 }.min()
        let resets = limits?.nextReset(after: now)
        let codexResets = codexLimits?.nextReset(after: now)
        let housekeeping = [registry.nextExpiry(), codexRegistry.nextExpiry(), resets, codexResets].compactMap { $0 }.min().map { max($0, now.addingTimeInterval(1)) }
        guard let next = [visual, housekeeping].compactMap({ $0 }).min() else { return }
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        // Visual changes should land on time; housekeeping can drift a few seconds to save wake-ups.
        timer.tolerance = next == visual ? 0.1 : 5
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }
}

/// Opt-in plain-text log for debugging what the hooks report. Rotates at 1 MB, keeping one old file.
enum EventLog {
    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".pixelpet/events.log")
    }
    static let maxSize = 1 << 20
    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return f
    }()

    static func append(_ line: String) {
        let fm = FileManager.default
        if let size = try? fm.attributesOfItem(atPath: url.path)[.size] as? Int, size > maxSize {
            let old = url.appendingPathExtension("1")
            try? fm.removeItem(at: old)
            try? fm.moveItem(at: url, to: old)
        }
        let data = Data("\(stamp.string(from: Date())) \(line)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url, options: .atomic)
        }
    }
}
