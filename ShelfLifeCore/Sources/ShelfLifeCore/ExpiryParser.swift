import Foundation

public struct ScanResult: Equatable, Sendable {
    public var production: CalendarDay?
    public var expiry: CalendarDay?
    public var shelfLife: ShelfLife?
    /// 需要用户留意的不确定之处。
    public var notes: [String] = []

    public var isEmpty: Bool { production == nil && expiry == nil && shelfLife == nil }
}

/// 从包装文字中找出生产日期、到期日和保质期时长。
public enum ExpiryParser {
    public static func parse(lines: [String], today: CalendarDay) -> ScanResult {
        let text = normalize(lines.joined(separator: "\n"))
        let lives = findShelfLives(in: text)
        var dates = findDates(in: text, today: today)
        assignLabels(findLabels(in: text, lives: lives), to: &dates)

        var result = ScanResult()
        result.shelfLife = lives.map(\.life).min { $0.approximateDays < $1.approximateDays }
        if Set(lives.map(\.life.approximateDays)).count > 1 {
            result.notes.append("包装上有多个保质期，已选最短的，请按储存方式核对。")
        }

        var production = dates.first { $0.role == .production }
        var expiry = dates.first { $0.role == .expiry }
        var unlabeled = dates.filter { $0.role == nil }.sorted { $0.firstDay < $1.firstDay }

        if production == nil, expiry == nil, let first = unlabeled.first, let last = unlabeled.last {
            if first.firstDay < last.firstDay {
                production = first
                expiry = last
                result.notes.append("日期没有标注，已把较早的当作生产日期。")
            } else if result.shelfLife != nil, first.firstDay <= today {
                production = first
            } else if first.firstDay > today {
                expiry = first
                result.notes.append("日期没有标注，已当作到期日。")
            } else {
                production = first
                result.notes.append("日期没有标注，已当作生产日期。")
            }
            unlabeled = []
        }
        if expiry == nil, let known = production {
            expiry = unlabeled.last { $0.firstDay > known.firstDay }
        }
        if production == nil, let known = expiry {
            production = unlabeled.first { $0.firstDay < known.firstDay }
        }

        result.production = production?.firstDay
        result.expiry = expiry?.lastDay
        if [production, expiry].contains(where: { $0?.isAmbiguous == true }) {
            result.notes.append("年月日的顺序可能有歧义，请核对。")
        }
        return result
    }

    // MARK: - 文字规整

