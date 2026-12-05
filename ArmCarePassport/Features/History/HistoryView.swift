import SwiftUI
import SwiftData
import PitchRules

/// One player's history: season totals, a month calendar, outings, and totals per team.
struct HistoryView: View {
    let player: Player
    let today: DayStamp

    @Query private var customSets: [CustomRuleSet]
    @State private var season: Int
    @State private var month: MonthStamp
    @State private var selectedDay: DayStamp?
    @State private var editingOuting: Outing?

    init(player: Player, today: DayStamp) {
        self.player = player
        self.today = today
        _season = State(initialValue: today.year)
        _month = State(initialValue: MonthStamp(today))
    }

    private var seasonOutings: [Outing] {
        player.outings.filter { $0.day.year == season }
    }

    private var listedOutings: [Outing] {
        let outings = player.outings.filter { outing in
            if let selectedDay { return outing.day == selectedDay }
            return month.contains(outing.day)
        }
        return History.sortedNewestFirst(outings)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                seasonPicker
                totalsCard
                CalendarCard(month: $month, selectedDay: $selectedDay, today: today,
                             totals: History.dayTotals(player.outings,
                                                       ruleSet: RuleSets.resolve(for: player, custom: customSets)))
                outingsCard
                teamsCard
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("\(player.firstName)'s History")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: season) { _, year in
            selectedDay = nil
            if year == today.year {
                month = MonthStamp(today)
            } else if let latest = player.outings.filter({ $0.day.year == year }).map(\.day).max() {
                month = MonthStamp(latest)
            } else {
                month = MonthStamp(year: year, month: 12)
            }
        }
        .onChange(of: month) { _, newMonth in
            if newMonth.year != season { season = newMonth.year }
        }
        .sheet(item: $editingOuting) { outing in
            LogOutingView(player: player, editing: outing)
        }
    }

    private var seasonPicker: some View {
        HStack {
            Text("Season")
                .font(.headline)
            Spacer()
            Picker("Season", selection: $season) {
                ForEach(History.seasons(player.outings, currentYear: today.year), id: \.self) { year in
                    Text(String(year)).tag(year)
                }
            }
            .pickerStyle(.menu)
        }
    }

    private var totalsCard: some View {
        let all = OutingTotals(seasonOutings)
        let counted = OutingTotals(seasonOutings.filter { RuleSets.resolve(for: player, custom: customSets).counts($0.type) })
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(String(season)) totals")
                .font(.title3.weight(.bold))
            HStack {
                StatView(value: "\(all.pitches)", label: "pitches")
                StatView(value: all.inningsText, label: "innings")
                StatView(value: "\(all.outings)", label: "outings")
            }
            Text("Games and showcases: \(counted.pitches) pitches in \(counted.outings) \(counted.outings == 1 ? "outing" : "outings").")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }

    private var outingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(selectedDay.map { DayFormat.weekdayDate($0) } ?? monthTitle(month))
                    .font(.title3.weight(.bold))
                Spacer()
                if selectedDay != nil {
                    Button("Show month") { selectedDay = nil }
                        .font(.subheadline)
                }
            }
            if listedOutings.isEmpty {
                Text(selectedDay == nil ? "No outings this month." : "No outings this day.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(listedOutings) { outing in
                    Button {
                        editingOuting = outing
                    } label: {
                        OutingRow(outing: outing, today: today)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit outing")
                    if outing.id != listedOutings.last?.id { Divider() }
                }
            }
        }
        .cardStyle()
    }

    private var teamsCard: some View {
        let teams = History.teamTotals(seasonOutings)
        return VStack(alignment: .leading, spacing: 12) {
            Text("By team, \(String(season))")
                .font(.title3.weight(.bold))
            if teams.isEmpty {
                Text("No outings this season.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(teams) { team in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(team.team)
                                .font(.headline)
                            Text("\(team.totals.outings) \(team.totals.outings == 1 ? "outing" : "outings") · \(team.totals.inningsText) inn")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(team.totals.pitches)")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                        Text("pitches")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    if team.id != teams.last?.id { Divider() }
                }
            }
        }
        .cardStyle()
    }
}

func monthTitle(_ month: MonthStamp) -> String {
    month.firstDay.date().formatted(.dateTime.month(.wide).year())
}

struct StatView: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title, design: .rounded).weight(.bold))
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct CalendarCard: View {
    @Binding var month: MonthStamp
    @Binding var selectedDay: DayStamp?
    let today: DayStamp
    let totals: [DayStamp: History.DayTotal]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    change(by: -1)
                } label: {
                    Image(systemName: "chevron.left").padding(8)
                }
                .accessibilityLabel("Previous month")
                Spacer()
                Text(monthTitle(month))
                    .font(.headline)
                Spacer()
                Button {
                    change(by: 1)
                } label: {
                    Image(systemName: "chevron.right").padding(8)
                }
                .accessibilityLabel("Next month")
                .disabled(month >= MonthStamp(today))
            }

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(History.calendarCells(for: month, firstWeekday: Calendar.current.firstWeekday).enumerated()),
                        id: \.offset) { _, day in
                    if let day {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 48)
                    }
                }
            }

            HStack(spacing: 16) {
                legend(Theme.brand.opacity(0.25), "Game or showcase")
                legend(Color(.systemGray5), "Bullpen or practice")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .cardStyle()
    }

    private func dayCell(_ day: DayStamp) -> some View {
        let total = totals[day]
        let selected = selectedDay == day
        return Button {
            selectedDay = selected ? nil : day
        } label: {
            VStack(spacing: 2) {
                Text("\(day.day)")
                    .font(.caption)
                    .fontWeight(day == today ? .bold : .regular)
                    .foregroundStyle(day == today ? Theme.brand : .primary)
                Text(total.map { "\($0.pitches)" } ?? " ")
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(cellColor(total), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Theme.brand, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(cellLabel(day, total))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func cellColor(_ total: History.DayTotal?) -> Color {
        guard let total else { return .clear }
        return total.counted ? Theme.brand.opacity(0.25) : Color(.systemGray5)
    }

    private func cellLabel(_ day: DayStamp, _ total: History.DayTotal?) -> String {
        var label = DayFormat.weekdayDate(day)
        if let total {
            label += ", \(total.pitches) pitches" + (total.counted ? "" : ", bullpen or practice only")
        }
        return label
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }

    private var weekdaySymbols: [String] {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        let first = Calendar.current.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    private func change(by months: Int) {
        selectedDay = nil
        month = month.adding(months: months)
    }
}
