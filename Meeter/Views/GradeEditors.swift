import SwiftUI
import SwiftData

struct GradeCategoryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @FocusState private var focused: Bool

    let commitment: Commitment
    let palette: Palette

    @State private var name = ""
    @State private var weight = 20.0

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("New category").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("Category") {
                    MacTextField(placeholder: "e.g. Tests", text: $name, focusOnAppear: true, bordered: true)
                    HStack {
                        Text("Weight")
                        Spacer()
                        MacNumberField(placeholder: "Weight", value: $weight, width: 70)
                        Text("%").foregroundStyle(.secondary)
                    }
                }
                Section {
                    Text("Weights are how much each category counts (e.g. Tests 40, Homework 20). They don't need to add to 100 — Meeter normalizes whatever you've graded so far.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Add", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSave)
            }
            .padding()
        }
        .frame(width: 420, height: 420)
        .onAppear { focused = true }
    }

    private func save() {
        context.insert(GradeCategory(name: name.trimmingCharacters(in: .whitespaces), weight: weight, commitment: commitment))
        dismiss()
    }
}

struct GradeEntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var allCategories: [GradeCategory]
    @FocusState private var focused: Bool

    let commitment: Commitment
    let palette: Palette

    @State private var name = ""
    @State private var earned = 0.0
    @State private var possible = 100.0
    @State private var categoryID: PersistentIdentifier?

    private var categories: [GradeCategory] {
        allCategories.filter { $0.commitment?.persistentModelID == commitment.persistentModelID }
    }

    private var canSave: Bool { categoryID != nil && possible > 0 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Add grade").font(.system(.headline, design: .rounded))
                Spacer()
            }
            .padding()
            Divider()
            if categories.isEmpty {
                VStack(spacing: 8) {
                    Text("Add a category first")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    Text("Grades go into categories like Tests or Homework.")
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Form {
                    Picker("Category", selection: $categoryID) {
                        ForEach(categories) { category in
                            Text(category.name).tag(Optional(category.persistentModelID))
                        }
                    }
                    MacTextField(placeholder: "Name (e.g. Unit 3 test)", text: $name, focusOnAppear: true, bordered: true)
                    HStack {
                        Text("Score")
                        Spacer()
                        MacNumberField(placeholder: "Earned", value: $earned)
                        Text("/")
                        MacNumberField(placeholder: "Out of", value: $possible)
                    }
                }
                .formStyle(.grouped)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel", action: dismiss.callAsFunction)
                Button("Add", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .disabled(!canSave)
            }
            .padding()
        }
        .frame(width: 440, height: 420)
        .onAppear {
            focused = true
            if categoryID == nil {
                categoryID = categories.first?.persistentModelID
            }
        }
    }

    private func save() {
        guard let categoryID, let category = categories.first(where: { $0.persistentModelID == categoryID }) else { return }
        context.insert(GradeEntry(name: name.trimmingCharacters(in: .whitespaces), pointsEarned: earned, pointsPossible: possible, category: category))
        dismiss()
    }
}
