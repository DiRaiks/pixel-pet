import Foundation

public enum SessionPaths: String, Codable, Sendable {
    case duplicates, always, onDemand
}

public enum MeterSource: String, Codable, Sendable {
    case claude, codex, off

    public func limits(claude: UsageLimits?, codex: UsageLimits?) -> UsageLimits? {
        switch self {
        case .claude: claude
        case .codex: codex
        case .off: nil
        }
    }
}

public enum AnimationPace: String, Codable, Sendable {
    case calm, normal, lively

    /// Keep landings, one-shot cues and system accessibility timing in sync with the desktop.
    public func rate(for state: PetState, reduceMotion: Bool) -> Double {
        guard state.loops, !reduceMotion else { return 1 }
        switch self {
        case .calm: return 0.75
        case .normal: return 1
        case .lively: return 1.25
        }
    }
}

public struct PetConfig: Codable, Equatable, Sendable {
    public static let scaleRange = 2...6

    /// Window origin in global screen coordinates; nil until the user moves the pet.
    public var origin: PetPoint?
    /// Preferred desk display and local position. Older settings only have a global origin.
    public var deskPosition: DeskPosition?
    public var scale = 4
    public var isHidden = false
    /// Opt-in debug log of hook events (ids, project and event names) in ~/.pixelpet/events.log.
    public var logEvents = false
    /// Last known limits, so the panel isn't blank right after a restart.
    public var lastLimits: UsageLimits?
    /// Living in the notch or burrow rather than on the desk.
    public var isHome = false
    /// Display (CGDirectDisplayID) of the home; nil means the screen with the menu bar.
    public var homeDisplay: UInt32?
    /// Stay home and only come out for errors.
    public var doNotDisturb = false
    /// Interface language: "en" (default) or "ru".
    public var uiLanguage = "en"
    /// Translation: text in your language goes to `foreignLanguage`, anything else into `nativeLanguage`.
    public var nativeLanguage = "ru"
    public var foreignLanguage = "en"
    /// Listen to the mic (press and hold the cube, ⌃⌥L). Off until turned on in Settings.
    public var listening = false
    /// The language you speak to the cube in; empty means `nativeLanguage`.
    public var speechLanguage = ""
    /// Model for quick questions (⌃⌥K).
    public var askModel = "haiku"
    /// Eyes follow the cursor, glances at newly focused windows, dimming over fullscreen apps.
    public var desktopReactions = true
    /// Doze off after this many minutes without input (0 = never).
    public var sleepAfterMinutes = 10
    /// The welcome window has been seen.
    public var onboarded = false
    /// Look: color skin and an optional accessory (see PetSprites `Skin` / `Accessory`).
    public var skin = "lavender"
    public var accessory = "none"
    /// Remember the scarf separately so switching characters never replaces the cube's hat.
    public var scarfFigures: Set<String> = []
    public var activeAccessory: String { figure == "cube" ? accessory : scarfFigures.contains(figure) ? "scarf" : "none" }
    public var figure = "cube"
    /// Older versions shared a color. Until the first paperclip color choice, keep using that color.
    public var clipSkin: String?
    public var activeSkin: String { figure == "clip" ? clipSkin ?? skin : skin }
    public var animationPace = AnimationPace.normal
    public var repeatAlerts = false
    public var simplifySmall = false
    public var sessionPaths = SessionPaths.duplicates
    public var meterSource = MeterSource.claude
    /// Probing runs a real Haiku request. Never opt someone in when reading an older config.
    public var automaticClaudeChecks = false
    /// Follow Codex sessions (~/.codex/sessions) next to Claude Code's.
    public var watchCodex = true
    /// Answer Claude Code's permission requests from a card by the pet (the hook waits for it).
    public var approveFromPet = true
    /// Show when a hardware key (YubiKey) waits for a touch, read from the system log.
    public var touchHint = true
    /// With the touch hint on, also a system notification while the key waits, whether or not the pet can be
    /// seen; off leaves only the pet's animation.
    public var touchNotification = true
    /// Look for a new version once a day (the signed release build only); off makes no requests at all.
    public var checkUpdates = true
    /// The version that ran last (the downloaded app): a newer one starting greets with the update, however it
    /// was installed (Restart, on quit, automatically).
    public var lastVersion: String?
    /// Silent system notifications for agents while the pet can't be seen, always, or never.
    public var notifications = NotificationMode.whenHidden
    /// Keep day sums for the weekly recap (`~/.pixelpet/stats.json`) and bring the newspaper on Mondays.
    public var weeklyRecap = true
    /// Minutes of work without a break before the mug comes out (`BreakClock.choices`); 0 is off.
    public var breakMinutes = 60
    /// The Monday the newspaper last came out ("yyyy-MM-dd"), so it comes once a week.
    public var recapShownFor: String?
    /// Hookah breaks: now and then as an idle fidget, and sometimes after a big finished task.
    public var hookah = true
    /// React to the Mac: headphones, music, mic or camera in use, heat, low power, the network, a full
    /// battery, screenshots, the system theme and Friday evening.
    public var macReactions = true
    /// Notice what the user does while no agent works: Spaces, typing, the app in front, apps opening and
    /// quitting, USB sticks, displays, the keyboard layout.
    public var activityReactions = true
    /// Get ready for calls from the Mac's calendars (asks for calendar access when turned on).
    public var meetingAlerts = false
    /// Last known Codex limits, like `lastLimits` for Claude.
    public var lastCodexLimits: UsageLimits?

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        origin = try c.decodeIfPresent(PetPoint.self, forKey: .origin)
        deskPosition = try c.decodeIfPresent(DeskPosition.self, forKey: .deskPosition)
        let rawScale = try c.decodeIfPresent(Int.self, forKey: .scale) ?? 4
        scale = min(max(rawScale, Self.scaleRange.lowerBound), Self.scaleRange.upperBound)
        isHidden = try c.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        logEvents = try c.decodeIfPresent(Bool.self, forKey: .logEvents) ?? false
        lastLimits = try? c.decodeIfPresent(UsageLimits.self, forKey: .lastLimits)
        isHome = try c.decodeIfPresent(Bool.self, forKey: .isHome) ?? false
        homeDisplay = try c.decodeIfPresent(UInt32.self, forKey: .homeDisplay)
        doNotDisturb = try c.decodeIfPresent(Bool.self, forKey: .doNotDisturb) ?? false
        uiLanguage = try c.decodeIfPresent(String.self, forKey: .uiLanguage) ?? "en"
        nativeLanguage = try c.decodeIfPresent(String.self, forKey: .nativeLanguage) ?? "ru"
        foreignLanguage = try c.decodeIfPresent(String.self, forKey: .foreignLanguage) ?? "en"
        listening = try c.decodeIfPresent(Bool.self, forKey: .listening) ?? false
        speechLanguage = try c.decodeIfPresent(String.self, forKey: .speechLanguage) ?? ""
        askModel = try c.decodeIfPresent(String.self, forKey: .askModel) ?? "haiku"
        desktopReactions = try c.decodeIfPresent(Bool.self, forKey: .desktopReactions) ?? true
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        skin = try c.decodeIfPresent(String.self, forKey: .skin) ?? "lavender"
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? "none"
        figure = try c.decodeIfPresent(String.self, forKey: .figure) ?? "cube"
        scarfFigures = (try? c.decode(Set<String>.self, forKey: .scarfFigures)) ?? []
        clipSkin = try? c.decode(String.self, forKey: .clipSkin)
        animationPace = (try? c.decode(AnimationPace.self, forKey: .animationPace)) ?? .normal
        repeatAlerts = (try? c.decode(Bool.self, forKey: .repeatAlerts)) ?? false
        simplifySmall = (try? c.decode(Bool.self, forKey: .simplifySmall)) ?? false
        sessionPaths = (try? c.decode(SessionPaths.self, forKey: .sessionPaths)) ?? .duplicates
        meterSource = (try? c.decode(MeterSource.self, forKey: .meterSource)) ?? .claude
        automaticClaudeChecks = (try? c.decode(Bool.self, forKey: .automaticClaudeChecks)) ?? false
        watchCodex = try c.decodeIfPresent(Bool.self, forKey: .watchCodex) ?? true
        approveFromPet = try c.decodeIfPresent(Bool.self, forKey: .approveFromPet) ?? true
        touchHint = try c.decodeIfPresent(Bool.self, forKey: .touchHint) ?? true
        touchNotification = try c.decodeIfPresent(Bool.self, forKey: .touchNotification) ?? true
        lastVersion = try? c.decodeIfPresent(String.self, forKey: .lastVersion)
        checkUpdates = try c.decodeIfPresent(Bool.self, forKey: .checkUpdates) ?? true
        notifications = (try? c.decodeIfPresent(NotificationMode.self, forKey: .notifications)) ?? .whenHidden
        weeklyRecap = try c.decodeIfPresent(Bool.self, forKey: .weeklyRecap) ?? true
        breakMinutes = try c.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? 60
        recapShownFor = try c.decodeIfPresent(String.self, forKey: .recapShownFor)
        hookah = try c.decodeIfPresent(Bool.self, forKey: .hookah) ?? true
        macReactions = try c.decodeIfPresent(Bool.self, forKey: .macReactions) ?? true
        activityReactions = try c.decodeIfPresent(Bool.self, forKey: .activityReactions) ?? true
        meetingAlerts = try c.decodeIfPresent(Bool.self, forKey: .meetingAlerts) ?? false
        lastCodexLimits = try? c.decodeIfPresent(UsageLimits.self, forKey: .lastCodexLimits)
        sleepAfterMinutes = min(max(try c.decodeIfPresent(Int.self, forKey: .sleepAfterMinutes) ?? 10, 0), 24 * 60)
    }
}

/// Reads and writes ~/.pixelpet/config.json. A missing or broken file falls back to defaults.
public struct ConfigStore: Sendable {
    public let url: URL

    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".pixelpet/config.json")
    }

    public init(url: URL = ConfigStore.defaultURL) {
        self.url = url
    }

    public func load() -> PetConfig {
        guard let data = try? Data(contentsOf: url) else { return PetConfig() }
        if let config = try? JSONDecoder().decode(PetConfig.self, from: data) { return config }
        // Keep the unreadable file next to the new one instead of silently overwriting it on the next save.
        let backup = url.appendingPathExtension("bak")
        try? FileManager.default.removeItem(at: backup)
        try? FileManager.default.moveItem(at: url, to: backup)
        return PetConfig()
    }

    public func save(_ config: PetConfig) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(config).write(to: url, options: .atomic)
    }
}

extension PetConfig {
    /// The language to recognize speech in.
    public var spokenLanguage: String { speechLanguage.isEmpty ? nativeLanguage : speechLanguage }
}
