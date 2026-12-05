import SwiftUI
import SwiftData
import PhotosUI
import PitchRules

/// Add a new player (`player == nil`) or edit an existing one.
struct PlayerEditView: View {
    let player: Player?
    var onSaved: ((Player) -> Void)? = nil
    var onDeleted: (() -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomRuleSet.createdAt) private var customSets: [CustomRuleSet]

    @State private var name = ""
    @State private var birthDate = Calendar.current.date(byAdding: .year, value: -10, to: .now)!
    @State private var sport: Sport = .baseball
    @State private var ageGroupOverrideID: String?
    @State private var customRuleSetID: UUID?
    @State private var photoData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var confirmingDelete = false

    private var isNew: Bool { player == nil }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var birthDay: DayStamp { DayStamp(birthDate) }
    private var age: Int { Age.years(birth: birthDay, on: .today()) }

    private var ruleSet: RuleSet {
        customSets.first { $0.id == customRuleSetID }?.definition ?? RuleSets.builtIn(for: sport)
    }

    private var setsForSport: [CustomRuleSet] {
        customSets.filter { $0.definition.sport == sport }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        PlayerAvatar(name: trimmedName, photoData: photoData, size: 64)
                        VStack(alignment: .leading, spacing: 8) {
                            PhotosPicker(selection: $photoItem, matching: .images) {
                                Text(photoData == nil ? "Add photo" : "Change photo")
                            }
                            if photoData != nil {
                                Button("Remove photo", role: .destructive) { photoData = nil }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                    TextField("Name", text: $name)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                        .font(.title3)
                } footer: {
                    Text("Optional photo. It stays on this phone and is never put on share cards.")
                }

                Section {
                    DatePicker("Birth date", selection: $birthDate, in: ...Date.now, displayedComponents: .date)
                    Picker("Sport", selection: $sport) {
                        ForEach(Sport.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                rulesSection

                if !isNew {
                    Section {
                        Button("Delete Player", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "Add Player" : "Edit Player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear(perform: load)
            .onChange(of: photoItem) { _, item in loadPhoto(item) }
            .onChange(of: sport) { _, _ in
                // A custom set or age group from the other sport no longer applies.
                if !setsForSport.contains(where: { $0.id == customRuleSetID }) { customRuleSetID = nil }
                ageGroupOverrideID = nil
            }
            .onChange(of: customRuleSetID) { _, _ in
                if let id = ageGroupOverrideID, ruleSet.ageGroup(id: id) == nil { ageGroupOverrideID = nil }
            }
            .confirmationDialog("Delete \(trimmedName)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Player and All Outings", role: .destructive, action: delete)
            } message: {
                Text("This removes every outing logged for this player. It can't be undone.")
            }
        }
    }

    @ViewBuilder
    private var rulesSection: some View {
        Section {
            Picker("Rule set", selection: $customRuleSetID) {
                Text(RuleSets.builtIn(for: sport).name).tag(UUID?.none)
                ForEach(setsForSport) { set in
                    Text(set.name).tag(UUID?.some(set.id))
                }
            }
            if !ruleSet.ageGroups.isEmpty {
                Picker("Age group", selection: $ageGroupOverrideID) {
                    Text(suggestedLabel).tag(String?.none)
                    ForEach(ruleSet.ageGroups) { group in
                        Text(group.label).tag(String?.some(group.id))
                    }
                }
            }
        } header: {
            Text("Rules")
        } footer: {
            if ruleSet.hasLimits {
                Text("Age \(age). The age group is suggested from the birth date. Leagues often use a cutoff date instead (Little League uses age on Aug 31), so pick another group if yours does.")
            } else {
                Text("Softball has no official pitch limits. You can set your own by creating a custom rule set.")
            }
        }
    }

    private var suggestedLabel: String {
        if let group = ruleSet.ageGroup(forAge: age) {
            return "Suggested: \(group.label)"
        }
        return "Suggested: none (age \(age))"
    }

    private func load() {
        guard let player else { return }
        name = player.name
        birthDate = player.birthDay.date()
        sport = player.sport
        ageGroupOverrideID = player.ageGroupOverrideID
        customRuleSetID = player.customRuleSetID
        photoData = player.photoData
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                photoData = PhotoResizer.jpegData(from: data)
            }
            photoItem = nil
        }
    }

    private func save() {
        let target = player ?? Player(name: trimmedName, birthDay: birthDay, sport: sport)
        target.name = trimmedName
        target.birthDay = birthDay
        target.sport = sport
        target.ageGroupOverrideID = ageGroupOverrideID
        target.customRuleSetID = customRuleSetID
        target.photoData = photoData
        if isNew { context.insert(target) }
        try? context.save()
        onSaved?(target)
        dismiss()
    }

    private func delete() {
        guard let player else { return }
        dismiss()
        onDeleted?()
        context.delete(player)
        try? context.save()
    }
}

#Preview {
    PlayerEditView(player: nil)
        .modelContainer(for: [Player.self, Outing.self, CustomRuleSet.self], inMemory: true)
}
