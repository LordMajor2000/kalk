import SwiftUI
import KalkCore

/// KALK témák — mindegyiknek saját karaktere van, nem csak sötét/világos.
enum AppTheme: String, CaseIterable, Identifiable {
    case graphite, paper, obsidian, gold, titanium, ink

    var id: String { rawValue }

    func displayName(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.graphite, .hu): return "Grafit"
        case (.graphite, _): return "Graphite"
        case (.paper, .hu): return "Papír"
        case (.paper, _): return "Paper"
        case (.obsidian, .hu): return "Obszidián"
        case (.obsidian, _): return "Obsidian"
        case (.gold, .hu): return "Arany"
        case (.gold, _): return "Gold"
        case (.titanium, .hu): return "Titán"
        case (.titanium, _): return "Titanium"
        case (.ink, .hu): return "Tus"
        case (.ink, _): return "Ink"
        }
    }

    func tagline(_ lang: AppLanguage) -> String {
        let hu = lang == .hu
        switch self {
        case .graphite: return hu ? "Meleg grafit, jelzőnarancs" : "Warm graphite, signal orange"
        case .paper: return hu ? "Számolószalag-papír" : "Adding-machine paper"
        case .obsidian: return hu ? "Mély karbon, elektromos indigó" : "Deep carbon, electric indigo"
        case .gold: return hu ? "Matt fekete, szálcsiszolt arany" : "Matte black, brushed gold"
        case .titanium: return hu ? "Hófehér üveg, hiperkék" : "Crisp white, hyper blue"
        case .ink: return hu ? "Tiszta fekete, OLED" : "Pure black, OLED"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .paper, .titanium: return .light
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
        case .obsidian:
            return .dark(bg: 0x09090B, surface: 0x131317, elevated: 0x1C1C22, key: 0x16161B, keyFn: 0x1F1F27,
                         ink: 0xFAFAFA, ink2: 0xA1A1AA, ink3: 0x71717A, accent: 0x6366F1, accentInk: 0xFFFFFF,
                         positive: 0x22C55E, danger: 0xEF4444)
        case .gold:
            return .dark(bg: 0x090807, surface: 0x141210, elevated: 0x1E1B17, key: 0x161411, keyFn: 0x211D18,
                         ink: 0xF5F0E6, ink2: 0xA89F91, ink3: 0x6E665B, accent: 0xD4AF63, accentInk: 0x120E06,
                         positive: 0x8CD17D, danger: 0xE8635A)
        case .titanium:
            return .light(bg: 0xF7F8FA, surface: 0xFFFFFF, elevated: 0xEDF0F5, key: 0xFFFFFF, keyFn: 0xE9EDF4,
                          ink: 0x0C0E14, ink2: 0x525866, ink3: 0x868C98, accent: 0x2563EB, accentInk: 0xFFFFFF,
                          positive: 0x16A34A, danger: 0xDC2626)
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
