import Foundation

public struct FoodItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    /// 形如 20260131 的到期日，见 CalendarDay.key。
    private var expiryKey: Int
    public let addedAt: Date

    public init(id: UUID = UUID(), name: String, expiry: CalendarDay, addedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.expiryKey = expiry.key
        self.addedAt = addedAt
    }

    public var expiry: CalendarDay {
        get { CalendarDay(key: expiryKey) ?? CalendarDay(date: addedAt) }
        set { expiryKey = newValue.key }
    }

    public var displayName: String { name.isEmpty ? "未命名食品" : name }
}
