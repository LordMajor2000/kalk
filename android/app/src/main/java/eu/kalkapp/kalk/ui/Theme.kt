package eu.kalkapp.kalk.ui

import android.view.HapticFeedbackConstants
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.AppLanguage
import eu.kalkapp.kalk.engine.CurrencyCode

data class ThemePalette(
    val isDark: Boolean,
    val background: Color,
    val surface: Color,
    val surfaceElevated: Color,
    val key: Color,
    val keyFn: Color,
    val ink: Color,
    val inkSecondary: Color,
    val inkMuted: Color,
    val border: Color,
    val borderStrong: Color,
    val accent: Color,
    val accentInk: Color,
    val accentSoft: Color,
    val positive: Color,
    val positiveSoft: Color,
    val warning: Color,
    val danger: Color,
    val accentHex: Int,
    val bgHex: Int,
    val surfaceHex: Int,
    val inkHex: Int
) {
    companion object {
        fun dark(
            bg: Long, surface: Long, elevated: Long, key: Long, keyFn: Long,
            ink: Long, ink2: Long, ink3: Long, accent: Long, accentInk: Long,
            positive: Long, danger: Long
        ): ThemePalette {
            val acc = Color(0xFF000000 or accent)
            val pos = Color(0xFF000000 or positive)
            return ThemePalette(
                isDark = true,
                background = Color(0xFF000000 or bg),
                surface = Color(0xFF000000 or surface),
                surfaceElevated = Color(0xFF000000 or elevated),
                key = Color(0xFF000000 or key),
                keyFn = Color(0xFF000000 or keyFn),
                ink = Color(0xFF000000 or ink),
                inkSecondary = Color(0xFF000000 or ink2),
                inkMuted = Color(0xFF000000 or ink3),
                border = Color.White.copy(alpha = 0.08f),
                borderStrong = Color.White.copy(alpha = 0.16f),
                accent = acc,
                accentInk = Color(0xFF000000 or accentInk),
                accentSoft = acc.copy(alpha = 0.15f),
                positive = pos,
                positiveSoft = pos.copy(alpha = 0.14f),
                warning = Color(0xFFF2B544),
                danger = Color(0xFF000000 or danger),
                accentHex = (0xFF000000 or accent).toInt(),
                bgHex = (0xFF000000 or bg).toInt(),
                surfaceHex = (0xFF000000 or surface).toInt(),
                inkHex = (0xFF000000 or ink).toInt()
            )
        }

        fun light(
            bg: Long, surface: Long, elevated: Long, key: Long, keyFn: Long,
            ink: Long, ink2: Long, ink3: Long, accent: Long, accentInk: Long,
            positive: Long, danger: Long
        ): ThemePalette {
            val inkCol = Color(0xFF000000 or ink)
            val acc = Color(0xFF000000 or accent)
            val pos = Color(0xFF000000 or positive)
            return ThemePalette(
                isDark = false,
                background = Color(0xFF000000 or bg),
                surface = Color(0xFF000000 or surface),
                surfaceElevated = Color(0xFF000000 or elevated),
                key = Color(0xFF000000 or key),
                keyFn = Color(0xFF000000 or keyFn),
                ink = inkCol,
                inkSecondary = Color(0xFF000000 or ink2),
                inkMuted = Color(0xFF000000 or ink3),
                border = inkCol.copy(alpha = 0.08f),
                borderStrong = inkCol.copy(alpha = 0.16f),
                accent = acc,
                accentInk = Color(0xFF000000 or accentInk),
                accentSoft = acc.copy(alpha = 0.12f),
                positive = pos,
                positiveSoft = pos.copy(alpha = 0.12f),
                warning = Color(0xFFB7791F),
                danger = Color(0xFF000000 or danger),
                accentHex = (0xFF000000 or accent).toInt(),
                bgHex = (0xFF000000 or bg).toInt(),
                surfaceHex = (0xFF000000 or surface).toInt(),
                inkHex = (0xFF000000 or ink).toInt()
            )
        }
    }
}

