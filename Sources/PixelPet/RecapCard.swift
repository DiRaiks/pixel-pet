import AppKit
import Observation
import PetCore
import SwiftUI

/// What the recap card shows: last week (the finished one) or this week so far.
@MainActor
@Observable
final class RecapModel {
    var lastWeek = true { didSet { onResize?() } }
    @ObservationIgnored var onResize: (() -> Void)?
    var stats = AgentStats()
    var now = Date()

    var week: AgentStats.Week {
        let current = AgentStats.Week.containing(now)
        return lastWeek ? current.previous() : current
    }

    var summary: WeekSummary { stats.summary(of: week) }
}

struct RecapView: View {
    let model: RecapModel

    static let claude = Color(red: 0.85, green: 0.47, blue: 0.34)
    static let codex = Color(red: 0.36, green: 0.48, blue: 0.84)

    var body: some View {
        let s = model.summary
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("Weekly recap", "Итоги недели")).font(.headline)
                    Text(Self.range(s.week)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker(L("Week", "Неделя"), selection: Binding(get: { model.lastWeek }, set: { model.lastWeek = $0 })) {
                    Text(L("Last week", "Прошлая")).tag(true)
                    Text(L("This week", "Эта")).tag(false)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            if !s.hasActivity {
                Text(model.stats.isEmpty
                     ? L("Nothing counted yet: the recap starts from the day it was turned on",
                         "Пока ничего не посчитано: итоги копятся с того дня, как их включили")
                     : L("No agent work this week", "На этой неделе агенты не работали"))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                totals(s)
                DayBars(summary: s, now: model.now)
                if !s.projects.isEmpty {
                    Divider()
                    projects(s)
                }
                Divider()
                facts(s)
                Text(L("Parallel turns add up. Time waiting for you is counted separately.",
                       "Время параллельных сессий суммируется. Ожидание ответа считается отдельно."))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .petCard()
    }

    private func totals(_ s: WeekSummary) -> some View {
        HStack(spacing: 0) {
            big(Format.duration(s.total), L("Agent time", "Время агентов"))
            big(Format.duration(s.waited), L("Waiting for you", "Ждали ответа"))
        }
    }

    private func big(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func projects(_ s: WeekSummary) -> some View {
        let top = max(1, s.projects.first?.seconds ?? 1)
        let rows = s.projects.map { ($0.name, $0.seconds) }
            + (s.others.map { [(L("\($0.count) more", "ещё \($0.count)"), $0.seconds)] } ?? [])
        return VStack(spacing: 6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    Text(row.0).font(.callout).lineLimit(1).truncationMode(.middle)
                        .frame(width: 120, alignment: .leading).help(row.0)
                    CardMeter(fraction: row.1 / top, color: .secondary)
                    Text(Format.duration(row.1)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .frame(width: 72, alignment: .trailing)
                }
            }
        }
    }

    private func facts(_ s: WeekSummary) -> some View {
        VStack(spacing: 4) {
            fact(L("Turns", "Ходы"), "\(s.turns) · \(Format.steps(s.steps))")
            if let longest = s.longest {
                fact(L("Longest turn", "Самый долгий ход"),
                     "\(Format.duration(longest.seconds)) · \(longest.project), \(Self.weekday(longest.weekday))")
            }
            if s.waits > 0 {
                fact(L("Waits", "Ожиданий ответа"), "\(s.waits)")
            }
            if s.answeredInPet > 0 {
                fact(L("Answered in the cube", "Ответили в кубике"),
                     L(s.answeredInPet == 1 ? "1 permission" : "\(s.answeredInPet) permissions",
                       "\(s.answeredInPet) \(Format.ru(s.answeredInPet, "разрешение", "разрешения", "разрешений"))"))
            }
            if let peak = s.limitPeak {
                let hits = s.limitHits == 0 ? ""
                    : L(" · ran out \(s.limitHits)×", " · упёрлись \(s.limitHits) \(Format.ru(s.limitHits, "раз", "раза", "раз"))")
                fact(L("5-hour limit", "Лимит 5 ч"), L("up to \(Int(peak.rounded()))%", "до \(Int(peak.rounded()))%") + hits)
            }
            if let change = s.change, model.lastWeek {
                let percent = Int((change * 100).rounded())
                fact(L("Week over week", "Неделя к неделе"),
                     L("\(percent >= 0 ? "+" : "")\(percent)% agent time", "\(percent >= 0 ? "+" : "")\(percent)% времени агентов"))
            }
        }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.callout)
            Spacer()
            Text(value).font(.callout.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(value)
        }
    }

    static func weekday(_ i: Int) -> String {
        let en = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], ru = ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]
        return L(en[i], ru[i])
    }

    static func range(_ week: AgentStats.Week) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: Loc.shared.language == .ru ? "ru_RU" : "en_US")
        f.setLocalizedDateFormatFromTemplate("dMMMM")
        guard let first = week.days.first, let last = week.days.last else { return "" }
        return "\(f.string(from: first)) – \(f.string(from: last))"
    }
}

/// Work and waiting share a scale. A dot means no activity yet, a dash marks a future date.
private struct DayBars: View {
    let summary: WeekSummary
    let now: Date
    private let waitColor = Color(red: 0.88, green: 0.62, blue: 0.12)

    var body: some View {
        let peak = max(1, summary.perDay.map { max($0.claude + $0.codex, $0.waited) }.max() ?? 1)
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(summary.week.days.indices, id: \.self) { i in
                    day(i, scale: 72 / peak)
                }
            }
            HStack(spacing: 14) {
                if summary.perDay.contains(where: { $0.claude > 0 }) { legend(RecapView.claude, "Claude Code") }
                if summary.perDay.contains(where: { $0.codex > 0 }) { legend(RecapView.codex, "Codex") }
                if summary.waits > 0 { legend(waitColor, L("Waiting", "Ожидание")) }
                Spacer()
            }
        }
    }

    private func day(_ index: Int, scale: CGFloat) -> some View {
        let day = summary.perDay[index]
        let future = summary.week.isFuture(day: index, at: now)
        let title = RecapView.weekday(index)
        let info = future ? L("Upcoming", "Ещё впереди")
            : "Claude Code · \(Format.duration(day.claude))\nCodex · \(Format.duration(day.codex))\n"
              + L("Waiting", "Ожидание") + " · \(Format.duration(day.waited))"
        return VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 3) {
                if future {
                    Capsule().fill(.tertiary).frame(width: 12, height: 2)
                } else if day.claude + day.codex + day.waited == 0 {
                    Circle().fill(.secondary).frame(width: 4, height: 4)
                } else {
                    VStack(spacing: 0) {
                        Rectangle().fill(RecapView.codex).frame(height: day.codex * scale)
                        Rectangle().fill(RecapView.claude).frame(height: day.claude * scale)
                    }
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
                    .frame(width: 21)
                    if summary.waits > 0 {
                        RoundedRectangle(cornerRadius: 2).fill(waitColor)
                            .frame(width: 6, height: day.waited > 0 ? max(2, day.waited * scale) : 0)
                    }
                }
            }
            .frame(height: 72, alignment: .bottom)
            Text(title).font(.caption).foregroundStyle(future ? .tertiary : .secondary)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .help(info)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(info)
    }

    private func legend(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

typealias RecapPanel = CardPanel<RecapView>

extension CardPanel where Content == RecapView {
    convenience init(model: RecapModel) {
        self.init(content: RecapView(model: model))
        onShow = { model.now = Date() }
        model.onResize = { [weak self] in DispatchQueue.main.async { self?.refit() } }
    }
}
