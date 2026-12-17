import SwiftUI
#if os(macOS)
import AppKit
typealias PlatformColor = NSColor
#else
import UIKit
typealias PlatformColor = UIColor
#endif

private func platformColor(_ hex: UInt32) -> PlatformColor {
    PlatformColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    init(light: UInt32, dark: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? platformColor(dark) : platformColor(light)
        })
        #else
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? platformColor(dark) : platformColor(light)
        })
        #endif
    }
}

enum DaybookColor {
    static let paper = Color(light: 0xF6F3EC, dark: 0x1C1B17)
    static let sidebar = Color(light: 0xF6F3EC, dark: 0x1C1B17)
    static let card = Color(light: 0xFFFEFA, dark: 0x26241F)
    static let raised = Color(light: 0xFFFEFA, dark: 0x2E2C26)
    static let ink = Color(light: 0x25251F, dark: 0xF3F1EA)
    static let muted = Color(light: 0x77796F, dark: 0xA7A89C)
    static let faint = Color(light: 0x8C8E84, dark: 0x8A8B80)
    static let line = Color(light: 0xE5E0D6, dark: 0x3A3832)
    /// Persimmon. Deadlines and the few things that need a look.
    static let clay = Color(light: 0xD96545, dark: 0xE58A72)
    /// Sage. Completed work, and one of the class accents.
    static let moss = Color(light: 0x82977E, dark: 0xA3B79F)
    /// Ochre. A class accent.
    static let gold = Color(light: 0xC69A4B, dark: 0xD4B16A)
    /// Slate blue. A class accent.
    static let slate = Color(light: 0x7189A6, dark: 0x93A8C0)
    static let now = Color(light: 0xD96545, dark: 0xE58A72)
    /// Ink that stays readable on a tinted icon or badge in both appearances.
    static let onTint = Color(light: 0xFFFEFA, dark: 0x1C1B17)
}

enum CoursePalette {
    static let colors: [Color] = [
        DaybookColor.moss,
        DaybookColor.gold,
        DaybookColor.slate,
    ]

    static func color(at index: Int) -> Color {
        colors[((index % colors.count) + colors.count) % colors.count]
    }
}

enum DaybookCopy {
    static var deviceName: String {
        #if os(macOS)
        "Mac"
        #else
        "iPhone"
        #endif
    }

    static var calendarPrivacy: String {
        #if os(macOS)
        "System Settings → Privacy & Security → Calendars"
        #else
        "Settings → Daybook → Calendars"
        #endif
    }

    static let copyright = "Copyright © 2026 Kyle Liu"
    static let ownership = "You may download and use Daybook for yourself. Stealing it, selling it, or labeling it as your own is not allowed."

    static var calendarSettingsURL: URL? {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")
        #else
        URL(string: UIApplication.openSettingsURLString)
        #endif
    }
}

enum DaybookLayout {
    /// Page titles shrink with the window instead of jumping between two sizes.
    static func title(_ width: CGFloat) -> CGFloat {
        min(40, max(26, width * 0.046))
    }

    static func inset(_ width: CGFloat) -> CGFloat {
        if width >= 1100 { return 40 }
        if width >= 800 { return 28 }
        return 16
    }
}

enum Motion {
    static let settle = Animation.easeOut(duration: 0.2)
    static let spring = Animation.easeOut(duration: 0.2)
    static let quick = Animation.easeOut(duration: 0.16)
    static let hover = Animation.easeOut(duration: 0.18)

    static func allowed(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : settle
    }
}
