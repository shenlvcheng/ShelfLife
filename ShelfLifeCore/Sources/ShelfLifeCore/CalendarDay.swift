import Foundation

/// 不含时间和时区的公历日期，避免跨时区时到期日偏移一天。
public struct CalendarDay: Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private static var local: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    /// 日期不存在（例如 2 月 30 日）时返回 nil。
    public init?(year: Int, month: Int, day: Int) {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = Self.utc.date(from: components) else { return nil }
        let actual = Self.utc.dateComponents([.year, .month, .day], from: date)
        guard actual.year == year, actual.month == month, actual.day == day else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// 从 20260131 这样的整数还原。
    public init?(key: Int) {
        self.init(year: key / 10000, month: key / 100 % 100, day: key % 100)
    }

    /// 设备当前时区里，该时刻对应的日期。
    public init(date: Date) {
        self.init(date: date, calendar: Self.local)
    }

    private init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year!
        month = parts.month!
        day = parts.day!
    }

    public static var today: CalendarDay { CalendarDay(date: Date()) }

    public var key: Int { year * 10000 + month * 100 + day }

    /// 当地时间该日的正午。用正午可避开夏令时切换。
    public var localNoon: Date {
        Self.local.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    public var text: String { "\(year)年\(month)月\(day)日" }

    private var utcDate: Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int) -> CalendarDay {
        CalendarDay(date: Self.utc.date(byAdding: .day, value: days, to: utcDate)!, calendar: Self.utc)
    }

    /// 目标月份没有这一天时取月底，例如 1 月 31 日加 1 个月是 2 月 28 日。
    public func adding(months: Int) -> CalendarDay {
        CalendarDay(date: Self.utc.date(byAdding: .month, value: months, to: utcDate)!, calendar: Self.utc)
    }

    /// 到另一个日期的天数；对方更早时为负。
    public func days(until other: CalendarDay) -> Int {
        Self.utc.dateComponents([.day], from: utcDate, to: other.utcDate).day!
    }

    public static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool { lhs.key < rhs.key }
}
