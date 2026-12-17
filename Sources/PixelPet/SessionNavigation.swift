import AppKit
import PetCore
import SwiftUI

/// A host may have quit since the row was drawn. Never launch an app or open a project on its behalf.
@MainActor
enum SessionNavigation {
    static func runningApp(for target: SessionTarget) -> NSRunningApplication? {
        guard let id = target.host?.bundleID, id != Bundle.main.bundleIdentifier else { return nil }
        let matches = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter {
            !$0.isTerminated && $0.activationPolicy != .prohibited
        }
        return matches.count == 1 ? matches.first : nil
    }

    static func activate(_ target: SessionTarget) -> Bool {
        guard let app = runningApp(for: target), case .activate = target.action(runningBundleID: app.bundleIdentifier)
        else { return false }
        return app.activate()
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
        let action = target.action(runningBundleID: app?.bundleIdentifier)
        let name = SessionNavigation.name(target.host) ?? app?.localizedName ?? L("app", "приложение")
        HStack(spacing: 8) {
            if case .activate = action {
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
