import Foundation

public enum Freshness: Int, CaseIterable, Sendable {
    case expired, soon, fresh

    public static let soonDays = 7

    public init(expiry: CalendarDay, today: CalendarDay) {
        let days = today.days(until: expiry)
        if days < 0 {
            self = .expired
        } else if days <= Self.soonDays {
            self = .soon
        } else {
            self = .fresh
        }
    }

    public var title: String {
        switch self {
        case .expired: "已过期"
        case .soon: "快过期"
        case .fresh: "正常"
        }
    }

    public static func remainingText(expiry: CalendarDay, today: CalendarDay) -> String {
        let days = today.days(until: expiry)
        if days < 0 { return "已过期\(-days)天" }
        return days == 0 ? "今天到期" : "还有\(days)天"
    }
}
