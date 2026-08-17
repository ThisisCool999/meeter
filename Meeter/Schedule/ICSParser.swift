import Foundation

struct ICSDay: Equatable, Hashable {
    var year: Int
    var month: Int
    var day: Int
}

struct ICSEvent: Equatable {
    var summary: String
    var isAllDay: Bool
    var days: [ICSDay]
}

enum ICSParser {
    static func parse(_ text: String) -> [ICSEvent] {
        let lines = unfold(text)
        var events: [ICSEvent] = []
        var inEvent = false
        var summary = ""
        var startToken: String?
        var endToken: String?
        var startIsDate = false

        for line in lines {
            let upper = line.uppercased()
            if upper == "BEGIN:VEVENT" {
                inEvent = true
                summary = ""
                startToken = nil
                endToken = nil
                startIsDate = false
                continue
            }
            if upper == "END:VEVENT" {
                if let event = makeEvent(summary: summary, startToken: startToken, endToken: endToken, startIsDate: startIsDate) {
                    events.append(event)
                }
                inEvent = false
                continue
            }
            guard inEvent else { continue }

            let property = splitProperty(line)
            switch property.name {
            case "SUMMARY":
                summary = unescape(property.value)
            case "DTSTART":
                startToken = property.value
                startIsDate = property.params.uppercased().split(whereSeparator: { $0 == ";" || $0 == "," }).contains("VALUE=DATE") || (!property.value.contains("T") && digitCount(property.value) == 8)
            case "DTEND":
                endToken = property.value
            default:
                break
            }
        }
        return events
    }

    static func looksLikeNoSchool(_ summary: String) -> Bool {
        let lower = summary.lowercased()
        return noSchoolKeywords.contains { lower.contains($0) }
    }

    static let noSchoolKeywords = [
        "no school", "no classes", "no class", "holiday", "break", "vacation",
        "recess", "closed", "closure", "day off", "teacher work", "workday",
        "work day", "in-service", "inservice", "in service", "staff development",
        "professional development", "pd day", "non-attendance", "non attendance",
        "thanksgiving", "memorial day", "labor day", "independence", "juneteenth",
        "veterans day", "presidents", "mlk", "martin luther king", "new year",
        "christmas", "good friday"
    ]

    private static func makeEvent(summary: String, startToken: String?, endToken: String?, startIsDate: Bool) -> ICSEvent? {
        guard let startToken, let start = day(from: startToken) else { return nil }
        var days: [ICSDay] = [start]
        if startIsDate, let endToken, let end = day(from: endToken) {
            days = expand(from: start, toExclusive: end)
        }
        return ICSEvent(summary: summary, isAllDay: startIsDate, days: days)
    }

    static func unfold(_ text: String) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var result: [String] = []
        for piece in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(piece)
            if let first = line.first, first == " " || first == "\t", !result.isEmpty {
                result[result.count - 1] += String(line.dropFirst())
            } else {
                result.append(line)
            }
        }
        return result
    }

    private static func splitProperty(_ line: String) -> (name: String, params: String, value: String) {
        guard let colon = line.firstIndex(of: ":") else { return (line.uppercased(), "", "") }
        let lhs = String(line[line.startIndex..<colon])
        let value = String(line[line.index(after: colon)...])
        if let semicolon = lhs.firstIndex(of: ";") {
            let name = String(lhs[lhs.startIndex..<semicolon]).uppercased()
            let params = String(lhs[lhs.index(after: semicolon)...]).uppercased()
            return (name, params, value)
        }
        return (lhs.uppercased(), "", value)
    }

    static func day(from token: String) -> ICSDay? {
        let datePart = token.split(separator: "T").first.map(String.init) ?? token
        let digits = Array(datePart.filter { $0.isNumber })
        guard digits.count >= 8,
              let year = Int(String(digits[0..<4])),
              let month = Int(String(digits[4..<6])),
              let day = Int(String(digits[6..<8])),
              month >= 1, month <= 12, day >= 1, day <= daysIn(month: month, year: year) else { return nil }
        return ICSDay(year: year, month: month, day: day)
    }

    private static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12: return 31
        case 4, 6, 9, 11: return 30
        case 2:
            let leap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
            return leap ? 29 : 28
        default: return 0
        }
    }

    static func expand(from start: ICSDay, toExclusive end: ICSDay) -> [ICSDay] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        guard let startDate = calendar.date(from: DateComponents(year: start.year, month: start.month, day: start.day)),
              let endDate = calendar.date(from: DateComponents(year: end.year, month: end.month, day: end.day)),
              endDate > startDate else { return [start] }
        var result: [ICSDay] = []
        var cursor = startDate
        var guardrail = 0
        while cursor < endDate && guardrail < 400 {
            let parts = calendar.dateComponents([.year, .month, .day], from: cursor)
            if let year = parts.year, let month = parts.month, let day = parts.day {
                result.append(ICSDay(year: year, month: month, day: day))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            guardrail += 1
        }
        return result.isEmpty ? [start] : result
    }

    private static func digitCount(_ string: String) -> Int {
        string.reduce(0) { $1.isNumber ? $0 + 1 : $0 }
    }

    private static func unescape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "\\n", with: " ")
            .replacingOccurrences(of: "\\N", with: " ")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
            .trimmingCharacters(in: .whitespaces)
    }
}
