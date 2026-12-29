import Foundation

public struct ShelfLife: Hashable, Sendable {
    public enum Unit: String, CaseIterable, Sendable {
        case day, month, year

        public var title: String {
            switch self {
            case .day: "天"
            case .month: "个月"
            case .year: "年"
            }
        }

        public var maximum: Int {
            switch self {
            case .day: 3650
            case .month: 120
            case .year: 10
            }
        }
    }

    public var value: Int
    public var unit: Unit

    /// 超出合理范围时返回 nil，例如把年份 2026 误认成"2026 年"的时长。
    public init?(value: Int, unit: Unit) {
        guard (1...unit.maximum).contains(value) else { return nil }
        self.value = value
        self.unit = unit
    }

    public var text: String { "\(value)\(unit.title)" }

    public func expiry(from production: CalendarDay) -> CalendarDay {
        switch unit {
        case .day: production.adding(days: value)
        case .month: production.adding(months: value)
        case .year: production.adding(months: value * 12)
        }
    }

    var approximateDays: Int {
        switch unit {
        case .day: value
        case .month: value * 30
        case .year: value * 365
        }
    }
}
