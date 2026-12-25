import Foundation
import Testing
@testable import PetCore

@Suite struct SessionNavigationTests {
    let now = Date(timeIntervalSince1970: 100)
    let request = Data(#"{"session_id":"req-1234","cwd":"/Users/a/work/pet","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"swift test --filter PetBrain"},"pixelpet_app":"dev.zed.Zed"}"#.utf8)

    @Test func aPermissionWithoutPreToolUseStillShowsWhatIsWaiting() throws {
        let event = try #require(AgentEvent.parse(request))
        var registry = SessionRegistry()
        registry.apply(event, at: now)
        let session = try #require(registry.ordered.first)
        #expect(session.waitingFor == .permission)
        #expect(session.step?.object == "swift test --filter PetBrain")
        #expect(session.steps == 0)
        #expect(!event.logLine.contains("swift test"))
        #expect(!event.logLine.contains("/Users/a"))
        registry.apply(AgentEvent(sessionID: session.id, cwd: nil, kind: .permissionSettled), at: now)
        #expect(registry.ordered.first?.step == nil)
    }

    @Test func permissionSettlementClearsTheCommandFromTheRow() throws {
        var registry = SessionRegistry()
        let start = AgentEvent(sessionID: "req-1234", cwd: nil, kind: .toolStarted(name: "Bash", useID: "x"),
                               step: AgentStep(action: .run, object: "old command"))
        registry.apply(start, at: now)
        registry.apply(try #require(AgentEvent.parse(request)), at: now)
        #expect(registry.ordered.first?.steps == 1)
        #expect(registry.ordered.first?.step?.object == "swift test --filter PetBrain")
        registry.apply(AgentEvent(sessionID: "req-1234", cwd: nil, kind: .permissionSettled), at: now)
        #expect(registry.ordered.first?.step == nil)
    }

    private func session(_ id: String, _ path: String?) -> AgentSession {
        var session = AgentSession(id: id, firstSeenAt: now, lastEventAt: now)
        session.cwd = path
        return session
    }

    @Test func shortestDistinctFoldersIncludeFinishedSessionsAndBothSources() {
        var done = session("a", "/Users/a/work/team/pet")
        done.finishedAt = now
        let live = session("b", "/Users/a/lab/team/pet")
        let list = SessionList(claude: [done], codex: [live], now: now)
        #expect(list.rows.first?.shortPath == "lab/team/pet")
        #expect(list.finished.first?.shortPath == "work/team/pet")
        #expect(list.rows.first?.shortID == nil)
        #expect(list.row(id: "claude-a")?.session == done)
        #expect(list.row(id: "codex-b")?.session == live)
        #expect(list.row(id: "unknown") == nil)
    }

    @Test func sameFolderGetsDistinctStableIDsEvenWithSharedPrefixesAndSuffixes() {
        let a = session("same00A123456", "/Users/me/work/pet/")
        let b = session("same00B123456", "/Users/me/work/pet")
        let others = session("c", "/Users/me/lab/pet")
        let list = SessionList(claude: [a, b], codex: [others], now: now)
        #expect(list.rows.compactMap(\.shortPath).sorted() == ["lab/pet", "work/pet", "work/pet"])
        #expect(Set(list.rows.compactMap(\.shortID)).count == 2)
        #expect(list.row(id: "codex-c")?.shortID == nil)
        #expect(list == SessionList(claude: [b, a], codex: [others], now: now))
    }

    @Test func permissionAndStatusShareTheSameDestination() throws {
        let prompt = try #require(PermissionPrompt.parse(request))
        var registry = SessionRegistry()
        registry.apply(try #require(AgentEvent.parse(request)), at: now)
        let row = try #require(SessionList(claude: registry.ordered, codex: [], now: now).rows.first)
        #expect(row.target == prompt.target)
        #expect(row.shortPath == "work/pet")
        #expect(row.target.action(runningBundleID: "dev.zed.Zed", windowCount: 1) == .activate("dev.zed.Zed"))
        #expect(row.target.action(runningBundleID: "com.apple.Terminal", windowCount: 1) == .copyPath("/Users/a/work/pet"))
        #expect(row.target.action(runningBundleID: nil, windowCount: 1) == .copyPath("/Users/a/work/pet"))
    }

    @Test(arguments: ["dev.zed.Zed", "com.apple.Terminal", "com.mitchellh.ghostty"])
    func multipleWindowsNeverGuessTheSession(bundle: String) throws {
        let host = try #require(AgentHost(bundleID: bundle, term: nil))
        let project = SessionTarget(sessionID: "abc", cwd: "/work/pet", host: host)
        let standalone = SessionTarget(sessionID: "abc", cwd: nil, host: host)
        for count in [nil, 0, 2, 4] as [Int?] {
            #expect(project.action(runningBundleID: bundle, windowCount: count) == .copyPath("/work/pet"))
            #expect(standalone.action(runningBundleID: bundle, windowCount: count) == .copyID("abc"))
        }
        #expect(project.action(runningBundleID: bundle, windowCount: 1) == .activate(bundle))
    }

    @Test func aTerminalIsJustAsValidAsAnEditor() throws {
        for (term, bundle) in [("Apple_Terminal", "com.apple.Terminal"), ("iTerm.app", "com.googlecode.iterm2"),
                               ("ghostty", "com.mitchellh.ghostty"), ("zed", "dev.zed.Zed")] {
            let host = try #require(AgentHost(bundleID: nil, term: term))
            let target = SessionTarget(sessionID: "abc", cwd: nil, host: host)
            #expect(target.action(runningBundleID: bundle, windowCount: 1) == .activate(bundle))
            #expect(target.action(runningBundleID: nil, windowCount: 1) == .copyID("abc"))
        }
    }

    @Test func neverGuessAnAppOrResolvePathsAgainstThePetsOwnDirectory() {
        let codex = session("a", "/Users/a/test project")
        let list = SessionList(claude: [session("b", nil), session("c", "relative/path")], codex: [codex], now: now)
        #expect(list.row(id: "codex-a")?.target.action(runningBundleID: "dev.zed.Zed", windowCount: 1) == .copyPath("/Users/a/test project"))
        #expect(list.row(id: "claude-b")?.target.action(runningBundleID: nil, windowCount: 1) == .copyID("b"))
        #expect(list.row(id: "claude-c")?.target.action(runningBundleID: nil, windowCount: 1) == .copyID("c"))
        #expect(list.row(id: "claude-b")?.shortPath == nil)
    }

    @Test func onlyAnAvailablePetCanHoldARequest() {
        for approve in [false, true] {
            for visible in [false, true] {
                for quiet in [false, true] {
                    let holds = PermissionWait.canHold(approveFromPet: approve, visible: visible, doNotDisturb: quiet)
                    #expect(holds == (approve && visible && !quiet))
                }
            }
        }
        #expect(PermissionWait.armDelay == 0.5)
        #expect(PermissionWait.window == 60)
    }

    @Test func persistentRuleDetailsShowEveryRuleAndDestination() throws {
        let rules: [[String: Any]] = [["toolName": "Bash", "ruleContent": "swift *"], ["toolName": "Edit"]]
        let payload: [String: Any] = ["session_id": "s", "hook_event_name": "PermissionRequest", "tool_name": "Bash",
            "permission_suggestions": [["type": "addRules", "rules": rules, "destination": "localSettings", "behavior": "allow"]]]
        let prompt = try #require(PermissionPrompt.parse(JSONSerialization.data(withJSONObject: payload)))
        let details = try #require(prompt.ruleDetails)
        #expect(details == "allow · localSettings\nBash(swift *)\nEdit")
        var mixed = payload
        mixed["permission_suggestions"] = [["type": "addDirectories", "directories": ["/work/app"], "destination": "session"]]
        let other = try #require(PermissionPrompt.parse(JSONSerialization.data(withJSONObject: mixed)))
        #expect(other.ruleDetails?.contains("/work/app") == true)
        #expect(other.ruleDetails?.contains("session") == true)
        #expect(PermissionPrompt.parse(request)?.ruleDetails == nil)
    }

    @Test func aToolResultAlsoClearsAPermissionWithoutPreToolUse() throws {
        var registry = SessionRegistry()
        registry.apply(try #require(AgentEvent.parse(request)), at: now)
        registry.apply(AgentEvent(sessionID: "req-1234", cwd: nil, kind: .toolFinished(name: "Bash", useID: nil)), at: now)
        #expect(registry.ordered.first?.step == nil)
        #expect(registry.ordered.first?.status == .working)
    }

    @Test func shellCommandFromAnMCPRequestUsesTheSameBoundedPreview() throws {
        let data = Data(#"{"session_id":"req","hook_event_name":"PermissionRequest","tool_name":"mcp__terminal__run","tool_input":{"command":"swift test\nsecond line"}}"#.utf8)
        let event = try #require(AgentEvent.parse(data))
        #expect(event.step == AgentStep(action: .run, object: "swift test"))
        #expect(!event.logLine.contains("swift test"))
    }

    @Test func distinctPathsAndMissingPathsNeverCollideInTheSameSource() {
        let list = SessionList(claude: [session("s1", "/"), session("s2", nil), session("s3", nil)], codex: [], now: now)
        #expect(list.row(id: "claude-s1")?.target.action(runningBundleID: nil, windowCount: 1) == .copyPath("/"))
        #expect(list.row(id: "claude-s2")?.shortID == "s2")
        #expect(list.row(id: "claude-s3")?.shortID == "s3")
    }

    @Test(arguments: [true, false]) func existingApprovalPreferenceSurvivesRoundTrip(approve: Bool) throws {
        let old = try JSONSerialization.data(withJSONObject: ["approveFromPet": approve])
        let config = try JSONDecoder().decode(PetConfig.self, from: old)
        let saved = try JSONEncoder().encode(config)
        #expect(try JSONDecoder().decode(PetConfig.self, from: saved).approveFromPet == approve)
    }
}
