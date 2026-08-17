import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ImportCandidate: Identifiable {
    let id = UUID()
    var date: Date
    var label: String
    var isLikely: Bool
    var alreadyExists: Bool
    var isSelected: Bool
}

struct CalendarImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var exceptions: [SchoolDayException]

    let palette: Palette

    @State private var showFileImporter = false
    @State private var candidates: [ImportCandidate] = []
    @State private var fileName: String?
    @State private var errorText: String?
    @State private var manualDate = Date()

    private var sortedExceptions: [SchoolDayException] {
        exceptions.sorted { $0.date < $1.date }
    }
    private var selectedCount: Int {
        candidates.filter { $0.isSelected && !$0.alreadyExists }.count
    }
    private var likelyCount: Int { candidates.filter { $0.isLikely }.count }
    private var otherCount: Int { candidates.filter { !$0.isLikely }.count }

    private var allowedTypes: [UTType] {
        var types: [UTType] = []
        if let ics = UTType(filenameExtension: "ics") { types.append(ics) }
        if let ical = UTType("com.apple.ical.ics") { types.append(ical) }
        types.append(.data)
        return types
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "calendar.badge.checkmark")
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("School calendar")
                        .font(.system(.headline, design: .rounded))
                    Text("Mark holidays so your rotation and streaks skip them.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
            }
            .padding()
            Divider()
            Form {
                if candidates.isEmpty {
                    setupSections
                } else {
                    reviewSections
                }
            }
            .formStyle(.grouped)
            Divider()
            footer
        }
        .frame(width: 470, height: 600)
        .fileImporter(isPresented: $showFileImporter,
                      allowedContentTypes: allowedTypes,
                      allowsMultipleSelection: false) { handleImport($0) }
    }

    @ViewBuilder
    private var setupSections: some View {
        Section {
            Text("Export your school's calendar as an .ics file (most district calendars and Google/Apple Calendar can do this), then import it here. Meeter reads the all-day events and lets you choose which are no-school days.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        Section("Import") {
            Button {
                errorText = nil
                showFileImporter = true
            } label: {
                Label("Choose calendar file (.ics)…", systemImage: "square.and.arrow.down")
            }
            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(palette.danger)
            }
        }
        Section("Add a day off by hand") {
            DatePicker("Date", selection: $manualDate, displayedComponents: .date)
            Button {
                addManual()
            } label: {
                Label("Mark as no-school", systemImage: "plus.circle")
            }
        }
        Section("No-school days (\(exceptions.count))") {
            if sortedExceptions.isEmpty {
                Text("None yet — import a calendar or add one above.")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            } else {
                ForEach(sortedExceptions) { exception in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exception.date, format: .dateTime.weekday(.abbreviated).month().day().year())
                                .font(.system(.subheadline, design: .rounded))
                            if !exception.label.isEmpty {
                                Text(exception.label)
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                        Spacer()
                        Button(role: .destructive) {
                            context.delete(exception)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(palette.danger)
                        .accessibilityLabel("Remove this no-school day")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var reviewSections: some View {
        Section {
            Text("Found \(candidates.count) all-day event\(candidates.count == 1 ? "" : "s") in \(fileName ?? "the file"). Likely holidays are pre-checked — adjust anything that isn't a day off.")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        if likelyCount > 0 {
            Section("Likely no-school (\(likelyCount))") {
                ForEach($candidates) { $candidate in
                    if candidate.isLikely {
                        candidateRow($candidate)
                    }
                }
            }
        }
        if otherCount > 0 {
            Section("Other all-day events (\(otherCount))") {
                ForEach($candidates) { $candidate in
                    if !candidate.isLikely {
                        candidateRow($candidate)
                    }
                }
            }
        }
    }

    private func candidateRow(_ candidate: Binding<ImportCandidate>) -> some View {
        Toggle(isOn: candidate.isSelected) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.wrappedValue.date, format: .dateTime.weekday(.abbreviated).month().day().year())
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                    if !candidate.wrappedValue.label.isEmpty {
                        Text(candidate.wrappedValue.label)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                if candidate.wrappedValue.alreadyExists {
                    Spacer()
                    Text("Added")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(palette.success.opacity(0.18))
                        .foregroundStyle(palette.success)
                        .clipShape(Capsule())
                }
            }
        }
        .tint(palette.primary)
        .disabled(candidate.wrappedValue.alreadyExists)
    }

    @ViewBuilder
    private var footer: some View {
        HStack {
            if candidates.isEmpty {
                Spacer()
                Button("Done", action: dismiss.callAsFunction)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Back") {
                    candidates = []
                    fileName = nil
                    errorText = nil
                }
                Spacer()
                Button("Add \(selectedCount) day\(selectedCount == 1 ? "" : "s")") {
                    applySelected()
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.primary)
                .disabled(selectedCount == 0)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            errorText = error.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                errorText = "Couldn't read that file. Make sure it's a .ics calendar export."
                return
            }
            buildCandidates(from: ICSParser.parse(text))
            fileName = url.lastPathComponent
            if candidates.isEmpty {
                errorText = "No all-day events found in that file."
            }
        }
    }

    private func buildCandidates(from events: [ICSEvent]) {
        let calendar = Calendar.current
        let existingDays = Set(exceptions.map { calendar.startOfDay(for: $0.date) })
        var seen = Set<Date>()
        var built: [ImportCandidate] = []
        for event in events where event.isAllDay {
            for icsDay in event.days {
                guard let date = localDate(icsDay, calendar: calendar) else { continue }
                if seen.contains(date) { continue }
                seen.insert(date)
                let likely = ICSParser.looksLikeNoSchool(event.summary)
                let exists = existingDays.contains(date)
                built.append(ImportCandidate(date: date,
                                             label: event.summary,
                                             isLikely: likely,
                                             alreadyExists: exists,
                                             isSelected: likely && !exists))
            }
        }
        candidates = built.sorted { $0.date < $1.date }
    }

    private func applySelected() {
        let calendar = Calendar.current
        for candidate in candidates where candidate.isSelected && !candidate.alreadyExists {
            let label = candidate.label.isEmpty ? "No school" : candidate.label
            context.insert(SchoolDayException(date: calendar.startOfDay(for: candidate.date),
                                              isSchoolDay: false,
                                              label: label))
        }
        candidates = []
        fileName = nil
    }

    private func addManual() {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: manualDate)
        let existingDays = Set(exceptions.map { calendar.startOfDay(for: $0.date) })
        guard !existingDays.contains(day) else { return }
        context.insert(SchoolDayException(date: day, isSchoolDay: false, label: "No school"))
    }

    private func localDate(_ day: ICSDay, calendar: Calendar) -> Date? {
        var components = DateComponents()
        components.year = day.year
        components.month = day.month
        components.day = day.day
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
    }
}
