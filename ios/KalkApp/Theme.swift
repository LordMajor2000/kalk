import SwiftUI
import KalkCore

/// KALK témák — mindegyiknek saját karaktere van, nem csak sötét/világos.
enum AppTheme: String, CaseIterable, Identifiable {
    case graphite, paper, midnight, moss, ceramic, ink

    var id: String { rawValue }

    func displayName(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.graphite, .hu): return "Grafit"
        case (.graphite, _): return "Graphite"
        case (.paper, .hu): return "Papír"
        case (.paper, _): return "Paper"
        case (.midnight, .hu): return "Éjfél"
        case (.midnight, _): return "Midnight"
        case (.moss, .hu): return "Moha"
        case (.moss, _): return "Moss"
        case (.ceramic, .hu): return "Kerámia"
        case (.ceramic, _): return "Ceramic"
        case (.ink, .hu): return "Tus"
        case (.ink, _): return "Ink"
        }
    }

    func tagline(_ lang: AppLanguage) -> String {
        let hu = lang == .hu
        switch self {
        case .graphite: return hu ? "Meleg grafit, jelzőnarancs" : "Warm graphite, signal orange"
        case .paper: return hu ? "Számolószalag-papír" : "Adding-machine paper"
        case .midnight: return hu ? "Mélykék, jégfény" : "Deep blue, ice glow"
        case .moss: return hu ? "Erdőzöld, savas lime" : "Forest green, acid lime"
        case .ceramic: return hu ? "Matt kerámia, kobalt" : "Matte ceramic, cobalt"
        case .ink: return hu ? "Tiszta fekete, OLED" : "Pure black, OLED"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .paper, .ceramic: return .light
        default: return .dark
        }
    }

    var palette: ThemePalette {
        switch self {
        case .graphite:
            return .dark(bg: 0x0E0D0C, surface: 0x171614, elevated: 0x22201D, key: 0x1A1917, keyFn: 0x262420,
                         ink: 0xF5F1EA, ink2: 0xA8A29A, ink3: 0x6F6A63, accent: 0xFF5A1F, accentInk: 0x140A05,
                         positive: 0x9BE15D, danger: 0xFF5A5A)
        case .paper:
            return .light(bg: 0xF3EFE6, surface: 0xFBF8F2, elevated: 0xE9E3D7, key: 0xFFFDF8, keyFn: 0xE6DFD1,
                          ink: 0x1A1815, ink2: 0x5E574C, ink3: 0x948B7C, accent: 0xE8470F, accentInk: 0xFFFFFF,
                          positive: 0x2F7D32, danger: 0xC62828)
        case .midnight:
            return .dark(bg: 0x060912, surface: 0x0D1220, elevated: 0x161D30, key: 0x0F1526, keyFn: 0x18203A,
                         ink: 0xEAF2FF, ink2: 0x93A1BD, ink3: 0x5A6784, accent: 0x7FE7FF, accentInk: 0x04121A,
                         positive: 0x6EF0B0, danger: 0xFF7A90)
        case .moss:
            return .dark(bg: 0x0A100C, surface: 0x111A14, elevated: 0x1A261E, key: 0x131E17, keyFn: 0x1D2B21,
                         ink: 0xEEF5EC, ink2: 0x9DAE9F, ink3: 0x63746A, accent: 0xC6F432, accentInk: 0x0D1404,
                         positive: 0xC6F432, danger: 0xFF8A65)
        case .ceramic:
            return .light(bg: 0xECE8E1, surface: 0xF6F3EE, elevated: 0xDFDAD1, key: 0xFAF8F4, keyFn: 0xDDD7CC,
                          ink: 0x14161C, ink2: 0x535866, ink3: 0x8A8E99, accent: 0x2B4BFF, accentInk: 0xFFFFFF,
                          positive: 0x1E7A4C, danger: 0xD03A2B)
        case .ink:
            return .dark(bg: 0x000000, surface: 0x0A0A0A, elevated: 0x161616, key: 0x0E0E0E, keyFn: 0x1A1A1A,
                         ink: 0xFFFFFF, ink2: 0x9A9A9A, ink3: 0x5C5C5C, accent: 0xFFFFFF, accentInk: 0x000000,
                         positive: 0xFFFFFF, danger: 0xFF4D4D)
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

    static func dark(bg: UInt, surface: UInt, elevated: UInt, key: UInt, keyFn: UInt,
                     ink: UInt, ink2: UInt, ink3: UInt, accent: UInt, accentInk: UInt,
                     positive: UInt, danger: UInt) -> ThemePalette {
        ThemePalette(
            background: Color(hex: bg), surface: Color(hex: surface), surfaceElevated: Color(hex: elevated),
            key: Color(hex: key), keyFn: Color(hex: keyFn),
            ink: Color(hex: ink), inkSecondary: Color(hex: ink2), inkMuted: Color(hex: ink3),
            border: Color.white.opacity(0.07), borderStrong: Color.white.opacity(0.15),
            accent: Color(hex: accent), accentInk: Color(hex: accentInk), accentSoft: Color(hex: accent).opacity(0.14),
            positive: Color(hex: positive), positiveSoft: Color(hex: positive).opacity(0.13),
            warning: Color(hex: 0xF2B544), danger: Color(hex: danger)
        )
    }

    static func light(bg: UInt, surface: UInt, elevated: UInt, key: UInt, keyFn: UInt,
                      ink: UInt, ink2: UInt, ink3: UInt, accent: UInt, accentInk: UInt,
                      positive: UInt, danger: UInt) -> ThemePalette {
        ThemePalette(
            background: Color(hex: bg), surface: Color(hex: surface), surfaceElevated: Color(hex: elevated),
            key: Color(hex: key), keyFn: Color(hex: keyFn),
            ink: Color(hex: ink), inkSecondary: Color(hex: ink2), inkMuted: Color(hex: ink3),
            border: Color(hex: ink).opacity(0.08), borderStrong: Color(hex: ink).opacity(0.16),
            accent: Color(hex: accent), accentInk: Color(hex: accentInk), accentSoft: Color(hex: accent).opacity(0.11),
            positive: Color(hex: positive), positiveSoft: Color(hex: positive).opacity(0.11),
            warning: Color(hex: 0xB7791F), danger: Color(hex: danger)
        )
    }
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

/// A KALK jel: két eltolt kapszula — „=” és két egymáson elcsúszó deviza.
/// `animated`: a két sáv finoman „lélegzik” egymáshoz képest (üres állapot, betöltés).
struct KalkMark: View {
    var top: Color
    var bottom: Color
    var animated: Bool = false
    @State private var phase = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = w * 0.118
            let barW = w * 0.5
            ZStack(alignment: .topLeading) {
                Capsule().fill(top)
                    .frame(width: barW, height: h)
                    .offset(x: w * (phase ? 0.245 : 0.215), y: w * 0.327)
                Capsule().fill(bottom)
                    .frame(width: barW, height: h)
                    .shadow(color: bottom.opacity(0.55), radius: w * 0.05, y: w * 0.015)
                    .offset(x: w * (phase ? 0.255 : 0.285), y: w * 0.555)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            guard animated else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { phase = true }
        }
    }
}

// MARK: - Mikroanimációs gombstílusok

/// Billentyű: rugós benyomódás + fényerő-villanás + haptika a lenyomás pillanatában.
struct KeyPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.93

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.soft() }
            }
    }
}

/// Általános finom nyomás-visszajelzés chipekhez, kártyákhoz.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}
