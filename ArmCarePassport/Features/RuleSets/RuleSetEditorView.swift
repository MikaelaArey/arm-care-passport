import SwiftUI
import SwiftData
import PitchRules

/// Edits a custom rule set. Changes save as you go, but only while the rules are valid.
struct RuleSetEditorView: View {
    let set: CustomRuleSet

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var players: [Player]
    @State private var draft: RuleSet?
    @State private var confirmingDelete = false

    var body: some View {
        Group {
            if set.isDeleted || set.modelContext == nil {
                Color.clear
            } else if let binding = Binding($draft) {
                form(binding)
            } else {
                ProgressView()
            }
        }
        .navigationTitle(draft?.name ?? set.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if draft == nil { draft = set.definition }
        }
        .onChange(of: draft) { _, newDraft in
            guard let newDraft, newDraft.validate().isEmpty, !newDraft.name.isBlank else { return }
            set.definition = newDraft
            try? context.save()
        }
    }

    private var usedBy: [Player] {
        players.filter { $0.customRuleSetID == set.id }
    }

    private func form(_ draft: Binding<RuleSet>) -> some View {
        let issues = draft.wrappedValue.validate()
        return Form {
            if !issues.isEmpty || draft.wrappedValue.name.isBlank {
                Section {
                    if draft.wrappedValue.name.isBlank {
                        Label("Give the rule set a name.", systemImage: "exclamationmark.circle.fill")
                    }
                    ForEach(issues, id: \.description) { issue in
                        Label(issue.description, systemImage: "exclamationmark.circle.fill")
                    }
                } header: {
                    Text("Not saved yet")
                } footer: {
                    Text("Changes are saved once these are fixed.")
                }
                .foregroundStyle(.red)
            }

            Section {
                TextField("Name", text: draft.name)
                Picker("Sport", selection: draft.sport) {
                    ForEach(Sport.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Use pitch limits", isOn: draft.hasLimits)
            } footer: {
                Text("For example, your league's mandatory rules. Leagues can be stricter than Pitch Smart.")
            }

            if draft.wrappedValue.hasLimits {
                Section("Counts toward limits") {
                    ForEach(OutingType.allCases, id: \.self) { type in
                        Toggle(type.displayName, isOn: counts(type, in: draft))
                    }
                }

                Section {
                    Toggle("Limit game days in a row", isOn: limitsConsecutive(draft))
                    if let max = draft.wrappedValue.maxConsecutiveGameDays {
                        Stepper("At most \(max) \(max == 1 ? "day" : "days") in a row",
                                value: consecutiveDays(draft), in: 1...7)
                    }
                } footer: {
                    Text("Pitch Smart: no pitching in games 3 days in a row, so at most 2.")
                }

                Section {
                    ForEach(draft.ageGroups) { $group in
                        NavigationLink {
                            AgeGroupEditorView(group: $group)
                        } label: {
                            LabeledContent(group.label, value: "max \(group.dailyMax)")
                        }
                    }
                    .onDelete { draft.wrappedValue.ageGroups.remove(atOffsets: $0) }
                    Button {
                        draft.wrappedValue.ageGroups.append(RuleSetEditing.newAgeGroup(after: draft.wrappedValue.ageGroups))
                    } label: {
                        Label("Add Age Group", systemImage: "plus")
                    }
                } header: {
                    Text("Age groups")
                }
            }

            Section {
                if usedBy.isEmpty {
                    Text("No players use this rule set yet. Choose it in a player's Edit screen.")
                        .foregroundStyle(.secondary)
                } else {
                    LabeledContent("Used by", value: usedBy.map(\.firstName).joined(separator: ", "))
                }
            }

            Section {
                Button("Delete Rule Set", role: .destructive) { confirmingDelete = true }
            }
        }
        .confirmationDialog("Delete \(set.name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Rule Set", role: .destructive, action: delete)
        } message: {
            Text(usedBy.isEmpty ? "This can't be undone."
                 : "Players using it go back to the built-in rules for their sport.")
        }
    }

    private func counts(_ type: OutingType, in draft: Binding<RuleSet>) -> Binding<Bool> {
        Binding {
            draft.wrappedValue.countedOutingTypes.contains(type)
        } set: { on in
            var types = Set(draft.wrappedValue.countedOutingTypes)
            if on { types.insert(type) } else { types.remove(type) }
            draft.wrappedValue.countedOutingTypes = OutingType.allCases.filter(types.contains)
        }
    }

    private func limitsConsecutive(_ draft: Binding<RuleSet>) -> Binding<Bool> {
        Binding {
            draft.wrappedValue.maxConsecutiveGameDays != nil
        } set: { on in
            draft.wrappedValue.maxConsecutiveGameDays = on ? 2 : nil
        }
    }

    private func consecutiveDays(_ draft: Binding<RuleSet>) -> Binding<Int> {
        Binding {
            draft.wrappedValue.maxConsecutiveGameDays ?? 2
        } set: {
            draft.wrappedValue.maxConsecutiveGameDays = $0
        }
    }

    private func delete() {
        for player in usedBy { player.customRuleSetID = nil }
        dismiss()
        context.delete(set)
        try? context.save()
    }
}

extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct AgeGroupEditorView: View {
    @Binding var group: AgeGroupRule

    var body: some View {
        Form {
            Section("Ages") {
                Stepper("Youngest: \(group.minAge)", value: $group.minAge, in: 4...30)
                Stepper("Oldest: \(group.maxAge)", value: $group.maxAge, in: group.minAge...30)
            }

            Section {
                NumberRow(title: "Daily max pitches", value: $group.dailyMax, range: 1...200)
            }

            Section {
                Toggle("12-month innings limit", isOn: hasInningsLimit)
                if group.inningsPer12Months != nil {
                    NumberRow(title: "Innings", value: inningsLimit, range: 1...300)
                }
            }

            Section {
                ForEach(group.rest.indices, id: \.self) { index in
                    rangeRow(index)
                }
                Button {
                    group.rest = RuleSetEditing.addingRange(to: group.rest)
                } label: {
                    Label("Add Range", systemImage: "plus")
                }
                if group.rest.count > 1 {
                    Button("Remove Last Range", role: .destructive) {
                        group.rest = RuleSetEditing.removingLastRange(from: group.rest)
                    }
                }
            } header: {
                Text("Rest after a day's pitches")
            } footer: {
                Text("\"N days rest\" means N full days with no pitching. Ranges start at 1 and run without gaps; the last one covers everything above it.")
            }
        }
        .navigationTitle(group.label)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { group.rest = RuleSetEditing.normalized(group.rest) }
        .onChange(of: group.minAge) { _, _ in relabel() }
        .onChange(of: group.maxAge) { _, _ in relabel() }
    }

    private func rangeRow(_ index: Int) -> some View {
        let range = group.rest[index]
        return VStack(alignment: .leading, spacing: 8) {
            if let max = range.maxPitches {
                NumberRow(title: "\(range.minPitches) to", value: maxBinding(index, current: max),
                          range: range.minPitches...300, suffix: "pitches")
            } else {
                Text("\(range.minPitches)+ pitches")
                    .font(.headline)
            }
            Stepper("\(range.days) \(range.days == 1 ? "day" : "days") rest", value: daysBinding(index), in: 0...10)
        }
        .padding(.vertical, 4)
    }

    private func maxBinding(_ index: Int, current: Int) -> Binding<Int> {
        Binding {
            group.rest[index].maxPitches ?? current
        } set: { newValue in
            var ranges = group.rest
            ranges[index].maxPitches = newValue
            group.rest = RuleSetEditing.normalized(ranges)
        }
    }

    private func daysBinding(_ index: Int) -> Binding<Int> {
        Binding {
            group.rest[index].days
        } set: {
            group.rest[index].days = $0
        }
    }

    private var hasInningsLimit: Binding<Bool> {
        Binding {
            group.inningsPer12Months != nil
        } set: { on in
            group.inningsPer12Months = on ? 100 : nil
            group.todo = nil
        }
    }

    private var inningsLimit: Binding<Int> {
        Binding {
            group.inningsPer12Months ?? 100
        } set: {
            group.inningsPer12Months = $0
        }
    }

    private func relabel() {
        if group.maxAge < group.minAge { group.maxAge = group.minAge }
        group.label = RuleSetEditing.label(minAge: group.minAge, maxAge: group.maxAge)
    }
}

/// A number you can type (number pad) or nudge with a stepper.
/// Typed values apply when the field loses focus, so partial typing never gets corrected mid-number.
struct NumberRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var suffix: String? = nil

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, value: clamped, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 64)
                .textFieldStyle(.roundedBorder)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
            Stepper(title, value: $value, in: range)
                .labelsHidden()
        }
    }

    private var clamped: Binding<Int> {
        Binding {
            value
        } set: {
            value = min(max($0, range.lowerBound), range.upperBound)
        }
    }
}
