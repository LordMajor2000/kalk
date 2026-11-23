import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case obsidian
    case titanium

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .obsidian: return "Obsidian Pro"
        case .titanium: return "Titanium Light"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .obsidian: return .dark
        case .titanium: return .light
        }
    }

    var palette: ThemePalette {
        switch self {
        case .obsidian:
            return ThemePalette(
                background: Color(hex: 0x09090B),
                surface: Color(hex: 0x131317),
                surfaceElevated: Color(hex: 0x1C1C22),
                key: Color(hex: 0x16161B),
                keyFn: Color(hex: 0x1F1F27),
                ink: Color(hex: 0xFAFAFA),
                inkSecondary: Color(hex: 0xA1A1AA),
                inkMuted: Color(hex: 0x71717A),
                border: Color.white.opacity(0.08),
                borderStrong: Color.white.opacity(0.16),
                accent: Color(hex: 0x6366F1),
                accentInk: .white,
                accentSoft: Color(hex: 0x6366F1).opacity(0.16),
                positive: Color(hex: 0x22C55E),
                positiveSoft: Color(hex: 0x22C55E).opacity(0.14),
                warning: Color(hex: 0xF59E0B),
                danger: Color(hex: 0xEF4444)
            )
        case .titanium:
            return ThemePalette(
                background: Color(hex: 0xF8F9FB),
                surface: .white,
                surfaceElevated: Color(hex: 0xEEF1F6),
                key: .white,
                keyFn: Color(hex: 0xEBEEF4),
                ink: Color(hex: 0x0D0E12),
                inkSecondary: Color(hex: 0x525866),
                inkMuted: Color(hex: 0x868C98),
                border: Color(hex: 0x0D0E12).opacity(0.08),
                borderStrong: Color(hex: 0x0D0E12).opacity(0.16),
                accent: Color(hex: 0x2563EB),
                accentInk: .white,
                accentSoft: Color(hex: 0x2563EB).opacity(0.11),
                positive: Color(hex: 0x16A34A),
                positiveSoft: Color(hex: 0x16A34A).opacity(0.12),
                warning: Color(hex: 0xD97706),
                danger: Color(hex: 0xDC2626)
            )
        }
    }
}

struct ThemePalette {
    let background: Color
    let surface: Color
    let surfaceElevated: Color
    let key: Color
    let keyFn: Color
    let ink: Color
    let inkSecondary: Color
    let inkMuted: Color
    let border: Color
    let borderStrong: Color
    let accent: Color
    let accentInk: Color
    let accentSoft: Color
    let positive: Color
    let positiveSoft: Color
    let warning: Color
    let danger: Color
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

@MainActor
enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
