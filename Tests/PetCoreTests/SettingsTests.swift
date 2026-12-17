import Foundation
import Testing
@testable import PetCore

struct SettingsTests {
    private func decode(_ source: String) throws -> PetConfig {
        try JSONDecoder().decode(PetConfig.self, from: Data(source.utf8))
    }

    @Test func oldPreferencesSurviveASettingsRoundTrip() throws {
        let config = try decode("""
        {"origin":{"x":-325,"y":211},"scale":5,"isHome":true,"homeDisplay":42,
         "onboarded":true,"uiLanguage":"ru","approveFromPet":false,"figure":"clip",
         "accessory":"scarf","skin":"mint","watchCodex":false,"listening":true}
        """)
        #expect(config.origin == PetPoint(x: -325, y: 211))
        #expect(config.onboarded && config.isHome && config.homeDisplay == 42)
        #expect(config.scale == 5 && config.uiLanguage == "ru")
        #expect(!config.approveFromPet && !config.watchCodex && config.listening)
        #expect(config.activeSkin == "mint" && config.accessory == "scarf")
        #expect(config.animationPace == .normal && !config.simplifySmall && !config.repeatAlerts)
        #expect(config.meterSource == .claude && !config.automaticClaudeChecks)
        #expect(config.sessionPaths == .duplicates)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = ConfigStore(url: file)
        try store.save(config)
        #expect(store.load() == config)
    }

    @Test func corruptNewFieldsDoNotWipeTheRestOfTheConfig() throws {
        let config = try decode("""
        {"onboarded":true,"scale":3,"sessionPaths":false,"meterSource":"unknown","animationPace":4,
         "automaticClaudeChecks":"yes","simplifySmall":[],"repeatAlerts":2,"clipSkin":42}
        """)
        #expect(config.onboarded && config.scale == 3)
        #expect(config.animationPace == .normal && !config.simplifySmall && !config.repeatAlerts)
        #expect(config.sessionPaths == .duplicates && config.meterSource == .claude)
        #expect(!config.automaticClaudeChecks && config.clipSkin == nil)
    }

    @Test func separatePaperclipColorAndNewChoicesPersist() throws {
        var config = PetConfig()
        config.skin = "night"
        config.accessory = "glasses"
        config.figure = "clip"
        #expect(config.activeSkin == "night")
        config.clipSkin = "peach"
        config.animationPace = .calm
        config.simplifySmall = true
        config.repeatAlerts = true
        config.sessionPaths = .onDemand
        config.automaticClaudeChecks = true
        config.meterSource = .codex
        let saved = try JSONEncoder().encode(config)
        var again = try JSONDecoder().decode(PetConfig.self, from: saved)
        #expect(again == config)
        #expect(again.activeSkin == "peach")
        again.figure = "cube"
        #expect(again.activeSkin == "night" && again.accessory == "glasses")
    }

    @Test func onlyAnExplicitRefreshCanCallHaikuInManualMode() {
        let policy = ProbePolicy()
        let now = Date()
        for reason in [ProbePolicy.Reason.launch, .panel, .busy] {
            #expect(!policy.allows(reason, now: now, limitsObservedAt: nil, automatic: false))
            #expect(policy.allows(reason, now: now, limitsObservedAt: nil, automatic: true))
        }
        #expect(policy.allows(.manual, now: now, limitsObservedAt: now, automatic: false))
        var busy = policy
        busy.started(at: now)
        #expect(!busy.allows(.manual, now: now, limitsObservedAt: nil, automatic: false))
        busy.finished(success: true)
        #expect(!busy.allows(.manual, now: now, limitsObservedAt: nil, automatic: false))
    }

    @Test func meterNeverShowsAnUnselectedService() {
        let a = UsageLimits(fiveHour: LimitWindow(usedPercent: 12, resetsAt: .distantFuture), sevenDay: nil, observedAt: Date())
        let b = UsageLimits(fiveHour: LimitWindow(usedPercent: 82, resetsAt: .distantFuture), sevenDay: nil, observedAt: Date())
        #expect(MeterSource.claude.limits(claude: a, codex: b) == a)
        #expect(MeterSource.codex.limits(claude: a, codex: b) == b)
        #expect(MeterSource.codex.limits(claude: a, codex: nil) == nil)
        #expect(MeterSource.off.limits(claude: a, codex: b) == nil)
    }

    @Test func animationRateRespectsAccessibilityAndOneShots() {
        #expect(AnimationPace.calm.rate(for: .idle, reduceMotion: false) < 1)
        #expect(AnimationPace.normal.rate(for: .sleep, reduceMotion: false) == 1)
        #expect(AnimationPace.lively.rate(for: .working, reduceMotion: false) > 1)
        #expect(AnimationPace.lively.rate(for: .working, reduceMotion: true) == 1)
        #expect(AnimationPace.lively.rate(for: .drop, reduceMotion: false) == 1)
    }

    @Test func shorterLabelsStillDistinguishDuplicates() {
        let now = Date()
        func record(_ id: String, _ path: String) -> AgentSession {
            var s = AgentSession(id: id, firstSeenAt: now, lastEventAt: now)
            s.cwd = path
            return s
        }
        let a = record("first", "/work/app")
        let b = record("second", "/lab/app")
        let c = record("third", "/home/docs")
        func list(_ mode: SessionPaths) -> [SessionList.Row] {
            SessionList(claude: [a, c], codex: [b], now: now, paths: mode).rows
        }
        #expect(list(.always).allSatisfy { $0.shortPath != nil })
        let rows = list(.duplicates)
        #expect(Set(rows.compactMap(\.shortPath)) == ["work/app", "lab/app"])
        #expect(rows.allSatisfy { $0.shortID == nil })
        let privateRows = list(.onDemand)
        #expect(privateRows.allSatisfy { $0.shortPath == nil })
        #expect(Set(privateRows.compactMap(\.shortID)) == ["first", "second"])
        #expect(privateRows.first(where: { $0.session.id == "second" })?.target.path == "/lab/app")
    }
}
