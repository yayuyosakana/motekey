import Foundation
import MoteKeyShared
#if canImport(UIKit)
import UIKit
#endif

private enum LegacyProfileKeys {
    static let tone = "textHabit.tone"
    static let endingStyle = "textHabit.endingStyle"
    static let emojiStyle = "textHabit.emojiStyle"
    static let partnerName = "relation.partnerName"
    static let relationSummary = "relation.summary"
    static let cautionNotes = "relation.cautionNotes"
}

struct FileLatestFrameLoader: LatestFrameLoading {
    let frameURL: URL
    let pasteboardName: String?
    let pasteboardType: String?

    init(
        frameURL: URL,
        pasteboardName: String? = nil,
        pasteboardType: String? = nil
    ) {
        self.frameURL = frameURL
        self.pasteboardName = pasteboardName
        self.pasteboardType = pasteboardType
    }

    func loadLatestFrameData() throws -> Data {
        if let frameData = try? Data(contentsOf: frameURL), !frameData.isEmpty {
            return frameData
        }

#if canImport(UIKit)
        if let pasteboardName,
           let pasteboardType,
           let pasteboard = UIPasteboard(name: .init(pasteboardName), create: false),
           let pasteboardData = pasteboard.data(forPasteboardType: pasteboardType),
           !pasteboardData.isEmpty {
            return pasteboardData
        }
#endif

        return try Data(contentsOf: frameURL)
    }

    func hasRecentFrame(maxAge: TimeInterval) -> Bool {
        guard maxAge > 0 else { return false }

        if let attributes = try? FileManager.default.attributesOfItem(atPath: frameURL.path),
           let modifiedAt = attributes[.modificationDate] as? Date,
           Date().timeIntervalSince(modifiedAt) <= maxAge {
            return true
        }

#if canImport(UIKit)
        if let pasteboardName,
           let pasteboardType,
           let pasteboard = UIPasteboard(name: .init(pasteboardName), create: false),
           let pasteboardData = pasteboard.data(forPasteboardType: pasteboardType),
           !pasteboardData.isEmpty {
            return true
        }
#endif

        return false
    }
}

struct InMemoryFrameLoader: LatestFrameLoading {
    let frameData: Data

    init(frameData: Data = Data([0xFF, 0xD8, 0xFF, 0xD9])) {
        self.frameData = frameData
    }

    func loadLatestFrameData() throws -> Data {
        frameData
    }

    func hasRecentFrame(maxAge: TimeInterval) -> Bool {
        !frameData.isEmpty
    }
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

final class TextDocumentComposeProxy: ComposeTextProxy {
    private let clearMarkedTextHandler: () -> Void
    private let insertHandler: (String) -> Void

    init(
        clearMarkedTextHandler: @escaping () -> Void = {},
        insertHandler: @escaping (String) -> Void
    ) {
        self.clearMarkedTextHandler = clearMarkedTextHandler
        self.insertHandler = insertHandler
    }

    func clearMarkedText() {
        clearMarkedTextHandler()
    }

    func insertText(_ text: String) {
        insertHandler(text)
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
        // 画面収録は mote+AI 押下で開始トリガーをかけるため、
        // 事前フラグだけでブロックせず実フレーム取得結果で扱う。
        return .none
    }
}
