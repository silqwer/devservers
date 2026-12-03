import Foundation

/// 앱 화면 언어. 기본은 시스템 언어를 따르고, 패널 하단에서 직접 고를 수 있다.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system = ""
    case english = "en"
    case korean = "ko"
    case japanese = "ja"
    case traditionalChinese = "zh-Hant"

    static let storageKey = "appLanguage"

    var id: String { rawValue }

    /// 메뉴에 보이는 이름. 고르는 사람이 읽을 수 있도록 각 언어는 그 언어로 쓴다.
    var nativeName: String {
        switch self {
        case .system: ""
        case .english: "English"
        case .korean: "한국어"
        case .japanese: "日本語"
        case .traditionalChinese: "繁體中文"
        }
    }

    /// 패널 하단 버튼에 새기는 짧은 표시
    var badge: String {
        switch self {
        case .system: "AUTO"
        case .english: "EN"
        case .korean: "KO"
        case .japanese: "JA"
        case .traditionalChinese: "繁中"
        }
    }

    /// SwiftUI 문구를 즉시 바꾸는 데 쓰는 로케일
    var locale: Locale {
        self == .system ? Self.systemLocale : Locale(identifier: rawValue)
    }

    /// macOS 설정의 언어 순서 중 앱이 지원하는 첫 언어.
    /// Locale.current 는 앱이 켜질 때의 언어(직전에 고른 언어일 수 있음)에 고정되므로 전역 설정을 직접 읽는다.
    private static var systemLocale: Locale {
        let systemLanguages = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLanguages"] as? [String]
            ?? Locale.preferredLanguages
        let supported = allCases.filter { $0 != .system }.map(\.rawValue)
        let best = Bundle.preferredLocalizations(from: supported, forPreferences: systemLanguages).first ?? "en"
        return Locale(identifier: best)
    }

    /// 다음 실행부터 앱 전체(시스템이 그리는 문구 포함)가 같은 언어로 뜨도록 앱 전용 언어 설정에 저장한다.
    func applyToNextLaunch() {
        if self == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([rawValue], forKey: "AppleLanguages")
        }
    }
}
