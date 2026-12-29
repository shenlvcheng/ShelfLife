import XCTest
@testable import ShelfLifeCore

final class ExpiryParserTests: XCTestCase {
    private let today = CalendarDay(key: 20261229)!

    /// 期望值依次为生产日期、到期日、保质期；没有则为 nil。
    private func check(
        _ lines: [String], _ production: Int?, _ expiry: Int?, _ life: String?,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let result = ExpiryParser.parse(lines: lines, today: today)
        XCTAssertEqual(result.production?.key, production, "生产日期", file: file, line: line)
        XCTAssertEqual(result.expiry?.key, expiry, "到期日", file: file, line: line)
        XCTAssertEqual(result.shelfLife?.text, life, "保质期", file: file, line: line)
    }

    func testPackages() {
        // CASES-BEGIN
        check(["生产日期：2026年10月01日", "保质期：12个月"], 20261001, nil, "12个月")
        check(["生产日期:20261001", "保质期至:20270401"], 20261001, 20270401, nil)
        check(["保质期12个月", "2026.10.01"], 20261001, nil, "12个月")
        check(["保质期:18个月", "生产日期:见包装袋封口处", "20261001 08:31 A2"], 20261001, nil, "18个月")
        check(["生产日期:见瓶身", "到期日:2027/01/05"], nil, 20270105, nil)
        check(["生产日期/保质期至", "2026.10.01/2027.03.30"], 20261001, 20270330, nil)
        check(["2026-10-01", "2027-10-01"], 20261001, 20271001, nil)
        check(["2027 03 15"], nil, 20270315, nil)
        check(["2026.12.20"], 20261220, nil, nil)
        check(["2O26.1O.O1", "保质期 45 天"], 20261001, nil, "45天")
        check(["２０２６年１０月１日", "保质期：六个月"], 20261001, nil, "6个月")
        check(["保质期：十八个月"], nil, nil, "18个月")
        check(["保质期：半年"], nil, nil, "6个月")
        check(["保质期至2027年6月"], nil, 20270630, nil)
        check(["保质期:2027年1月2日"], nil, 20270102, nil)
        check(["请于2027年1月2日前食用"], nil, 20270102, nil)
        check(["EXP 12/2027"], nil, 20271231, nil)
        check(["MFG 01/10/2026", "EXP 25/12/2027"], 20261001, 20271225, nil)
        check(["BEST BEFORE 25.12.2027"], nil, 20271225, nil)
        check(["EXP20270102"], nil, 20270102, nil)
        check(["生产日期 26.10.01", "保质期 7天"], 20261001, nil, "7天")
        check(["保质期:12个月，开封后冷藏3天内饮用"], nil, nil, "12个月")
        check(["保质期 常温:3个月 冷冻(-18℃):12个月"], nil, nil, "3个月")
        check(["6901234567892", "净含量 250g", "GB/T 21732"], nil, nil, nil)
        check(["2026.02.30"], nil, nil, nil)
        check([], nil, nil, nil)
        // CASES-END
    }

    func testNotesUncertainty() {
        XCTAssertFalse(ExpiryParser.parse(lines: ["EXP 05/06/2027"], today: today).notes.isEmpty)
        XCTAssertFalse(ExpiryParser.parse(lines: ["2027.03.15"], today: today).notes.isEmpty)
        XCTAssertTrue(ExpiryParser.parse(lines: ["到期日 2027.03.15"], today: today).notes.isEmpty)
    }

    func testChineseNumbers() {
        XCTAssertEqual(ExpiryParser.chineseNumber("十"), 10)
        XCTAssertEqual(ExpiryParser.chineseNumber("十二"), 12)
        XCTAssertEqual(ExpiryParser.chineseNumber("二十"), 20)
        XCTAssertEqual(ExpiryParser.chineseNumber("三十六"), 36)
        XCTAssertNil(ExpiryParser.chineseNumber("一二"))
    }
}
