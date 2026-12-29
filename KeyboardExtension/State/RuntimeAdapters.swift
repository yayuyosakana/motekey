import Foundation
import MoteKeyShared

private enum LegacyProfileKeys {
    static let tone = "textHabit.tone"
    static let endingStyle = "textHabit.endingStyle"
    static let emojiStyle = "textHabit.emojiStyle"
    static let partnerName = "relation.partnerName"
    static let relationSummary = "relation.summary"
    static let cautionNotes = "relation.cautionNotes"
}

struct InMemoryProfileStore: ProfileStore {
    let textStyleProfile: TextStyleProfile
    let relationProfile: RelationProfile

    func loadTextStyleProfile() -> TextStyleProfile {
        textStyleProfile
    }

    func loadRelationProfile() -> RelationProfile {
        relationProfile
    }
}

struct AppGroupProfileStore: ProfileStore {
    private let defaults: UserDefaults

    init(suiteName: String) {
        self.defaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    func loadTextStyleProfile() -> TextStyleProfile {
        if let profile = decode(TextStyleProfile.self, forKey: AppGroupKeys.textStyleProfileData) {
            return profile
        }

        // JSON 保存より前の版が書いた個別キー
        return TextStyleProfile(
            tone_profile: .init(
                summary: string(LegacyProfileKeys.tone) ?? string(AppGroupKeys.textStyleSummary) ?? "",
                rules: [],
                details: .init(
                    ending_patterns: string(LegacyProfileKeys.endingStyle) ?? "",
                    emoji_usage: string(LegacyProfileKeys.emojiStyle) ?? "",
                    empathy_style: "",
                    suggestion_style: "",
                    message_length: "",
                    colloquial_style: ""
                )
            )
        )
    }

    func loadRelationProfile() -> RelationProfile {
        if let profile = decode(RelationProfile.self, forKey: AppGroupKeys.relationProfileData) {
            return profile
        }

        // JSON 保存より前の版が書いた個別キー（日付は保存されていない）
        return RelationProfile(
            nickname: string(LegacyProfileKeys.partnerName) ?? "",
            relationshipType: string(LegacyProfileKeys.relationSummary) ?? "",
            datingStartDate: nil,
            marriageDate: nil,
            birthdayMonth: nil,
            birthdayDay: nil,
            cautionNote: string(LegacyProfileKeys.cautionNotes) ?? ""
        )
    }

    private func decode<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func string(_ key: String) -> String? {
        defaults.string(forKey: key)
    }
}

struct StaticPermissionChecker: PermissionChecking {
    let issue: PermissionIssue

    init(issue: PermissionIssue = .none) {
        self.issue = issue
    }

    func currentPermissionIssue() -> PermissionIssue {
        issue
    }
}

struct AppGroupPermissionChecker: PermissionChecking {
    private let defaults: UserDefaults
    private let fullAccessProvider: (() -> Bool)?

    init(
        suiteName: String,
        fullAccessProvider: (() -> Bool)? = nil
    ) {
        self.defaults = UserDefaults(suiteName: suiteName) ?? .standard
        self.fullAccessProvider = fullAccessProvider
    }

    func currentPermissionIssue() -> PermissionIssue {
        let hasFullAccess = fullAccessProvider?()
            ?? (defaults.object(forKey: AppGroupKeys.permissionFullAccessGranted) as? Bool ?? true)

        if !hasFullAccess {
            return .fullAccessDenied
        }
        return .none
    }
}
