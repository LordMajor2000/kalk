package eu.kalkapp.kalk.ui

import androidx.compose.ui.graphics.Color

enum class KalkThemeId(val title: String) {
    OBSIDIAN("Obszidián"),
    GOLD("Arany"),
    TITANIUM("Titán"),
}

data class KalkPalette(
    val background: Color,
    val surface: Color,
    val surfaceElevated: Color,
    val key: Color,
    val keyFn: Color,
    val ink: Color,
    val inkSecondary: Color,
    val inkMuted: Color,
    val accent: Color,
    val accentInk: Color,
    val accentSoft: Color,
    val positive: Color,
    val danger: Color,
)

fun paletteFor(id: KalkThemeId): KalkPalette = when (id) {
    KalkThemeId.OBSIDIAN -> KalkPalette(
        background = Color(0xFF09090B),
        surface = Color(0xFF131317),
        surfaceElevated = Color(0xFF1C1C22),
        key = Color(0xFF16161B),
        keyFn = Color(0xFF1F1F27),
        ink = Color(0xFFFAFAFA),
        inkSecondary = Color(0xFFA1A1AA),
        inkMuted = Color(0xFF71717A),
        accent = Color(0xFF6366F1),
        accentInk = Color(0xFFFFFFFF),
        accentSoft = Color(0x286366F1),
        positive = Color(0xFF22C55E),
        danger = Color(0xFFEF4444),
    )
    KalkThemeId.GOLD -> KalkPalette(
        background = Color(0xFF090807),
        surface = Color(0xFF141210),
        surfaceElevated = Color(0xFF1E1B17),
        key = Color(0xFF161411),
        keyFn = Color(0xFF211D18),
        ink = Color(0xFFF5F0E6),
        inkSecondary = Color(0xFFA89F91),
        inkMuted = Color(0xFF6E665B),
        accent = Color(0xFFD4AF63),
        accentInk = Color(0xFF120E06),
        accentSoft = Color(0x28D4AF63),
        positive = Color(0xFF8CD17D),
        danger = Color(0xFFE8635A),
    )
    KalkThemeId.TITANIUM -> KalkPalette(
        background = Color(0xFFF7F8FA),
        surface = Color(0xFFFFFFFF),
        surfaceElevated = Color(0xFFEDF0F5),
        key = Color(0xFFFFFFFF),
        keyFn = Color(0xFFE9EDF4),
        ink = Color(0xFF0C0E14),
        inkSecondary = Color(0xFF525866),
        inkMuted = Color(0xFF868C98),
        accent = Color(0xFF2563EB),
        accentInk = Color(0xFFFFFFFF),
        accentSoft = Color(0x1E2563EB),
        positive = Color(0xFF16A34A),
        danger = Color(0xFFDC2626),
    )
}