enum class AppTheme(val raw: String) {
    GRAPHITE("graphite"),
    PAPER("paper"),
    OBSIDIAN("obsidian"),
    GOLD("gold"),
    TITANIUM("titanium"),
    INK("ink");

    fun displayName(lang: AppLanguage): String {
        val hu = lang == AppLanguage.HU
        return when (this) {
            GRAPHITE -> if (hu) "Grafit" else "Graphite"
            PAPER -> if (hu) "Papír" else "Paper"
            OBSIDIAN -> if (hu) "Obszidián" else "Obsidian"
            GOLD -> if (hu) "Arany" else "Gold"
            TITANIUM -> if (hu) "Titán" else "Titanium"
            INK -> if (hu) "Tus" else "Ink"
        }
    }

    fun tagline(lang: AppLanguage): String {
        val hu = lang == AppLanguage.HU
        return when (this) {
            GRAPHITE -> if (hu) "Meleg grafit, jelzőnarancs" else "Warm graphite, signal orange"
            PAPER -> if (hu) "Számolószalag-papír" else "Adding-machine paper"
            OBSIDIAN -> if (hu) "Mély karbon, elektromos indigó" else "Deep carbon, electric indigo"
            GOLD -> if (hu) "Matt fekete, szálcsiszolt arany" else "Matte black, brushed gold"
            TITANIUM -> if (hu) "Hófehér üveg, hiperkék" else "Crisp white, hyper blue"
            INK -> if (hu) "Tiszta fekete, OLED" else "Pure black, OLED"
        }
    }

    val palette: ThemePalette
        get() = when (this) {
            GRAPHITE -> ThemePalette.dark(
                bg = 0x0E0D0C, surface = 0x171614, elevated = 0x22201D, key = 0x1A1917, keyFn = 0x262420,
                ink = 0xF5F1EA, ink2 = 0xA8A29A, ink3 = 0x6F6A63, accent = 0xFF5A1F, accentInk = 0x140A05,
                positive = 0x9BE15D, danger = 0xFF5A5A
            )
            PAPER -> ThemePalette.light(
                bg = 0xF3EFE6, surface = 0xFBF8F2, elevated = 0xE9E3D7, key = 0xFFFDF8, keyFn = 0xE6DFD1,
                ink = 0x1A1815, ink2 = 0x5E574C, ink3 = 0x948B7C, accent = 0xE8470F, accentInk = 0xFFFFFF,
                positive = 0x2F7D32, danger = 0xC62828
            )
            OBSIDIAN -> ThemePalette.dark(
                bg = 0x09090B, surface = 0x131317, elevated = 0x1C1C22, key = 0x16161B, keyFn = 0x1F1F27,
                ink = 0xFAFAFA, ink2 = 0xA1A1AA, ink3 = 0x71717A, accent = 0x6366F1, accentInk = 0xFFFFFF,
                positive = 0x22C55E, danger = 0xEF4444
            )
            GOLD -> ThemePalette.dark(
                bg = 0x090807, surface = 0x141210, elevated = 0x1E1B17, key = 0x161411, keyFn = 0x211D18,
                ink = 0xF5F0E6, ink2 = 0xA89F91, ink3 = 0x6E665B, accent = 0xD4AF63, accentInk = 0x120E06,
                positive = 0x8CD17D, danger = 0xE8635A
            )
            TITANIUM -> ThemePalette.light(
                bg = 0xF7F8FA, surface = 0xFFFFFF, elevated = 0xEDF0F5, key = 0xFFFFFF, keyFn = 0xE9EDF4,
                ink = 0x0C0E14, ink2 = 0x525866, ink3 = 0x868C98, accent = 0x2563EB, accentInk = 0xFFFFFF,
                positive = 0x16A34A, danger = 0xDC2626
            )
            INK -> ThemePalette.dark(
                bg = 0x000000, surface = 0x0A0A0A, elevated = 0x161616, key = 0x0E0E0E, keyFn = 0x1A1A1A,
                ink = 0xFFFFFF, ink2 = 0x9A9A9A, ink3 = 0x5C5C5C, accent = 0xFFFFFF, accentInk = 0x000000,
                positive = 0xFFFFFF, danger = 0xFF4D4D
            )
        }

