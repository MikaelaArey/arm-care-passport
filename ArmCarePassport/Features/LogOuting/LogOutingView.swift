import SwiftUI
import SwiftData
import PitchRules

/// Log a new outing for `player`, or edit `editing`. Built for one hand: the date and team
/// default from the last outing, the number pad opens right away, and Save sits above it.
struct LogOutingView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Player.createdAt) private var players: [Player]
    @Query(sort: \Outing.createdAt, order: .reverse) private var allOutings: [Outing]
    @Query private var customSets: [CustomRuleSet]

    private let editing: Outing?
    @State private var player: Player
    @State private var date = Date.now
    @State private var teamName = ""
    @State private var pitches = 0
    @State private var outs = 0
    @State private var type: OutingType = .game
    @State private var soreness: Int?
    @State private var note = ""
    @State private var confirmingDelete = false
    @FocusState private var pitchFocused: Bool

    init(player: Player, editing: Outing? = nil) {
        self.editing = editing
        _player = State(initialValue: player)
    }

    private var day: DayStamp { DayStamp(date) }
    private var trimmedTeam: String { teamName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { pitches > 0 }

    var body: some View {
        NavigationStack {
            Form {
                if players.count > 1 && editing == nil {
                    Picker("Player", selection: $player) {
                        ForEach(players) { Text($0.name).tag($0) }
                    }
                }

                Section {
                    PitchCountField(value: $pitches, focus: $pitchFocused)
                        .listRowInsets(EdgeInsets(top: 12, leading: 8, bottom: 12, trailing: 8))
                    impactView
                } header: {
                    Text("Pitches")
                }

                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    Picker("Type", selection: $type) {
                        ForEach(OutingType.allCases, id: \.self) { Text($0.shortName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    inningsStepper
                }

                Section("Team or event") {
                    TextField("Team or event name", text: $teamName)
                        .textInputAutocapitalization(.words)
                    if !recentTeams.isEmpty {
                        teamChips
                    }
                }

                Section {
                    Picker("Arm soreness", selection: $soreness) {
                        Text("Skip").tag(Int?.none)
                        ForEach(0...3, id: \.self) { Text("\($0)").tag(Int?.some($0)) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Arm soreness, 0 to 3")
                    TextField("Note (optional)", text: $note, axis: .vertical)
                } header: {
                    Text("Arm soreness (optional)")
                } footer: {
                    sorenessFooter
                }

                if editing != nil {
                    Section {
                        Button("Delete Outing", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .navigationTitle(editing == nil ? "Log \(player.firstName)'s Outing" : "Edit Outing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(editing == nil ? "Save Outing" : "Save Changes", action: save)
                    .buttonStyle(.primary)
                    .disabled(!canSave)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
            }
            .onAppear(perform: load)
            .onChange(of: player) { _, _ in applyDefaults() }
            .confirmationDialog("Delete this outing?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Outing", role: .destructive, action: delete)
            }
        }
    }

    // MARK: - Pieces

    private var inningsStepper: some View {
        Stepper(value: $outs, in: 0...63) {
            HStack {
                Text("Innings")
                Spacer()
                Text(Innings.notation(outs: outs))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }
        }
        .accessibilityValue(inningsSpoken)
    }

    private var inningsSpoken: String {
        let whole = outs / 3
        switch outs % 3 {
        case 1: return "\(whole) and 1 third innings"
        case 2: return "\(whole) and 2 thirds innings"
        default: return "\(whole) innings"
        }
    }

    private var teamChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(recentTeams, id: \.self) { name in
                    let selected = name.caseInsensitiveCompare(trimmedTeam) == .orderedSame
                    Button(name) { teamName = name }
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(selected ? Theme.brand : Theme.brand.opacity(0.12), in: Capsule())
                        .foregroundStyle(selected ? .white : Theme.brand)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private var sorenessFooter: some View {
        if let soreness, soreness >= 2 {
            Label("Any arm pain means stop throwing and see a doctor.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        } else {
            Text("0 = none, 1 = a little tight, 2 = sore, 3 = painful.")
        }
    }

    @ViewBuilder
    private var impactView: some View {
        if pitches > 0 {
            switch impact {
            case .notCounted(let type):
                Label("\(type.displayName) pitches don't count toward Pitch Smart rest.", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            case .noLimits:
                Label("No pitch limits set for \(player.firstName).", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            case .canPitchAgain(let next, let restDays, let dailyMax):
                VStack(alignment: .leading, spacing: 6) {
                    Label(nextText(next, restDays: restDays), systemImage: "calendar")
                    if let dailyMax {
                        Label("That's over the daily max of \(dailyMax).", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.subheadline)
            }
        }
    }

    private func nextText(_ next: DayStamp, restDays: Int) -> String {
        let when = DayFormat.inSentence(next)
        if restDays == 0 { return "After this: can pitch again \(when)" }
        return "After this: \(restDays) \(restDays == 1 ? "day" : "days") rest, can pitch again \(when)"
    }

    // MARK: - Data

    private var playerOutings: [Outing] {
        allOutings.filter { $0.player?.id == player.id }
    }

    private var recentTeams: [String] {
        RecentTeams.names(from: allOutings, player: player)
    }

    private var impact: OutingImpact {
        let ruleSet = RuleSets.resolve(for: player, custom: customSets)
        let existing = playerOutings.filter { $0.id != editing?.id }.map(\.record)
        let record = OutingRecord(day: day, pitches: pitches, outs: outs, type: type, soreness: soreness)
        return OutingImpact.of(record, existing: existing, ruleSet: ruleSet,
                               ageGroup: player.ageGroup(in: ruleSet, on: day))
    }

    private func load() {
        if let editing {
            date = editing.day.date()
            teamName = editing.teamName
            pitches = editing.pitches
            outs = editing.outs
            type = editing.type
            soreness = editing.soreness
            note = editing.note
        } else {
            applyDefaults()
            pitchFocused = true
            #if DEBUG
            if let prefill = DemoData.prefillPitches { pitches = prefill }
            #endif
        }
    }

    /// Same team and type as this player's last outing.
    private func applyDefaults() {
        guard editing == nil, let last = playerOutings.first else { return }
        teamName = last.teamName
        type = last.type
    }

    private func save() {
        guard canSave else { return }
        let outing = editing ?? Outing(day: day, teamName: trimmedTeam, pitches: pitches, outs: outs, type: type)
        outing.day = day
        outing.teamName = trimmedTeam
        outing.pitches = pitches
        outing.outs = outs
        outing.type = type
        outing.soreness = soreness
        outing.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if editing == nil {
            context.insert(outing)
            outing.player = player
        }
        try? context.save()
        dismiss()
    }

    private func delete() {
        guard let editing else { return }
        context.delete(editing)
        try? context.save()
        dismiss()
    }
}
