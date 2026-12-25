import AppKit
import PetCore
import SwiftUI

/// A host may have quit since the row was drawn. Never launch an app or open a project on its behalf.
@MainActor
enum SessionNavigation {
    // Share a window count across rows in one redraw. Recheck on every activation.
    private static var counts: [pid_t: Int] = [:]
    private static var countedAt = -Double.infinity

    private static func windowCount(for pid: pid_t, refresh: Bool) -> Int? {
        let now = ProcessInfo.processInfo.systemUptime
        if refresh || now - countedAt > 0.25 {
            guard let windows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }
            counts.removeAll(keepingCapacity: true)
            for window in windows where window[kCGWindowLayer as String] as? Int == 0 {
                if let owner = window[kCGWindowOwnerPID as String] as? pid_t {
                    counts[owner, default: 0] += 1
                }
            }
            countedAt = now
        }
        return counts[pid, default: 0]
    }

    static func runningApp(for target: SessionTarget, refresh: Bool = false) -> NSRunningApplication? {
        guard let id = target.host?.bundleID, id != Bundle.main.bundleIdentifier else { return nil }
        let matches = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter {
            !$0.isTerminated && $0.activationPolicy != .prohibited
        }
        guard matches.count == 1, let app = matches.first else { return nil }
        let count = windowCount(for: app.processIdentifier, refresh: refresh)
        guard case .activate = target.action(runningBundleID: app.bundleIdentifier, windowCount: count) else { return nil }
        return app
    }

    static func activate(_ target: SessionTarget) -> Bool {
        runningApp(for: target, refresh: true)?.activate() ?? false
    }

    static func name(_ host: AgentHost?) -> String? {
        if host?.bundleID == "com.apple.Terminal" { return L("Terminal", "Терминал") }
        return host?.names?.en
    }
}

/// Clipboard writes are always explicit. Clicking a banner or handing back a prompt never copies data.
struct SessionActions: View {
    let target: SessionTarget
    var showCopy = false
    var onActivated: () -> Void = {}
    @State private var feedback: String?
    @State private var unavailable = false

    var body: some View {
        let app = unavailable ? nil : SessionNavigation.runningApp(for: target)
        let name = SessionNavigation.name(target.host) ?? app?.localizedName ?? L("app", "приложение")
        HStack(spacing: 8) {
            if app != nil {
                Button {
                    if SessionNavigation.activate(target) {
                        onActivated()
                    } else {
                        unavailable = true
                        feedback = L("App unavailable", "Приложение недоступно")
                    }
                } label: {
                    Label(L("Open \(name)", "Открыть \(name)"), systemImage: "arrow.up.forward")
                }
                if showCopy { copyButton }
            } else {
                copyButton
            }
        }
        .font(.callout)
        .buttonStyle(.bordered)
        .controlSize(.small)
        .task(id: feedback) {
            guard feedback != nil else { return }
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            feedback = nil
        }
    }

    private var copyButton: some View {
        Button {
            copy(target.path ?? target.sessionID)
        } label: {
            Label(feedback ?? (target.path == nil ? L("Copy ID", "Скопировать ID") : L("Copy path", "Скопировать путь")),
                  systemImage: "doc.on.doc")
        }
        .disabled(feedback != nil)
    }

    private func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        feedback = board.setString(text, forType: .string) ? L("Copied", "Скопировано") : L("Copy failed", "Ошибка копирования")
    }
}
