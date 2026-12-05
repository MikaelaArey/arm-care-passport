import SwiftUI
import SwiftData
import PitchRules

struct RuleSetListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomRuleSet.createdAt) private var customSets: [CustomRuleSet]
    @State private var editing: CustomRuleSet?

    var body: some View {
        List {
            Section {
                NavigationLink(RuleSets.pitchSmart.name) {
                    RuleTableView(ruleSet: RuleSets.pitchSmart) { create(from: RuleSets.pitchSmart, sport: .baseball) }
                }
                NavigationLink(RuleSets.softball.name) {
                    RuleTableView(ruleSet: RuleSets.softball) { create(from: RuleSets.softball, sport: .softball) }
                }
            } header: {
                Text("Built in")
            } footer: {
                Text("Built-in rule sets can't be changed. Duplicate one to make your own.")
            }

            Section {
                if customSets.isEmpty {
                    Text("Make a rule set for your league's mandatory rules, or set your own softball limits.")
                        .foregroundStyle(.secondary)
                }
                ForEach(customSets) { set in
                    NavigationLink(value: set) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(set.name)
                            Text(set.definition.sport.displayName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Your rule sets")
            }
        }
        .navigationTitle("Rule Sets")
        .navigationDestination(for: CustomRuleSet.self) { set in
            RuleSetEditorView(set: set)
        }
        .navigationDestination(item: $editing) { set in
            RuleSetEditorView(set: set)
        }
        .toolbar {
            Menu {
                Button("Baseball, from Pitch Smart") { create(from: RuleSets.pitchSmart, sport: .baseball) }
                Button("Softball, from Pitch Smart numbers") { create(from: RuleSets.softball, sport: .softball) }
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("New rule set")
        }
    }

    private func create(from base: RuleSet, sport: Sport) {
        let definition = RuleSetEditing.newRuleSet(copying: base, sport: sport, existingNames: customSets.map(\.name))
        let set = CustomRuleSet(definition: definition)
        context.insert(set)
        try? context.save()
        editing = set
    }
}

/// Read-only view of a rule set's numbers, with a Duplicate button.
struct RuleTableView: View {
    let ruleSet: RuleSet
    let onDuplicate: () -> Void

    var body: some View {
        List {
            Section {
                if let notes = ruleSet.notes { Text(notes) }
                if let source = ruleSet.source, let url = URL(string: source) {
                    Link(destination: url) {
                        Label("Source: \(url.host() ?? source)", systemImage: "arrow.up.right.square")
                    }
                }
                LabeledContent("Version", value: "\(ruleSet.version)")
            }
            if ruleSet.hasLimits {
                Section("Applies to all ages") {
                    LabeledContent("Counts toward limits",
                                   value: ruleSet.countedOutingTypes.map(\.shortName).joined(separator: ", "))
                    if let max = ruleSet.maxConsecutiveGameDays {
                        LabeledContent("Game days in a row", value: "at most \(max)")
                    }
                }
                ForEach(ruleSet.ageGroups) { group in
                    Section(group.label) {
                        LabeledContent("Daily max", value: "\(group.dailyMax) pitches")
                        ForEach(group.rest, id: \.minPitches) { range in
                            LabeledContent(RuleSetEditing.rangeText(range),
                                           value: "\(range.days) \(range.days == 1 ? "day" : "days") rest")
                        }
                        LabeledContent("12-month innings",
                                       value: group.inningsPer12Months.map { "\($0)" } ?? "Not set yet")
                    }
                }
            }
        }
        .navigationTitle(ruleSet.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Duplicate", action: onDuplicate)
        }
    }
}
