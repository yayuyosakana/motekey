import MoteKeyShared
import XCTest
@testable import MoteKeyKeyboardRuntimeCore

final class NearbyAnniversariesTests: XCTestCase {
    func testBirthdayWindowIsSevenDaysOnEachSide() {
        let relation = RelationProfile.fixture(birthdayMonth: 11, birthdayDay: 10)

        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 2)), [])
        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 3)), ["誕生日まであと7日"])
        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 10, hour: 23)), ["今日が誕生日"])
        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 17)), ["誕生日は7日前"])
        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 18)), [])
    }

    func testBirthdayAcrossNewYear() {
        XCTAssertEqual(
            notes(.fixture(birthdayMonth: 1, birthdayDay: 2), on: gregorianDate(2026, 12, 30)),
            ["誕生日まであと3日"]
        )
        XCTAssertEqual(
            notes(.fixture(birthdayMonth: 12, birthdayDay: 30), on: gregorianDate(2027, 1, 2)),
            ["誕生日は3日前"]
        )
    }

    func testDatingAnniversaryCountsYearsAndSkipsTheStartItself() {
        let relation = RelationProfile.fixture(datingStartDate: gregorianDate(2023, 5, 14))

        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 5, 11)), ["付き合って3年の記念日まであと3日"])
        // 日付を選ばずに登録すると「登録した日」が入るので、0年目は記念日として扱わない。
        XCTAssertEqual(notes(relation, on: gregorianDate(2023, 5, 14)), [])
    }

    func testMarriageDateHandlesUpcomingAndPastDates() {
        let relation = RelationProfile.fixture(marriageDate: gregorianDate(2026, 11, 22))

        XCTAssertEqual(notes(relation, on: gregorianDate(2025, 11, 20)), [])
        XCTAssertEqual(notes(relation, on: gregorianDate(2026, 11, 20)), ["入籍日まであと2日"])
        XCTAssertEqual(notes(relation, on: gregorianDate(2027, 11, 22)), ["今日が入籍して1年の記念日"])
    }

    private func notes(_ relation: RelationProfile, on today: Date) -> [String] {
        NearbyAnniversaries.notes(for: relation, today: today)
    }
}
