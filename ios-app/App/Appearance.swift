import SwiftUI

/// Light or dark, following the device unless chosen otherwise; remembered on this device.
enum Appearance: String, CaseIterable {
    case auto, light, dark

    static let key = "appearance"

    var label: String {
        switch self {
        case .auto: "Automatisch"
        case .light: "Licht"
        case .dark: "Donker"
        }
    }

    var style: UIUserInterfaceStyle {
        switch self {
        case .auto: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// On the window, so that sheets, the web reader and the in-app Safari follow too.
    @MainActor func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}
