import Foundation

public struct Reminder: Equatable, Sendable {
    public let day: CalendarDay
    public let body: String
}

/// 把同一天要提醒的食品合并成一条通知。
public enum ReminderPlan {
    /// 提前 7 天、3 天、当天，以及过期后第 1 天。
    static let offsets = [-1, 0, 3, 7]
    /// iOS 每个 App 最多保留 64 条待发通知。
    static let limit = 60

    public static func make(
        items: [(name: String, expiry: CalendarDay)],
        from firstDay: CalendarDay
    ) -> [Reminder] {
        var byDay: [CalendarDay: [Int: [String]]] = [:]
        for item in items {
            for offset in offsets {
                let day = item.expiry.adding(days: -offset)
                guard day >= firstDay else { continue }
                byDay[day, default: [:]][offset, default: []].append(item.name)
            }
        }
        return byDay.keys.sorted().prefix(limit).map { day in
            let groups = byDay[day]!
            let body = groups.keys.sorted()
                .map { "\(title(for: $0))：\(groups[$0]!.joined(separator: "、"))" }
                .joined(separator: "\n")
            return Reminder(day: day, body: body)
        }
    }

    private static func title(for offset: Int) -> String {
        switch offset {
        case ..<0: "已过期，别吃了"
        case 0: "今天到期"
        default: "\(offset)天后到期"
        }
    }
}
