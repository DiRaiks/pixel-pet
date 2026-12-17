import AppKit
import SwiftUI

extension View {
    func petCard(width: CGFloat = 396, maxHeight: CGFloat? = nil) -> some View {
        padding(16)
            .frame(width: width)
            .environment(\.controlActiveState, .key)
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
    }

    func cardSource() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
    }
}

/// Inactive panels draw the system progress indicator in grey, including critical limits.
struct CardMeter: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(Color.primary.opacity(0.10))
                .overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// Each button owns its result, including when a second translation arrives.
struct CardCopy: View {
    let title: String
    let text: String
    @State private var copied: Bool?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let prompt = copied.map { $0 ? L("Copied", "Скопировано") : L("Copy failed", "Ошибка копирования") } ?? title
        Button {
            let board = NSPasteboard.general
            board.clearContents()
            copied = board.setString(text, forType: .string)
        } label: {
            Label(prompt, systemImage: copied == true ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(.plain)
        .foregroundStyle(scheme == .dark ? Color(red: 0.74, green: 0.72, blue: 1) : Color(red: 0.35, green: 0.30, blue: 0.71))
        .font(.callout.weight(.medium))
        .accessibilityLabel(prompt)
        .disabled(text.isEmpty || copied != nil)
        .task(id: copied) {
            guard copied != nil else { return }
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            copied = nil
        }
        .onChange(of: text) { copied = nil }
    }
}

struct CardClose: View {
    var onClose: () -> Void

    var body: some View {
        Button(action: onClose) {
            Image(systemName: "xmark").font(.callout.weight(.medium)).frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .accessibilityLabel(L("Close", "Закрыть"))
        .help(L("Close", "Закрыть"))
    }
}
