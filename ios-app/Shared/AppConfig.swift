import Foundation

enum AppConfig {
    /// Set in the project's build settings (INSTAVOL_SCHEME and INSTAVOL_HOST).
    static var baseURL: URL {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "InstavolBaseURL") as? String,
              let url = URL(string: value) else {
            fatalError("InstavolBaseURL is missing from Info.plist")
        }
        return url
    }
}