    companion object {
        fun fromRaw(raw: String): AppTheme = entries.firstOrNull { it.raw == raw } ?: GRAPHITE
    }
}

/**
 * Tabular numeral style helper so digits never jitter during live typing or animations.
 */
fun tabularStyle(
    fontSize: TextUnit,
    fontWeight: FontWeight = FontWeight.Bold,
    color: Color = Color.Unspecified,
    letterSpacing: TextUnit = TextUnit.Unspecified,
    mono: Boolean = false
): TextStyle = TextStyle(
    color = color,
    fontSize = fontSize,
    fontWeight = fontWeight,
    fontFamily = if (mono) FontFamily.Monospace else FontFamily.SansSerif,
    fontFeatureSettings = "tnum",
    letterSpacing = letterSpacing
)

/**
 * KALK signature mark: two offset capsules with subtle glow on the bottom bar.
 */
@Composable
fun KalkMark(
    top: Color,
    bottom: Color,
    size: Dp = 28.dp,
    animated: Boolean = false
) {
    val shift = if (animated) {
        val inf = rememberInfiniteTransition(label = "kalkMark")
        inf.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(tween(1500, easing = FastOutSlowInEasing), RepeatMode.Reverse),
            label = "phase"
        ).value
    } else 0f

    Canvas(modifier = Modifier.size(size)) {
        val w = this.size.width
        val h = w * 0.135f
        val barW = w * 0.52f
        val topX = w * (0.195f + 0.045f * shift)
        val botX = w * (0.275f - 0.045f * shift)
        drawRoundRect(
            color = top,
            topLeft = Offset(topX, w * 0.31f),
            size = Size(barW, h),
            cornerRadius = CornerRadius(h / 2f, h / 2f)
        )
        // Soft ambient glow under accent capsule
        drawRoundRect(
            color = bottom.copy(alpha = 0.28f),
            topLeft = Offset(botX - w * 0.02f, w * 0.55f + w * 0.02f),
            size = Size(barW + w * 0.04f, h + w * 0.04f),
            cornerRadius = CornerRadius(h, h)
        )
        drawRoundRect(
            color = bottom,
            topLeft = Offset(botX, w * 0.55f),
            size = Size(barW, h),
            cornerRadius = CornerRadius(h / 2f, h / 2f)
        )
    }
}

/**
 * Typographic currency monogram tile (NO emoji flags!).
 */
@Composable
fun CurrencyMonogram(
    code: CurrencyCode,
    palette: ThemePalette,
    size: Dp = 36.dp,
    highlighted: Boolean = false
) {
    val shape = RoundedCornerShape(size * 0.32f)
    Box(
        modifier = Modifier
            .size(size)
            .clip(shape)
            .background(
                if (highlighted) {
                    Brush.linearGradient(
                        listOf(palette.accent.copy(alpha = 0.24f), palette.accent.copy(alpha = 0.10f))
                    )
                } else {
                    Brush.linearGradient(
                        listOf(palette.surfaceElevated, palette.surface)
                    )
                }
            )
            .border(
                width = 1.dp,
                color = if (highlighted) palette.accent.copy(alpha = 0.55f) else palette.borderStrong,
                shape = shape
            ),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = code.symbol,
            style = tabularStyle(
                fontSize = if (code.symbol.length > 2) 11.sp else 14.5.sp,
                fontWeight = FontWeight.ExtraBold,
                color = if (highlighted) palette.accent else palette.ink,
                mono = true
            )
        )
    }
}

/**
 * True physics-animated sliding pill segment (matches iOS `matchedGeometryEffect` SlidingSegment!).
 */
