package eu.kalkapp.kalk

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.CurrencyCode
import eu.kalkapp.kalk.engine.DecimalEngine
import eu.kalkapp.kalk.engine.TapeLine
import eu.kalkapp.kalk.ui.CoverScreenCalculator
import eu.kalkapp.kalk.ui.KalkPalette
import eu.kalkapp.kalk.ui.KalkThemeId
import eu.kalkapp.kalk.ui.paletteFor
import java.math.BigDecimal

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            KalkAndroidRoot()
        }
    }
}

@Composable
fun KalkAndroidRoot() {
    var themeId by remember { mutableStateOf(KalkThemeId.OBSIDIAN) }
    val palette = remember(themeId) { paletteFor(themeId) }

    // Adaptive layout: automatically detects Samsung Galaxy Z Flip5 Cover Screen (3.4" Flex Window)
    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
            .safeDrawingPadding()
    ) {
        val isFlipCoverScreen = maxWidth < 400.dp && maxHeight < 430.dp
        if (isFlipCoverScreen) {
            CoverScreenCalculator(palette = palette)
        } else {
            FullScreenKalkApp(
                palette = palette,
                themeId = themeId,
                onCycleTheme = {
                    val all = KalkThemeId.entries
                    themeId = all[(all.indexOf(themeId) + 1) % all.size]
                }
            )
        }
    }
}

@Composable
private fun FullScreenKalkApp(
    palette: KalkPalette,
    themeId: KalkThemeId,
    onCycleTheme: () -> Unit,
) {
    val haptic = LocalHapticFeedback.current
    var lines by remember {
        mutableStateOf(
            listOf(
                TapeLine(label = "Bruttó ár", formula = "19990"),
                TapeLine(label = "Nettó árbevétel", formula = "s1 / 1.27"),
                TapeLine(label = "Beszerzés", formula = "6800"),
                TapeLine(label = "Csomagolás + szállítás", formula = "450 + 1490"),
                TapeLine(label = "Fedezet", formula = "s2 - s3 - s4", isHighlighted = true),
            )
        )
    }
    var editingId by remember { mutableStateOf<String?>(null) }
    var draftFormula by remember { mutableStateOf("") }

    val evaluated = remember(lines) { DecimalEngine.evaluateTape(lines) }
    val activeLine = lines.firstOrNull { it.id == editingId }
    val activeFormula = activeLine?.formula ?: draftFormula
    val heroValue = remember(evaluated, editingId, draftFormula) {
        if (editingId != null) {
            evaluated.firstOrNull { it.line.id == editingId }?.value
        } else if (draftFormula.isNotEmpty()) {
            DecimalEngine.evaluateExpression(draftFormula)
        } else {
            evaluated.lastOrNull { it.line.isHighlighted }?.value ?: evaluated.lastOrNull()?.value
        }
    }

    fun updateFormula(next: String) {
        if (editingId != null) {
            lines = lines.map { if (it.id == editingId) it.copy(formula = next) else it }
        } else {
            draftFormula = next
        }
    }

    fun tapKey(k: String) {
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        when (k) {
            "AC" -> {
                if (activeFormula.isNotEmpty()) updateFormula("")
                else editingId = null
            }
            "⌫" -> if (activeFormula.isNotEmpty()) updateFormula(activeFormula.dropLast(1))
            "=" -> {
                if (editingId != null) {
                    editingId = null
                } else if (draftFormula.isNotBlank()) {
                    lines = lines + TapeLine(label = "Tétel #${lines.size + 1}", formula = draftFormula)
                    draftFormula = ""
                }
            }
            else -> updateFormula(activeFormula + k)
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 16.dp, vertical = 10.dp)
    ) {
        // Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "KALK",
                color = palette.ink,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                fontFamily = FontFamily.Monospace
            )
            Spacer(Modifier.weight(1f))
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(99.dp))
                    .background(palette.surface)
                    .clickable(onClick = onCycleTheme)
                    .padding(horizontal = 12.dp, vertical = 6.dp)
            ) {
                Text(
                    text = themeId.title,
                    color = palette.accent,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold
                )
            }
        }

        Spacer(Modifier.height(10.dp))

        // Live Editable Tape
        LazyColumn(
            modifier = Modifier
                .fillMaxWidth()
                .weight(1f),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            items(evaluated, key = { it.line.id }) { item ->
                val isEd = item.line.id == editingId
                val dimmed = editingId != null && !isEd && !item.line.isHighlighted
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (isEd) palette.accentSoft else palette.background)
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            editingId = if (isEd) null else item.line.id
                        }
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = item.line.label,
                            color = (if (item.line.isHighlighted) palette.accent else palette.ink)
                                .copy(alpha = if (dimmed) 0.4f else 1f),
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = item.line.formula.replace("*", "×").replace("/", "÷"),
                            color = palette.inkMuted.copy(alpha = if (dimmed) 0.4f else 1f),
                            fontSize = 11.5.sp,
                            fontFamily = FontFamily.Monospace
                        )
                    }
                    Text(
                        text = DecimalEngine.format(item.value, CurrencyCode.HUF, item.line.isPercent),
                        color = (if (item.line.isHighlighted) palette.accent else palette.ink)
                            .copy(alpha = if (dimmed) 0.4f else 1f),
                        fontSize = if (item.line.isHighlighted) 18.sp else 15.sp,
                        fontWeight = FontWeight.Bold,
                        fontFamily = FontFamily.Monospace
                    )
                }
            }
        }

        // Open Borderless Hero Display
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 10.dp),
            horizontalAlignment = Alignment.End
        ) {
            Text(
                text = activeFormula.replace("*", "×").replace("/", "÷").ifEmpty { " " },
                color = palette.inkMuted,
                fontSize = 15.sp,
                fontFamily = FontFamily.Monospace,
                maxLines = 1
            )
            Text(
                text = DecimalEngine.format(heroValue ?: BigDecimal.ZERO, CurrencyCode.HUF),
                color = palette.ink,
                fontSize = 42.sp,
                fontWeight = FontWeight.SemiBold,
                fontFamily = FontFamily.Monospace,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }

        // Clean Borderless Keypad
        val rows = listOf(
            listOf("AC", "⌫", "%", "÷"),
            listOf("7", "8", "9", "×"),
            listOf("4", "5", "6", "−"),
            listOf("1", "2", "3", "+"),
            listOf("00", "0", ",", "="),
        )
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            rows.forEach { row ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    row.forEach { k ->
                        val isEq = k == "="
                        val isOp = k in listOf("÷", "×", "−", "+")
                        val isFn = k in listOf("AC", "⌫", "%")
                        val bg = when {
                            isEq -> palette.accent
                            isOp -> palette.accentSoft
                            isFn -> palette.keyFn
                            else -> palette.key
                        }
                        val fg = when {
                            isEq -> palette.accentInk
                            isOp -> palette.accent
                            isFn -> palette.inkSecondary
                            else -> palette.ink
                        }
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(58.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(bg)
                                .clickable {
                                    tapKey(
                                        when (k) {
                                            "÷" -> "/"
                                            "×" -> "*"
                                            "−" -> "-"
                                            "," -> "."
                                            else -> k
                                        }
                                    )
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = k,
                                color = fg,
                                fontSize = if (isOp || isEq) 24.sp else 21.sp,
                                fontWeight = if (isEq) FontWeight.Bold else FontWeight.Medium
                            )
                        }
                    }
                }
            }
        }
    }
}
