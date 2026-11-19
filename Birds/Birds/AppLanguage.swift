import Foundation

/// UI-language resolution for the multilingual build （泉 2026-11-19:
/// the app ships in multiple regions and covers the world's major
/// languages; Chinese is only one of them).
///
/// UI strings follow the system language through
/// `Localizable.xcstrings`. Catalogue data follows the same choice:
/// species common names come from the datapack `names` table (IOC
/// World Bird List v15.2, 46 languages), resolved in BirdDatabase.
enum AppLanguage {
    /// The localization the app bundle resolved for this launch
    /// (e.g. "zh-Hans", "en", "ja", "pt-BR").
    static var uiCode: String { Bundle.main.preferredLocalizations.first ?? "en" }

    static var isChinese: Bool { uiCode.hasPrefix("zh") }

    /// Datapack `names.lang` code matching the UI language.
    /// Portuguese uses the IOC lusophone list (broadest coverage:
    /// 10,857 species vs 10,713 for pt-PT).
    static var packNameLang: String {
        let code = uiCode
        if code.hasPrefix("zh") {
            let traditional = code.contains("Hant") || code.contains("TW") || code.contains("HK")
            return traditional ? "zh-Hant" : "zh-Hans"
        }
        if code.hasPrefix("pt") { return "pt-x-lusophone" }
        // The names table codes Norwegian as "no"; iOS reports nb/nn.
        if code.hasPrefix("nb") || code.hasPrefix("nn") || code.hasPrefix("no") { return "no" }
        for prefix in ["en", "ja", "ko", "es", "fr", "de", "ru", "it",
                       "nl", "sv", "da", "pl", "uk", "hr", "tr", "cs",
                       "ca", "fi", "lt", "sr", "hu", "et", "sk"] where code.hasPrefix(prefix) {
            return prefix
        }
        return "en"
    }
}