@Composable
fun <T> SlidingSegment(
    items: List<Pair<T, String>>,
    selected: T,
    onSelect: (T) -> Unit,
    palette: ThemePalette,
    modifier: Modifier = Modifier
) {
    val view = LocalView.current
    val selectedIdx = items.indexOfFirst { it.first == selected }.coerceAtLeast(0)
    val count = items.size.coerceAtLeast(1)

    BoxWithConstraints(
        modifier = modifier
            .fillMaxWidth()
            .height(38.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(palette.background)
            .border(1.dp, palette.border, RoundedCornerShape(12.dp))
            .padding(3.dp)
    ) {
        val pillWidth = maxWidth / count
        val animatedOffset by animateDpAsState(
            targetValue = pillWidth * selectedIdx,
            animationSpec = spring(dampingRatio = 0.76f, stiffness = 520f),
            label = "segmentSlide"
        )

        // Sliding elevated pill
        Box(
            modifier = Modifier
                .offset(x = animatedOffset)
                .width(pillWidth)
                .fillMaxHeight()
                .shadow(if (palette.isDark) 2.dp else 1.dp, RoundedCornerShape(9.dp))
                .clip(RoundedCornerShape(9.dp))
                .background(palette.surfaceElevated)
                .border(0.8.dp, palette.borderStrong, RoundedCornerShape(9.dp))
        )

        Row(modifier = Modifier.fillMaxSize()) {
            items.forEach { (item, label) ->
                val active = item == selected
                val textColor by animateColorAsState(
                    targetValue = if (active) palette.ink else palette.inkMuted,
                    animationSpec = tween(180),
                    label = "segText"
                )
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null
                        ) {
                            if (item != selected) {
                                view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                onSelect(item)
                            }
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = label,
                        color = textColor,
                        fontSize = 12.sp,
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                        maxLines = 1
                    )
                }
            }
        }
    }
}

/**
 * Tactile spring key press modifier with instant brightness flash & crisp haptics (matches iOS KeyPressStyle!).
 */
fun Modifier.kalkKeyClickable(
    pressedScale: Float = 0.92f,
    flashColor: Color = Color.White,
    onClick: () -> Unit
): Modifier = composed {
    val view = LocalView.current
    val interaction = remember { MutableInteractionSource() }
    val isPressed by interaction.collectIsPressedAsState()

    LaunchedEffect(isPressed) {
        if (isPressed) {
            view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        }
    }

    val scale by animateFloatAsState(
        targetValue = if (isPressed) pressedScale else 1f,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioMediumBouncy,
            stiffness = 750f
        ),
        label = "keyScale"
    )
    val flashAlpha by animateFloatAsState(
        targetValue = if (isPressed) 0.11f else 0f,
        animationSpec = if (isPressed) tween(35) else tween(220),
        label = "keyFlash"
    )

    this
        .scale(scale)
        .drawWithContent {
            drawContent()
            if (flashAlpha > 0.005f) {
                drawRect(color = flashColor.copy(alpha = flashAlpha))
            }
        }
        .clickable(
            interactionSource = interaction,
            indication = null,
            onClick = onClick
        )
}

enum class KalkGlyph {
    MODE_SIMPLE, MODE_TAPE, MODE_FX, MODE_SHEETS,
    SPARKLES, GEAR, COPY, SEND_TAPE, SWAP, PIN, TRASH, SEARCH, CAMERA, CHART, CHEVRON_DOWN, CLOSE, CHECK
}

