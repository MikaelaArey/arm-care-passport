import SwiftUI
import SwiftData
import PitchRules

struct PlayerDetailView: View {
    let player: Player
    let today: DayStamp

    @Environment(\.dismiss) private var dismiss
    @Query private var customSets: [CustomRuleSet]
    @State private var editingPlayer = false
    @State private var logging = false
    @State private var editingOuting: Outing?
    @State private var showingHistory = false
    @State private var sharing = false

    var body: some View {
        // The player can be deleted from the Edit sheet while this page is still on screen.
        if player.isDeleted || player.modelContext == nil {
            Color.clear
        } else {
            content
        }
    }

    private var content: some View {
        let status = PlayerStatus(player: player, customSets: customSets, today: today)
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header(status)
                StatusCardView(summary: status.summary, name: player.firstName)
                Button {
                    logging = true
                } label: {
                    Label("Log Outing", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.primary)

                InningsSection(usage: status.evaluation.innings, ageGroup: status.ageGroup,
                               hasLimits: status.ruleSet.hasLimits)
                MonthsOffSection(summary: MonthsOff.summary(activeDays: player.outings.map(\.day), today: today))
                SeasonSection(outings: player.outings, year: today.year)
                recentOutings
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle(player.firstName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button {
                sharing = true
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Share status")
            Button("Edit") { editingPlayer = true }
        }
        .sheet(isPresented: $sharing) {
            ShareStatusView(player: player, today: today)
        }
        .sheet(isPresented: $editingPlayer) {
            PlayerEditView(player: player, onDeleted: { dismiss() })
        }
        .sheet(isPresented: $logging) {
            LogOutingView(player: player)
        }
        .sheet(item: $editingOuting) { outing in
            LogOutingView(player: player, editing: outing)
        }
        .navigationDestination(isPresented: $showingHistory) {
            HistoryView(player: player, today: today)
        }
        #if DEBUG
        .onAppear {
            if DemoData.openHistoryOnLaunch { showingHistory = true }
        }
        #endif
    }

    private func header(_ status: PlayerStatus) -> some View {
        HStack(spacing: 14) {
            PlayerAvatar(name: player.name, photoData: player.photoData, size: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.title.weight(.bold))
                Text(PlayerText.subtitle(player, ageGroup: status.ageGroup, today: today))
                    .foregroundStyle(.secondary)
                Text(status.ruleSet.name)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var sortedOutings: [Outing] {
        player.outings.sorted { ($0.dayKey, $0.createdAt) > ($1.dayKey, $1.createdAt) }
    }

    @ViewBuilder
    private var recentOutings: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent outings")
                    .font(.title3.weight(.bold))
                Spacer()
                Button("History") { showingHistory = true }
                    .font(.headline)
            }
            if player.outings.isEmpty {
                Text("No outings logged yet.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sortedOutings.prefix(5)) { outing in
                    Button {
                        editingOuting = outing
                    } label: {
                        OutingRow(outing: outing, today: today)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit outing")
                    if outing.id != sortedOutings.prefix(5).last?.id { Divider() }
                }
            }
        }
        .cardStyle()
    }
}

struct OutingRow: View {
    let outing: Outing
    let today: DayStamp

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DayFormat.relative(outing.day, today: today).capitalizedFirst)
                    .font(.headline)
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(outing.pitches)")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                Text("pitches")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        var parts = [outing.type.shortName]
        if !outing.teamName.isEmpty { parts.append(outing.teamName) }
        if outing.outs > 0 { parts.append("\(outing.inningsText) inn") }
        if let soreness = outing.soreness, soreness > 0 { parts.append("soreness \(soreness)") }
        return parts.joined(separator: " · ")
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

private struct InningsSection: View {
    let usage: InningsUsage
    let ageGroup: AgeGroupRule?
    let hasLimits: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Innings, last 12 months")
                .font(.title3.weight(.bold))
            if let limit = usage.limit {
                Text("\(Innings.notation(outs: usage.outs)) of \(limit)")
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                ProgressView(value: min(Double(usage.outs), Double(limit * 3)), total: Double(limit * 3))
                    .tint(Double(usage.outs) >= Double(limit * 3) * PitchingEngine.inningsWarningFraction ? .orange : Theme.brand)
                    .accessibilityHidden(true)
            } else {
                Text(Innings.notation(outs: usage.outs))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                if hasLimits, let ageGroup {
                    Text("No 12-month innings limit is set for \(ageGroup.label) yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Text("Games and showcases only.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }
}

private struct MonthsOffSection: View {
    let summary: MonthsOffSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Months off throwing")
                .font(.title3.weight(.bold))
            HStack(spacing: 4) {
                ForEach(summary.months, id: \.month) { month in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(month.threw ? Theme.brand : Color(.systemGray5))
                            .frame(height: 28)
                            .overlay {
                                if !month.threw {
                                    Image(systemName: "moon.zzz.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        Text(initial(month.month))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityHidden(true)

            Label {
                Text("\(summary.monthsOff) months off, longest \(summary.longestRunOff) in a row")
                    .font(.headline)
            } icon: {
                Image(systemName: summary.meetsGoal ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(summary.meetsGoal ? Theme.brand : .orange)
            }
            Text("Pitch Smart recommends at least \(MonthsOffSummary.goalMonthsOff) months off a year, with 2-3 in a row. Months with nothing logged count as off. Shaded months had outings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }

    private func initial(_ month: MonthStamp) -> String {
        let date = DayStamp(year: month.year, month: month.month, day: 1).date()
        return String(date.formatted(.dateTime.month(.narrow)))
    }
}

private struct SeasonSection: View {
    let outings: [Outing]
    let year: Int

    var body: some View {
        let totals = OutingTotals(outings.filter { $0.day.year == year })
        VStack(alignment: .leading, spacing: 12) {
            Text("\(String(year)) season")
                .font(.title3.weight(.bold))
            HStack {
                StatView(value: "\(totals.pitches)", label: "pitches")
                StatView(value: totals.inningsText, label: "innings")
                StatView(value: "\(totals.outings)", label: "outings")
            }
            Text("All outing types.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }
}
