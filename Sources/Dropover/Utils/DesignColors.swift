import SwiftUI

// MARK: - Dynamic NSColor helper
extension NSColor {
    convenience init(light: NSColor, dark: NSColor) {
        self.init(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        }
    }
}

// MARK: - Design Colors (adapts to light/dark mode)
extension Color {
    // Card background
    static let cardBackground = Color(nsColor: NSColor(
        light: NSColor(red: 245/255, green: 245/255, blue: 247/255, alpha: 1),   // #F5F5F7
        dark:  NSColor(red: 69/255,  green: 71/255,  blue: 75/255,  alpha: 1)    // #45474B
    ))

    // Button circle background
    static let buttonCircle = Color(nsColor: NSColor(
        light: NSColor(red: 229/255, green: 229/255, blue: 234/255, alpha: 1),   // #E5E5EA
        dark:  NSColor(red: 116/255, green: 118/255, blue: 124/255, alpha: 1)    // #74767C
    ))

    // Button icon foreground (on buttonCircle)
    static let buttonIcon = Color(nsColor: NSColor(
        light: NSColor(red: 44/255,  green: 44/255,  blue: 46/255,  alpha: 0.55),   // dark
        dark:  NSColor(red: 229/255, green: 229/255, blue: 234/255, alpha: 0.85)    // light
    ))

    // Bottom bar background
    static let bottomBarBg = Color(nsColor: NSColor(
        light: NSColor(red: 255/255, green: 255/255, blue: 255/255, alpha: 1),   // white
        dark:  NSColor(red: 99/255,  green: 99/255,  blue: 102/255, alpha: 1)    // #636366
    ))

    // Primary text
    static let primaryText = Color(nsColor: NSColor(
        light: NSColor(red: 44/255,  green: 44/255,  blue: 46/255,  alpha: 1),   // #2C2C2E
        dark:  NSColor(red: 229/255, green: 229/255, blue: 234/255, alpha: 1)    // #E5E5EA
    ))

    // Secondary text
    static let secondaryText = Color(nsColor: NSColor(
        light: NSColor(red: 142/255, green: 145/255, blue: 150/255, alpha: 1),   // #8E9196
        dark:  NSColor(red: 152/255, green: 152/255, blue: 157/255, alpha: 1)    // #98989D
    ))

    // Empty icon
    static let emptyIcon = Color(nsColor: NSColor(
        light: NSColor(red: 142/255, green: 145/255, blue: 150/255, alpha: 1),   // #8E9196
        dark:  NSColor(red: 152/255, green: 152/255, blue: 157/255, alpha: 1)    // #98989D
    ))

    // Title bar background
    static let titleBarBg = Color(nsColor: NSColor(
        light: NSColor(red: 232/255, green: 232/255, blue: 235/255, alpha: 1),   // #E8E8EB
        dark:  NSColor(red: 61/255,  green: 63/255,  blue: 66/255,  alpha: 1)    // #3D3F42
    ))

    // Settings panel surface and text colors
    static let settingsPanelBackground = Color(nsColor: NSColor(
        light: NSColor(red: 246/255, green: 247/255, blue: 249/255, alpha: 0.96),
        dark:  NSColor(red: 69/255,  green: 71/255,  blue: 75/255,  alpha: 1)
    ))

    static let settingsSectionBackground = Color(nsColor: NSColor(
        light: NSColor(red: 255/255, green: 255/255, blue: 255/255, alpha: 0.92),
        dark:  NSColor(red: 58/255,  green: 59/255,  blue: 63/255,  alpha: 0.88)
    ))

    static let settingsFieldBackground = Color(nsColor: NSColor(
        light: NSColor(red: 240/255, green: 241/255, blue: 244/255, alpha: 1),
        dark:  NSColor(red: 45/255,  green: 46/255,  blue: 50/255,  alpha: 1)
    ))

    static let segmentedBackground = Color(nsColor: NSColor(
        light: NSColor(red: 252/255, green: 252/255, blue: 253/255, alpha: 1),
        dark:  NSColor(red: 48/255,  green: 49/255,  blue: 53/255,  alpha: 1)
    ))

    static let switchOffBackground = Color(nsColor: NSColor(
        light: NSColor(red: 214/255, green: 216/255, blue: 221/255, alpha: 1),
        dark:  NSColor(red: 86/255,  green: 88/255,  blue: 94/255,  alpha: 1)
    ))

    static let settingsStroke = Color(nsColor: NSColor(
        light: NSColor(red: 218/255, green: 221/255, blue: 226/255, alpha: 1),
        dark:  NSColor(red: 83/255,  green: 84/255,  blue: 90/255,  alpha: 1)
    ))

    static let settingsPrimaryText = Color(nsColor: NSColor(
        light: NSColor(red: 28/255, green: 29/255, blue: 31/255, alpha: 1),
        dark:  NSColor(red: 242/255, green: 243/255, blue: 245/255, alpha: 1)
    ))

    static let settingsSecondaryText = Color(nsColor: NSColor(
        light: NSColor(red: 84/255, green: 88/255, blue: 96/255, alpha: 1),
        dark:  NSColor(red: 188/255, green: 191/255, blue: 198/255, alpha: 1)
    ))
}