@Composable
fun KalkVectorIcon(
    glyph: KalkGlyph,
    tint: Color,
    size: Dp = 18.dp
) {
    Canvas(modifier = Modifier.size(size)) {
        val w = this.size.width
        val h = this.size.height
        val sw = (w * 0.105f).coerceAtLeast(1.6f)
        val stroke = Stroke(width = sw, cap = StrokeCap.Round, join = StrokeJoin.Round)

        when (glyph) {
            KalkGlyph.MODE_SIMPLE -> {
                drawLine(tint, Offset(w * 0.5f, h * 0.18f), Offset(w * 0.5f, h * 0.54f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.30f, h * 0.36f), Offset(w * 0.70f, h * 0.36f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.28f, h * 0.76f), Offset(w * 0.72f, h * 0.76f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.MODE_TAPE -> {
                drawRoundRect(tint, Offset(w * 0.20f, h * 0.14f), Size(w * 0.60f, h * 0.72f), CornerRadius(w * 0.12f), style = stroke)
                drawLine(tint, Offset(w * 0.34f, h * 0.36f), Offset(w * 0.66f, h * 0.36f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.34f, h * 0.52f), Offset(w * 0.66f, h * 0.52f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.34f, h * 0.68f), Offset(w * 0.54f, h * 0.68f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.MODE_FX -> {
                drawLine(tint, Offset(w * 0.20f, h * 0.36f), Offset(w * 0.80f, h * 0.36f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.62f, h * 0.20f), Offset(w * 0.80f, h * 0.36f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.62f, h * 0.52f), Offset(w * 0.80f, h * 0.36f), strokeWidth = sw, cap = StrokeCap.Round)

                drawLine(tint, Offset(w * 0.80f, h * 0.66f), Offset(w * 0.20f, h * 0.66f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.38f, h * 0.50f), Offset(w * 0.20f, h * 0.66f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.38f, h * 0.82f), Offset(w * 0.20f, h * 0.66f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.MODE_SHEETS -> {
                val p1 = Path().apply {
                    moveTo(w * 0.5f, h * 0.16f)
                    lineTo(w * 0.84f, h * 0.34f)
                    lineTo(w * 0.5f, h * 0.52f)
                    lineTo(w * 0.16f, h * 0.34f)
                    close()
                }
                drawPath(p1, tint, style = stroke)
                val p2 = Path().apply {
                    moveTo(w * 0.16f, h * 0.52f)
                    lineTo(w * 0.5f, h * 0.70f)
                    lineTo(w * 0.84f, h * 0.52f)
                }
                drawPath(p2, tint, style = stroke)
                val p3 = Path().apply {
                    moveTo(w * 0.16f, h * 0.68f)
                    lineTo(w * 0.5f, h * 0.86f)
                    lineTo(w * 0.84f, h * 0.68f)
                }
                drawPath(p3, tint, style = stroke)
            }
            KalkGlyph.SPARKLES -> {
                val star = Path().apply {
                    moveTo(w * 0.50f, h * 0.12f)
                    quadraticTo(w * 0.52f, h * 0.46f, w * 0.86f, h * 0.50f)
                    quadraticTo(w * 0.52f, h * 0.54f, w * 0.50f, h * 0.88f)
                    quadraticTo(w * 0.48f, h * 0.54f, w * 0.14f, h * 0.50f)
                    quadraticTo(w * 0.48f, h * 0.46f, w * 0.50f, h * 0.12f)
                    close()
                }
                drawPath(star, tint)
                drawCircle(tint, radius = w * 0.07f, center = Offset(w * 0.80f, h * 0.22f))
            }
            KalkGlyph.GEAR -> {
                drawCircle(tint, radius = w * 0.22f, center = Offset(w * 0.5f, h * 0.5f), style = stroke)
                for (a in 0 until 8) {
                    val rad = Math.toRadians(a * 45.0)
                    val x1 = (w * 0.5f + Math.cos(rad) * w * 0.28f).toFloat()
                    val y1 = (h * 0.5f + Math.sin(rad) * h * 0.28f).toFloat()
                    val x2 = (w * 0.5f + Math.cos(rad) * w * 0.40f).toFloat()
                    val y2 = (h * 0.5f + Math.sin(rad) * h * 0.40f).toFloat()
                    drawLine(tint, Offset(x1, y1), Offset(x2, y2), strokeWidth = sw, cap = StrokeCap.Round)
                }
            }
            KalkGlyph.COPY -> {
                drawRoundRect(tint, Offset(w * 0.34f, h * 0.30f), Size(w * 0.50f, h * 0.54f), CornerRadius(w * 0.10f), style = stroke)
                val back = Path().apply {
                    moveTo(w * 0.26f, h * 0.66f)
                    lineTo(w * 0.18f, h * 0.66f)
                    lineTo(w * 0.18f, h * 0.16f)
                    lineTo(w * 0.66f, h * 0.16f)
                    lineTo(w * 0.66f, h * 0.24f)
                }
                drawPath(back, tint, style = stroke)
            }
            KalkGlyph.SEND_TAPE -> {
                drawLine(tint, Offset(w * 0.20f, h * 0.50f), Offset(w * 0.78f, h * 0.50f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.54f, h * 0.26f), Offset(w * 0.78f, h * 0.50f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.54f, h * 0.74f), Offset(w * 0.78f, h * 0.50f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.SWAP -> {
                drawLine(tint, Offset(w * 0.36f, h * 0.22f), Offset(w * 0.36f, h * 0.78f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.20f, h * 0.38f), Offset(w * 0.36f, h * 0.22f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.64f, h * 0.78f), Offset(w * 0.64f, h * 0.22f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.80f, h * 0.62f), Offset(w * 0.64f, h * 0.78f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.PIN -> {
                drawCircle(tint, radius = w * 0.18f, center = Offset(w * 0.5f, h * 0.32f), style = stroke)
                drawLine(tint, Offset(w * 0.5f, h * 0.50f), Offset(w * 0.5f, h * 0.86f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.TRASH -> {
                drawLine(tint, Offset(w * 0.20f, h * 0.26f), Offset(w * 0.80f, h * 0.26f), strokeWidth = sw, cap = StrokeCap.Round)
                drawRoundRect(tint, Offset(w * 0.28f, h * 0.26f), Size(w * 0.44f, h * 0.58f), CornerRadius(w * 0.08f), style = stroke)
                drawLine(tint, Offset(w * 0.40f, h * 0.16f), Offset(w * 0.60f, h * 0.16f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.SEARCH -> {
                drawCircle(tint, radius = w * 0.26f, center = Offset(w * 0.44f, h * 0.44f), style = stroke)
                drawLine(tint, Offset(w * 0.64f, h * 0.64f), Offset(w * 0.84f, h * 0.84f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.CAMERA -> {
                drawRoundRect(tint, Offset(w * 0.14f, h * 0.28f), Size(w * 0.72f, h * 0.52f), CornerRadius(w * 0.12f), style = stroke)
                drawCircle(tint, radius = w * 0.15f, center = Offset(w * 0.5f, h * 0.54f), style = stroke)
                drawLine(tint, Offset(w * 0.36f, h * 0.20f), Offset(w * 0.64f, h * 0.20f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.CHART -> {
                val p = Path().apply {
                    moveTo(w * 0.14f, h * 0.72f)
                    lineTo(w * 0.38f, h * 0.48f)
                    lineTo(w * 0.56f, h * 0.60f)
                    lineTo(w * 0.86f, h * 0.26f)
                }
                drawPath(p, tint, style = stroke)
            }
            KalkGlyph.CHEVRON_DOWN -> {
                val p = Path().apply {
                    moveTo(w * 0.24f, h * 0.38f)
                    lineTo(w * 0.50f, h * 0.64f)
                    lineTo(w * 0.76f, h * 0.38f)
                }
                drawPath(p, tint, style = stroke)
            }
            KalkGlyph.CLOSE -> {
                drawLine(tint, Offset(w * 0.26f, h * 0.26f), Offset(w * 0.74f, h * 0.74f), strokeWidth = sw, cap = StrokeCap.Round)
                drawLine(tint, Offset(w * 0.74f, h * 0.26f), Offset(w * 0.26f, h * 0.74f), strokeWidth = sw, cap = StrokeCap.Round)
            }
            KalkGlyph.CHECK -> {
                val p = Path().apply {
                    moveTo(w * 0.20f, h * 0.54f)
                    lineTo(w * 0.42f, h * 0.76f)
                    lineTo(w * 0.82f, h * 0.26f)
                }
                drawPath(p, tint, style = stroke)
            }
        }
    }
}
