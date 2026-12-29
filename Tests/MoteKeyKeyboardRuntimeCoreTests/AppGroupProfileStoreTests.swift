import XCTest
import MoteKeyShared
@testable import MoteKeyKeyboardRuntimeCore

final class AppGroupProfileStoreTests: XCTestCase {
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "test.keyboard.appgroup.\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        suiteName = nil
        super.tearDown()
    }

    func testLoadTextStyleProfileFromSharedSchema() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let sharedProfile = MoteKeyShared.TextStyleProfile(
            tone_profile: .init(
                summary: "丁寧で共感的",
                rules: ["先に感情へ共感"],
                details: .init(
                    ending_patterns: "〜だよ、〜ね",
                    emoji_usage: "控えめ",
                    empathy_style: "高め",
                    suggestion_style: "一案のみ",
                    message_length: "中",
                    colloquial_style: "自然"
                )
            )
        )
        defaults.set(try JSONEncoder().encode(sharedProfile), forKey: AppGroupKeys.textStyleProfileData)

        let profileStore = AppGroupProfileStore(suiteName: suiteName)
        let loaded = profileStore.loadTextStyleProfile()

        XCTAssertEqual(loaded, sharedProfile)
    }

    func testLoadRelationProfileFromSharedSchema() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        let shared = MoteKeyShared.RelationProfile(
            nickname: "はる",
            relationshipType: "wife",
            datingStartDate: Date(timeIntervalSince1970: 1_600_000_000),
            marriageDate: Date(timeIntervalSince1970: 1_700_000_000),
            birthdayMonth: 11,
            birthdayDay: 3,
            cautionNote: "平日は短文になりすぎない"
        )
        defaults.set(try JSONEncoder().encode(shared), forKey: AppGroupKeys.relationProfileData)

        let profileStore = AppGroupProfileStore(suiteName: suiteName)
        let loaded = profileStore.loadRelationProfile()

        XCTAssertEqual(loaded, shared)
    }

    func testLoadProfilesFromLegacyKeys() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.set("やわらかい", forKey: "textHabit.tone")
        defaults.set("はる", forKey: "relation.partnerName")
        defaults.set("wife", forKey: "relation.summary")

        let profileStore = AppGroupProfileStore(suiteName: suiteName)

        XCTAssertEqual(profileStore.loadTextStyleProfile().summary, "やわらかい")
        XCTAssertEqual(profileStore.loadRelationProfile().nickname, "はる")
        XCTAssertEqual(profileStore.loadRelationProfile().relationshipType, "wife")
    }

    func testPermissionCheckerUsesSharedKeys() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.set(false, forKey: AppGroupKeys.permissionFullAccessGranted)
        defaults.set(true, forKey: AppGroupKeys.permissionScreenRecordingGranted)

        let checker = AppGroupPermissionChecker(suiteName: suiteName)
        XCTAssertEqual(checker.currentPermissionIssue(), .fullAccessDenied)

        defaults.set(true, forKey: AppGroupKeys.permissionFullAccessGranted)
        defaults.set(false, forKey: AppGroupKeys.permissionScreenRecordingGranted)
        XCTAssertEqual(checker.currentPermissionIssue(), .none)
    }
}
