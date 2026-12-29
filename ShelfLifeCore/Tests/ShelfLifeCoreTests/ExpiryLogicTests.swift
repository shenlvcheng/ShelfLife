import XCTest
@testable import ShelfLifeCore

final class ExpiryLogicTests: XCTestCase {
    private func day(_ key: Int) -> CalendarDay { CalendarDay(key: key)! }

    func testShelfLifeArithmetic() {
        XCTAssertEqual(ShelfLife(value: 1, unit: .month)!.expiry(from: day(20270131)), day(20270228))
        XCTAssertEqual(ShelfLife(value: 1, unit: .year)!.expiry(from: day(20280229)), day(20290228))
        XCTAssertEqual(ShelfLife(value: 45, unit: .day)!.expiry(from: day(20261201)), day(20270115))
        XCTAssertNil(ShelfLife(value: 2026, unit: .year))
    }

    func testLocalDateRoundTrip() {
        XCTAssertEqual(CalendarDay(date: day(20261229).localNoon), day(20261229))
    }

    func testFoodItemSurvivesSaving() throws {
        let item = FoodItem(name: "牛奶", expiry: day(20270131))
        let restored = try JSONDecoder().decode(FoodItem.self, from: JSONEncoder().encode(item))
        XCTAssertEqual(restored.id, item.id)
        XCTAssertEqual(restored.name, "牛奶")
        XCTAssertEqual(restored.expiry, day(20270131))
    }

    func testFreshnessBoundaries() {
        let today = day(20261229)
        XCTAssertEqual(Freshness(expiry: day(20261228), today: today), .expired)
        XCTAssertEqual(Freshness(expiry: day(20261229), today: today), .soon)
        XCTAssertEqual(Freshness(expiry: day(20270105), today: today), .soon)
        XCTAssertEqual(Freshness(expiry: day(20270106), today: today), .fresh)
    }

    func testDraftCombinesTwoPhotos() {
        var draft = ExpiryDraft()
        draft.merge(ScanResult(shelfLife: ShelfLife(value: 6, unit: .month)))
        XCTAssertNil(draft.expiry)
        draft.merge(ScanResult(production: day(20261001)))
        XCTAssertEqual(draft.expiry, day(20270401))
        XCTAssertTrue(draft.warnings(today: day(20261229)).isEmpty)
        draft.printedExpiry = day(20280401)
        XCTAssertEqual(draft.expiry, day(20280401))
        XCTAssertEqual(draft.warnings(today: day(20261229)).count, 1)
    }

    func testRemindersAreGroupedByDay() {
        let plan = ReminderPlan.make(
            items: [("牛奶", day(20261230)), ("酸奶", day(20270102))],
            from: day(20261230)
        )
        XCTAssertEqual(plan.map(\.day), [day(20261230), day(20261231), day(20270102), day(20270103)])
        XCTAssertEqual(plan[0].body, "今天到期：牛奶\n3天后到期：酸奶")
    }

    func testRemindersStayUnderSystemLimit() {
        let items = (0..<100).map { (name: "食品\($0)", expiry: day(20270101).adding(days: $0)) }
        XCTAssertEqual(ReminderPlan.make(items: items, from: day(20261229)).count, 60)
    }
}
