import SwiftUI
import AppKit

struct A11yFlags {
    var reduceMotion = false
    var readableText = false
    var highContrast = false
}

private struct A11yKey: EnvironmentKey {
    static let defaultValue = A11yFlags()
}

extension EnvironmentValues {
    var a11y: A11yFlags {
        get { self[A11yKey.self] }
        set { self[A11yKey.self] = newValue }
    }
}

extension Color {
    func blended(toward other: Color, by fraction: Double) -> Color {
        guard let base = NSColor(self).usingColorSpace(.sRGB),
              let target = NSColor(other).usingColorSpace(.sRGB),
              let mixed = base.blended(withFraction: fraction, of: target) else { return self }
        return Color(mixed)
    }
}

extension Palette {
    func highContrastVariant(dark: Bool) -> Palette {
        Palette(
            background: background,
            sidebar: sidebar,
            surface: surface,
            textPrimary: dark ? Color(hex: "FFFFFF") : Color(hex: "1A1612"),
            textSecondary: dark ? Color(hex: "DAD3C8") : Color(hex: "443C34"),
            primary: primary.blended(toward: dark ? Color.white : Color(hex: "1A1612"), by: 0.4),
            secondary: secondary.blended(toward: dark ? Color.white : Color(hex: "1A1612"), by: 0.4),
            celebrate: celebrate,
            border: dark ? Color(hex: "7A7064") : Color(hex: "857A6C"),
            success: success,
            warning: warning,
            danger: danger
        )
    }
}