    static func normalize(_ raw: String) -> String {
        var text = raw.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? raw
        // 喷码里的 0 常被认成字母 O；只在明显处于日期中间时替换。
        text = replace(#"(?<=[0-9])[Oo](?=[0-9./年月日-])"#, in: text, with: "0")
        text = replace(#"(?<=[0-9][./年月-])[Oo](?=[0-9])"#, in: text, with: "0")
        return text
    }

    // MARK: - 日期

    enum Role { case production, expiry }

    struct FoundDate {
        let range: NSRange
        let firstDay: CalendarDay
        /// 只印到月份时是当月最后一天，否则与 firstDay 相同。
        let lastDay: CalendarDay
        let isAmbiguous: Bool
        var role: Role?
    }

    private enum Order { case ymd, shortYmd, dmy, ym, my }

    private static let datePatterns: [(Order, String)] = [
        (.ymd, #"(?<![0-9])(20[0-9]{2}) *[年./\- ] *([0-9]{1,2}) *[月./\- ] *([0-9]{1,2})(?![0-9])(?! *(?:天|个))日?"#),
        (.ymd, #"(?<![0-9])(20[0-9]{2})([0-9]{2})([0-9]{2})(?![0-9])"#),
        (.dmy, #"(?<![0-9./-])([0-9]{1,2}) *[./-] *([0-9]{1,2}) *[./-] *(20[0-9]{2})(?![0-9])"#),
        (.shortYmd, #"(?<![0-9./-])(2[0-9]) *[年./-] *([0-9]{1,2}) *[月./-] *([0-9]{1,2})(?![0-9./-])日?"#),
        (.ym, #"(?<![0-9])(20[0-9]{2}) *[年./-] *([0-9]{1,2})(?![0-9./月-])"#),
        (.ym, #"(?<![0-9])(20[0-9]{2}) *年 *([0-9]{1,2}) *月(?! *[0-9])"#),
        (.my, #"(?<![0-9./-])([0-9]{1,2}) *[./-] *(20[0-9]{2})(?![0-9./-])"#),
    ]

    static func findDates(in text: String, today: CalendarDay) -> [FoundDate] {
        var found: [FoundDate] = []
        for (order, pattern) in datePatterns {
            for match in matches(pattern, in: text) {
                guard !found.contains(where: { NSIntersectionRange($0.range, match.range).length > 0 }) else { continue }
                let numbers = (1..<match.numberOfRanges).compactMap { Int(substring(text, match.range(at: $0))) }
                guard let date = makeDate(order, numbers, range: match.range),
                      abs(date.firstDay.year - today.year) <= 10 else { continue }
                found.append(date)
            }
        }
        found.sort { $0.range.location < $1.range.location }
        // "请于某日前食用"
        for index in found.indices {
            let end = NSMaxRange(found[index].range)
            let following = (text as NSString).substring(from: end).prefix(3).trimmingCharacters(in: .whitespaces)
            if following.hasPrefix("前") || following.hasPrefix("之前") {
                found[index].role = .expiry
            }
        }
        return found
    }

    private static func makeDate(_ order: Order, _ n: [Int], range: NSRange) -> FoundDate? {
        switch order {
        case .ymd, .shortYmd:
            let year = order == .ymd ? n[0] : 2000 + n[0]
            guard let day = CalendarDay(year: year, month: n[1], day: n[2]) else { return nil }
            return FoundDate(range: range, firstDay: day, lastDay: day, isAmbiguous: order == .shortYmd)
        case .dmy:
            // 默认日/月/年；第二个数大于 12 时只能是月/日/年。
            let (month, dayNumber) = n[1] > 12 ? (n[0], n[1]) : (n[1], n[0])
            guard let day = CalendarDay(year: n[2], month: month, day: dayNumber) else { return nil }
            return FoundDate(range: range, firstDay: day, lastDay: day,
                             isAmbiguous: n[0] <= 12 && n[1] <= 12 && n[0] != n[1])
        case .ym, .my:
            let (year, month) = order == .ym ? (n[0], n[1]) : (n[1], n[0])
            guard let first = CalendarDay(year: year, month: month, day: 1) else { return nil }
            return FoundDate(range: range, firstDay: first, lastDay: first.adding(months: 1).adding(days: -1),
                             isAmbiguous: false)
        }
    }

    // MARK: - 标签

    struct Label {
        let range: NSRange
        let role: Role
    }

    private static let productionLabel =
        #"生[产產]日期|制造日期|製造日期|包装日期|灌装日期|(?<![A-Z])(?:MFG|MFD|PROD)(?![A-Z])"#
    private static let expiryLabel =
        #"保[质質]期(?:至|到期日|到)?|到期日期?|有效期[至限]?|有效日期|此日期前|限用日期|[赏賞]味期限|消[费費]期限|(?<![A-Z])(?:EXP(?:IRY|IRES)?|BBE?|BEST BEFORE|USE BY)(?![A-Z])"#

    static func findLabels(in text: String, lives: [FoundLife]) -> [Label] {
        let production = matches(productionLabel, in: text).map { Label(range: $0.range, role: .production) }
        let expiry = matches(expiryLabel, in: text).map { Label(range: $0.range, role: .expiry) }
            // "保质期 12 个月"里的"保质期"说的是时长，不是到期日。
            .filter { label in !lives.contains { $0.range.location == label.range.location } }
        return (production + expiry)
            .filter { label in
                // "生产日期：见包装"没有给出日期。
                let rest = (text as NSString).substring(from: NSMaxRange(label.range)).prefix(3)
                return !rest.contains("见") && !rest.contains("見")
            }
            .sorted { $0.range.location < $1.range.location }
    }

    private static let maximumLabelDistance = 40

    /// 把标签分配给紧随其后的日期；"生产日期/到期日"连写后跟两个日期时按顺序对应。
    static func assignLabels(_ labels: [Label], to dates: inout [FoundDate]) {
        var index = 0
        while index < dates.count {
            let start = dates[index].range.location
            let previousEnd = index > 0 ? NSMaxRange(dates[index - 1].range) : 0
            let nearby = labels.filter {
                $0.range.location >= previousEnd && NSMaxRange($0.range) <= start
                    && start - NSMaxRange($0.range) <= maximumLabelDistance
            }
            let next = index + 1
            if nearby.count >= 2, next < dates.count,
               nearby[nearby.count - 2].role != nearby[nearby.count - 1].role,
               !labels.contains(where: { $0.range.location > start && $0.range.location < dates[next].range.location }) {
                dates[index].role = nearby[nearby.count - 2].role
                dates[next].role = nearby[nearby.count - 1].role
                index += 2
                continue
            }
            if dates[index].role == nil { dates[index].role = nearby.last?.role }
            index += 1
        }
    }

    // MARK: - 保质期时长

    struct FoundLife {
        let range: NSRange
        let life: ShelfLife
    }

    private static let lifePatterns = [
        #"(?:保[质質]期|保存期限)[^0-9一二两三四五六七八九十半]{0,12}([0-9]{1,4}|[一二两三四五六七八九十]{1,3}|半) *([个個] *月|天|日|月(?![0-9])|年(?![0-9]))"#,
        #"(?:常温|冷藏|冷冻)[^\n一-龥]{0,16}?(?<![0-9])([0-9]{1,4}) *(个 *月|天|年)"#,
        #"SHELF *LIFE[^0-9]{0,12}([0-9]{1,4}) *(DAY|MONTH|YEAR)"#,
    ]

    static func findShelfLives(in text: String) -> [FoundLife] {
        var found: [FoundLife] = []
        for pattern in lifePatterns {
            for match in matches(pattern, in: text) {
                guard !found.contains(where: { NSIntersectionRange($0.range, match.range).length > 0 }) else { continue }
                // "开封后冷藏 3 天"不是整包的保质期。
                let start = max(0, match.range.location - 6)
                let before = substring(text, NSRange(location: start, length: match.range.location - start))
                guard !before.contains("开封"), !substring(text, match.range).contains("开封"),
                      let life = makeLife(number: substring(text, match.range(at: 1)),
                                          unit: substring(text, match.range(at: 2)).uppercased()) else { continue }
                found.append(FoundLife(range: match.range, life: life))
            }
        }
        return found
    }

    private static func makeLife(number: String, unit: String) -> ShelfLife? {
        let kind: ShelfLife.Unit
        if unit.hasSuffix("月") || unit == "MONTH" {
            kind = .month
        } else if unit == "年" || unit == "YEAR" {
            kind = .year
        } else {
            kind = .day
        }
        if number == "半" { return kind == .year ? ShelfLife(value: 6, unit: .month) : nil }
        guard let value = Int(number) ?? chineseNumber(number) else { return nil }
        return ShelfLife(value: value, unit: kind)
    }

    /// 解析一到九十九的中文数字。
    static func chineseNumber(_ text: String) -> Int? {
        let digits: [Character: Int] = [
            "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9,
        ]
        let characters = Array(text)
        guard let ten = characters.firstIndex(of: "十") else {
            return characters.count == 1 ? digits[characters[0]] : nil
        }
        guard ten <= 1, characters.count <= ten + 2 else { return nil }
        let tens = ten == 0 ? 1 : digits[characters[0]]
        let ones = characters.count == ten + 1 ? 0 : digits[characters[ten + 1]]
        guard let tens, let ones else { return nil }
        return tens * 10 + ones
    }

    // MARK: - 正则

    private static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        let regex = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        return regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    private static func replace(_ pattern: String, in text: String, with replacement: String) -> String {
        text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
    }

    private static func substring(_ text: String, _ range: NSRange) -> String {
        (text as NSString).substring(with: range)
    }
}
