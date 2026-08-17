import SwiftUI

extension Color {
    init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var value: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&value)
        let r, g, b, a: Double
        if trimmed.count == 8 {
            r = Double((value >> 24) & 0xFF) / 255
            g = Double((value >> 16) & 0xFF) / 255
            b = Double((value >> 8) & 0xFF) / 255
            a = Double(value & 0xFF) / 255
        } else {
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
            a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

enum ThemeID: String, Codable, CaseIterable, Identifiable {
    case latte
    case harbor
    case matcha
    case sakura
    case dusk
    case honey
    case cocoa

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .harbor: return "Harbor"
        case .latte: return "Latte"
        case .matcha: return "Matcha"
        case .sakura: return "Sakura"
        case .dusk: return "Dusk"
        case .honey: return "Honey"
        case .cocoa: return "Cocoa"
        }
    }

    var prefersDark: Bool {
        switch self {
        case .dusk, .cocoa: return true
        default: return false
        }
    }
}

struct Palette {
    let background: Color
    let sidebar: Color
    let surface: Color
    let textPrimary: Color
    let textSecondary: Color
    let primary: Color
    let secondary: Color
    let celebrate: Color
    let border: Color
    let success: Color
    let warning: Color
    let danger: Color
}

enum ThemeCatalog {
    static func palette(for theme: ThemeID) -> Palette {
        switch theme {
        case .harbor:
            return Palette(background: Color(hex: "EEF1F5"), sidebar: Color(hex: "DDE3EC"), surface: Color(hex: "FBFCFE"),
                           textPrimary: Color(hex: "2B313A"), textSecondary: Color(hex: "5C6671"),
                           primary: Color(hex: "4F7CAC"), secondary: Color(hex: "4F8A82"),
                           celebrate: Color(hex: "E8A04B"), border: Color(hex: "D7DEE7"),
                           success: Color(hex: "5E9A6B"), warning: Color(hex: "E0A23B"), danger: Color(hex: "C75D4F"))
        case .latte:
            return Palette(background: Color(hex: "FDFAF4"), sidebar: Color(hex: "F0E8D9"), surface: Color(hex: "FFFFFF"),
                           textPrimary: Color(hex: "3A322C"), textSecondary: Color(hex: "756A5E"),
                           primary: Color(hex: "CB6B4A"), secondary: Color(hex: "88A07C"),
                           celebrate: Color(hex: "E8A04B"), border: Color(hex: "ECE2D5"),
                           success: Color(hex: "6E9A6B"), warning: Color(hex: "E0A23B"), danger: Color(hex: "C75D4F"))
        case .matcha:
            return Palette(background: Color(hex: "F2F3E9"), sidebar: Color(hex: "E1E5D2"), surface: Color(hex: "FBFCF4"),
                           textPrimary: Color(hex: "323A2C"), textSecondary: Color(hex: "616D58"),
                           primary: Color(hex: "6E9A5E"), secondary: Color(hex: "C99A3F"),
                           celebrate: Color(hex: "E0A23B"), border: Color(hex: "E0E4D2"),
                           success: Color(hex: "5E9A6B"), warning: Color(hex: "C99A3F"), danger: Color(hex: "C75D4F"))
        case .sakura:
            return Palette(background: Color(hex: "FBF0F1"), sidebar: Color(hex: "F1DCE0"), surface: Color(hex: "FFF9FA"),
                           textPrimary: Color(hex: "473038"), textSecondary: Color(hex: "7C5C65"),
                           primary: Color(hex: "C57F86"), secondary: Color(hex: "88A07C"),
                           celebrate: Color(hex: "E0A23B"), border: Color(hex: "F0DCE0"),
                           success: Color(hex: "6E9A6B"), warning: Color(hex: "E0A23B"), danger: Color(hex: "C75D4F"))
        case .dusk:
            return Palette(background: Color(hex: "211E2B"), sidebar: Color(hex: "18151F"), surface: Color(hex: "2C2838"),
                           textPrimary: Color(hex: "ECE7F0"), textSecondary: Color(hex: "ABA2B8"),
                           primary: Color(hex: "C58BA0"), secondary: Color(hex: "8FA6C2"),
                           celebrate: Color(hex: "F2C078"), border: Color(hex: "393246"),
                           success: Color(hex: "8FB58A"), warning: Color(hex: "E0A23B"), danger: Color(hex: "D98173"))
        case .honey:
            return Palette(background: Color(hex: "FBF3E2"), sidebar: Color(hex: "EEE0C5"), surface: Color(hex: "FFFBF1"),
                           textPrimary: Color(hex: "3E3424"), textSecondary: Color(hex: "74664B"),
                           primary: Color(hex: "D08A29"), secondary: Color(hex: "88A07C"),
                           celebrate: Color(hex: "E8A04B"), border: Color(hex: "EFE2C9"),
                           success: Color(hex: "6E9A6B"), warning: Color(hex: "D08A29"), danger: Color(hex: "C75D4F"))
        case .cocoa:
            return Palette(background: Color(hex: "1F1B18"), sidebar: Color(hex: "161310"), surface: Color(hex: "2A241F"),
                           textPrimary: Color(hex: "F0E7DB"), textSecondary: Color(hex: "B3A695"),
                           primary: Color(hex: "EC8E66"), secondary: Color(hex: "9DB68F"),
                           celebrate: Color(hex: "F2C078"), border: Color(hex: "3A332C"),
                           success: Color(hex: "9DB68F"), warning: Color(hex: "E0A23B"), danger: Color(hex: "E0907F"))
        }
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue: Palette = ThemeCatalog.palette(for: .latte)
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}
