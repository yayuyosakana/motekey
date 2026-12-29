import Foundation

/// 絵文字データの場所。変換エンジンのパッケージに同梱されているものを読む。
public enum EmojiDictionaryLocation {
    public static func fileURL(prefix: String) -> URL {
        let version = if #available(iOS 26.4, *) {
            "E17.0"
        } else if #available(iOS 18.4, *) {
            "E16.0"
        } else {
            "E15.1"
        }
        return Bundle.main.bundleURL
            .appendingPathComponent("AzooKeyKanaKanjiConverter_KanaKanjiConverterModuleWithDefaultDictionary.bundle", isDirectory: true)
            .appendingPathComponent("EmojiDictionary", isDirectory: true)
            .appendingPathComponent("\(prefix)_\(version).txt", isDirectory: false)
    }
}
