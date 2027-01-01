import Foundation

// The date sections of the list, the same as lib/dateGroups.ts: weeks start on Monday, days are Amsterdam days.

private let amsterdam: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    calendar.locale = Locale(identifier: "nl_NL")
    return calendar
}()

func dateGroupLabel(_ date: Date, now: Date) -> String {
    let day = amsterdam.startOfDay(for: date)
    let today = amsterdam.startOfDay(for: now)
    let daysAgo = amsterdam.dateComponents([.day], from: day, to: today).day ?? 0
    // Days since this week's Monday: 0 on Monday, 6 on Sunday.
    let sinceMonday = (amsterdam.component(.weekday, from: today) + 5) % 7

    if daysAgo <= 0 { return "Vandaag" }
    if daysAgo == 1 { return "Gisteren" }
    if daysAgo <= sinceMonday { return "Eerder deze week" }
    if daysAgo <= sinceMonday + 7 { return "Vorige week" }
    let then = amsterdam.dateComponents([.year, .month], from: day)
    let current = amsterdam.dateComponents([.year, .month], from: today)
    if then == current { return "Eerder deze maand" }

    let name = amsterdam.standaloneMonthSymbols[then.month! - 1]
    let label = name.prefix(1).uppercased() + name.dropFirst()
    return then.year == current.year ? label : "\(label) \(then.year!)"
}

/// Groups consecutive items (already sorted newest first) under their date label.
func groupByDate(_ items: [Item], now: Date) -> [(label: String, items: [Item])] {
    var groups: [(label: String, items: [Item])] = []
    for item in items {
        let label = dateGroupLabel(item.createdAt, now: now)
        if groups.last?.label == label {
            groups[groups.count - 1].items.append(item)
        } else {
            groups.append((label, [item]))
        }
    }
    return groups
}
