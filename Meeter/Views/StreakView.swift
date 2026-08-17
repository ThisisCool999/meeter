import SwiftUI
import SwiftData

struct StreakView: View {
    @Environment(\.palette) private var palette
    @Environment(\.modelContext) private var context
    @Query private var records: [DayRecord]
    @Query private var configs: [ScheduleConfig]
    @Query private var exceptions: [SchoolDayException]
    @Query private var settingsList: [AppSettings]

    private var settings: AppSettings? { settingsList.first }
    private var config: ScheduleConfig? { configs.first }

    private var result: StreakResult {
        guard let config else { return StreakResult(current: 0, longest: 0, lifetimeDaysShownUp: 0) }
        return StreakPlanner.result(records: records,
                                    config: config,
                                    exceptions: exceptions,
                                    freezesAvailable: settings?.freezesPerMonth ?? 2)
    }

    private var isDayOff: Bool {
        records.first { Calendar.current.isDate($0.date, inSameDayAs: .now) }?.markedDayOff ?? false
    }

    var body: some View {
        Group {
            if settings?.gamificationEnabled == false {
                disabled
            } else {
                active
            }
        }
        .background(palette.background)
    }

    private var disabled: some View {
        VStack(spacing: 12) {
            Image(systemName: "leaf")
                .font(.system(size: 40))
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)
            Text("Streaks are turned off")
                .font(.system(.title3, design: .rounded))
                .foregroundStyle(palette.textPrimary)
            Text("You can turn them back on anytime in Settings.")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var active: some View {
        ScrollView {
            VStack(spacing: 20) {
                plant
                HStack(spacing: 14) {
                    StatBubble(title: "Best", value: "\(result.longest)", palette: palette)
                    StatBubble(title: "Days shown up", value: "\(result.lifetimeDaysShownUp)", palette: palette)
                    StatBubble(title: "Grace days", value: "\(settings?.freezesPerMonth ?? 0)", palette: palette)
                }
                CozyCard(palette: palette) {
                    Text(message)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(palette.textPrimary)
                }
                Button {
                    StreakRecorder.setDayOff(!isDayOff, context: context)
                } label: {
                    Label(isDayOff ? "Taking today off — tap when you're back" : "Take today off (no penalty)",
                          systemImage: isDayOff ? "moon.zzz.fill" : "moon.zzz")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(palette.primary)
            }
            .padding(28)
            .frame(maxWidth: 560, alignment: .center)
            .frame(maxWidth: .infinity)
        }
    }

    private var plant: some View {
        VStack(spacing: 8) {
            Image(systemName: result.current >= 5 ? "leaf.fill" : "leaf")
                .font(.system(size: 72))
                .foregroundStyle(palette.secondary)
                .accessibilityHidden(true)
            Text("\(result.current)")
                .font(.system(size: 56, design: .rounded).weight(.bold))
                .foregroundStyle(palette.textPrimary)
            Text(result.current == 1 ? "day strong" : "days strong")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var message: String {
        switch result.current {
        case 0: return "Every garden starts with one day. Check something off and watch it grow."
        case 1...4: return "Lovely start. Weekends and days off never break your streak."
        case 5...13: return "You're building a real rhythm. Proud of you."
        default: return "Look at the little forest you've grown."
        }
    }
}
