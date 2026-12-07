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
    static let paper = Color(light: 0xF6F2EA, dark: 0x15130F)
    static let sidebar = Color(light: 0xEEE8DC, dark: 0x100E0B)
    static let card = Color(light: 0xFFFDF8, dark: 0x1F1C17)
    static let raised = Color(light: 0xFFFFFF, dark: 0x2A261F)
    static let ink = Color(light: 0x1C1915, dark: 0xF3EEE4)
    static let muted = Color(light: 0x756B5E, dark: 0xA79D8E)
    static let faint = Color(light: 0xA89E90, dark: 0x6F675C)
    static let line = Color(light: 0xE6DFD2, dark: 0x2F2A23)
    static let clay = Color(light: 0xB5482F, dark: 0xEC8A70)
    static let moss = Color(light: 0x2F6B4F, dark: 0x80C7A3)
    static let gold = Color(light: 0xB07E22, dark: 0xE6BD68)
    static let slate = Color(light: 0x4A6FA5, dark: 0x8AABDC)
    static let now = Color(light: 0xD9442B, dark: 0xFF6A4F)
}

enum CoursePalette {
    static let colors: [Color] = [
        Color(light: 0xC0573E, dark: 0xE88E76),
        Color(light: 0x4A6FA5, dark: 0x8AABDC),
        Color(light: 0x5E8C61, dark: 0x92C496),
        Color(light: 0x8A5A9E, dark: 0xC198D3),
        Color(light: 0xB8862B, dark: 0xE4BB66),
        Color(light: 0x2F8A8A, dark: 0x6FC6C6),
        Color(light: 0xB5577A, dark: 0xE590B0),
        Color(light: 0x5B5FC7, dark: 0x9C9FF1),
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

enum Motion {
    static let spring = Animation.spring(response: 0.45, dampingFraction: 0.86)
    static let quick = Animation.spring(response: 0.3, dampingFraction: 0.8)
    static let hover = Animation.easeOut(duration: 0.18)
}
