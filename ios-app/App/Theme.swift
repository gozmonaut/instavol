import SwiftUI

/// Paper and ink, the same colours as the website (app/globals.css).
enum Theme {
    static let paper = color(light: 0xF4F3F0, dark: 0x0D0D0D)
    static let card = color(light: 0xFFFFFF, dark: 0x181818)
    static let ink = color(light: 0x121212, dark: 0xE8E6E3)
    static let inkSecondary = color(light: 0x5A5A5A, dark: 0xA6A39E)
    static let accent = color(light: 0x326891, dark: 0x5A97C7)

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}
