import Foundation

/// 等待用户确认的日期信息，可由多张照片逐步补全。
public struct ExpiryDraft: Equatable, Sendable {
    public var production: CalendarDay?
    public var shelfLife: ShelfLife?
    /// 包装上直接印的到期日，优先于推算值。
    public var printedExpiry: CalendarDay?

    public init(production: CalendarDay? = nil, shelfLife: ShelfLife? = nil, printedExpiry: CalendarDay? = nil) {
        self.production = production
        self.shelfLife = shelfLife
        self.printedExpiry = printedExpiry
    }

    public var calculatedExpiry: CalendarDay? {
        guard let production, let shelfLife else { return nil }
        return shelfLife.expiry(from: production)
    }

    public var expiry: CalendarDay? { printedExpiry ?? calculatedExpiry }

    /// 新照片里识别到的内容覆盖旧值，没识别到的保留。
    public mutating func merge(_ result: ScanResult) {
        production = result.production ?? production
        shelfLife = result.shelfLife ?? shelfLife
        printedExpiry = result.expiry ?? printedExpiry
    }

    public func warnings(today: CalendarDay) -> [String] {
        var warnings: [String] = []
        if let production, production > today {
            warnings.append("生产日期在今天之后，请核对。")
        }
        if let production, let expiry, expiry < production {
            warnings.append("到期日早于生产日期，请核对。")
        }
        if let printedExpiry, let calculatedExpiry, abs(printedExpiry.days(until: calculatedExpiry)) > 3 {
            warnings.append("印刷的到期日与推算结果（\(calculatedExpiry.text)）不一致，请核对。")
        }
        return warnings
    }
}
