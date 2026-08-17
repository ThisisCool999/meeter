import SwiftUI
import SwiftData

struct ScheduleSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppActions.self) private var actions
    @Query private var configs: [ScheduleConfig]
    @Query private var settingsList: [AppSettings]
    @Query private var exceptions: [SchoolDayException]

    let palette: Palette
    var forced: Bool = false

    @State private var greetingName = ""
    @State private var system: ScheduleSystem = .abRotation
    @State private var cycleLength = 2
    @State private var dayTypeNames: [String] = ["A", "B"]
    @State private var weekendsOff = true
    @State private var anchorDate = Date()
    @State private var didLoad = false

    private var config: ScheduleConfig? { configs.first }
    private var settings: AppSettings? { settingsList.first }

    private var editableNames: [String] {
        switch system {
        case .weekly: return []
        case .abRotation: return Array(dayTypeNames.prefix(2))
        case .cycle: return Array(dayTypeNames.prefix(cycleLength))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .font(.title2)
                    .foregroundStyle(palette.primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Set up your schedule")
                        .font(.system(.headline, design: .rounded))
                    Text("Tell Meeter how your school days work — you can change this anytime.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
            }
            .padding()
            Divider()
            Form {
                Section("You") {
                    MacTextField(placeholder: "What should I call you?", text: $greetingName, bordered: true)
                }
                Section("How your schedule works") {
                    Picker("Schedule type", selection: $system) {
                        ForEach(ScheduleSystem.allCases) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                }
                if system == .cycle {
                    Section("Cycle length") {
                        Stepper("\(cycleLength) day types", value: $cycleLength, in: 2...8)
                    }
                }
                if !editableNames.isEmpty {
                    Section(system == .abRotation ? "Name your two days" : "Name your days") {
                        ForEach(Array(editableNames.enumerated()), id: \.offset) { index, _ in
                            MacTextField(placeholder: "Day \(index + 1)", text: nameBinding(index), bordered: true)
                        }
                    }
                    Section("When it starts") {
                        DatePicker("First \(firstDayName) day of the term",
                                   selection: $anchorDate,
                                   displayedComponents: .date)
                        Text("Pick a day you know is a \(firstDayName) day — Meeter counts forward from there, skipping days off.")
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                Section("Weekends") {
                    Toggle("No school on weekends", isOn: $weekendsOff)
                }
                Section("Next 7 days (preview)") {
                    ForEach(previewDays, id: \.date) { day in
                        HStack {
                            Text(day.date, format: .dateTime.weekday(.wide).month().day())
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Text(day.label)
                                .font(.system(.subheadline, design: .rounded).weight(.medium))
                                .foregroundStyle(day.isSchool ? palette.primary : palette.textSecondary)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                if !forced {
                    Button("Cancel", action: dismiss.callAsFunction)
                }
                Button(forced ? "Get started" : "Save", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.primary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: forced ? nil : 480, height: forced ? nil : 640)
        .background(palette.background)
        .onAppear(perform: load)
        .onChange(of: cycleLength) { _, _ in resizeNames() }
        .onChange(of: system) { _, _ in resizeNames() }
    }

    private var firstDayName: String {
        editableNames.first.map { $0.isEmpty ? "first" : $0 } ?? "first"
    }

    private struct PreviewDay {
        let date: Date
        let label: String
        let isSchool: Bool
    }

    private var previewDays: [PreviewDay] {
        let calendar = Calendar.current
        let spec = ScheduleSpec(system: system,
                                cycleLength: cycleLength,
                                anchorDate: anchorDate,
                                dayTypeNames: paddedNames,
                                weekendsOff: weekendsOff)
        let specExceptions = ScheduleAdapter.exceptions(from: exceptions)
        let today = calendar.startOfDay(for: .now)
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let resolution = ScheduleEngine.resolve(date: date, spec: spec, exceptions: specExceptions, calendar: calendar)
            if !resolution.isSchoolDay {
                return PreviewDay(date: date, label: "No school", isSchool: false)
            }
            let name = resolution.dayTypeName ?? "School day"
            return PreviewDay(date: date, label: name, isSchool: true)
        }
    }

    private var paddedNames: [String] {
        switch system {
        case .weekly:
            return dayTypeNames
        case .abRotation:
            var names = Array(dayTypeNames.prefix(2))
            while names.count < 2 { names.append(names.count == 0 ? "A" : "B") }
            return names
        case .cycle:
            var names = Array(dayTypeNames.prefix(cycleLength))
            while names.count < cycleLength { names.append("Day \(names.count + 1)") }
            return names
        }
    }

    private func nameBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < dayTypeNames.count ? dayTypeNames[index] : "" },
            set: { newValue in
                while dayTypeNames.count <= index { dayTypeNames.append("") }
                dayTypeNames[index] = newValue
            }
        )
    }

    private func resizeNames() {
        switch system {
        case .weekly:
            break
        case .abRotation:
            if dayTypeNames.count < 2 {
                let defaults = ["A", "B"]
                while dayTypeNames.count < 2 { dayTypeNames.append(defaults[dayTypeNames.count]) }
            }
        case .cycle:
            if dayTypeNames.count < cycleLength {
                while dayTypeNames.count < cycleLength { dayTypeNames.append("Day \(dayTypeNames.count + 1)") }
            } else if dayTypeNames.count > cycleLength {
                dayTypeNames = Array(dayTypeNames.prefix(cycleLength))
            }
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        greetingName = settings?.greetingName ?? ""
        if let config {
            system = config.system
            cycleLength = max(2, config.cycleLength)
            dayTypeNames = config.dayTypeNames.isEmpty ? ["A", "B"] : config.dayTypeNames
            weekendsOff = config.weekendsOff
            anchorDate = config.anchorDate
        }
        resizeNames()
    }

    private func save() {
        let target = config ?? {
            let created = ScheduleConfig()
            context.insert(created)
            return created
        }()
        target.system = system
        target.cycleLength = cycleLength
        target.dayTypeNames = paddedNames
        target.weekendsOff = weekendsOff
        target.anchorDate = Calendar.current.startOfDay(for: anchorDate)
        let appSettings = settings ?? {
            let created = AppSettings()
            context.insert(created)
            return created
        }()
        appSettings.greetingName = greetingName.trimmingCharacters(in: .whitespaces)
        appSettings.hasOnboarded = true
        actions.showWelcome = false
        dismiss()
    }
}
