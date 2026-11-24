package eu.kalkapp.kalk.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.CurrencyCode
import eu.kalkapp.kalk.engine.DecimalEngine
import java.math.BigDecimal

/**
 * Dedicated compact UI optimized for the Samsung Galaxy Z Flip5 3.4" Flex Window (720×748 px).
 * Zero clutter: giant crisp number, 1-tap +27% / Nettó / EUR→Ft pills, and ergonomic 4×4 keypad.
 */
@Composable
fun CoverScreenCalculator(
    palette: KalkPalette,
    vatRate: BigDecimal = BigDecimal(27),
    eurHufRate: BigDecimal = BigDecimal("405.00"),
) {
    val haptic = LocalHapticFeedback.current
    var expr by remember { mutableStateOf("") }
    var fxOverlay by remember { mutableStateOf(false) }
    var vatState by remember { mutableStateOf(0) } // 0 = none, 1 = added, -1 = stripped
    var vatBase by remember { mutableStateOf<BigDecimal?>(null) }

    val result = remember(expr) { DecimalEngine.evaluateExpression(expr) }
    val displayText = remember(result, expr, fxOverlay) {
        if (fxOverlay && result != null) {
            DecimalEngine.format(result.multiply(eurHufRate), CurrencyCode.HUF)
        } else if (result != null) {
            DecimalEngine.format(result)
        } else if (expr.isEmpty()) {
            "0"
        } else {
            expr
        }
    }

    fun tap(k: String) {
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        fxOverlay = false
        when (k) {
            "C" -> { expr = ""; vatState = 0; vatBase = null }
            "⌫" -> { if (expr.isNotEmpty()) expr = expr.dropLast(1); vatState = 0; vatBase = null }
            "=" -> {
                result?.let { expr = it.stripTrailingZeros().toPlainString() }
                vatState = 0; vatBase = null
            }
            "+ÁFA" -> {
                if (vatState == 1) return
                if (vatState == -1 && vatBase != null) {
                    expr = vatBase!!.stripTrailingZeros().toPlainString()
                    vatState = 0; vatBase = null
                } else {
                    result?.let {
                        vatBase = it; vatState = 1
                        expr = DecimalEngine.applyVAT(it, vatRate, add = true).stripTrailingZeros().toPlainString()
                    }
                }
            }
            "Nettó" -> {
                if (vatState == -1) return
                if (vatState == 1 && vatBase != null) {
                    expr = vatBase!!.stripTrailingZeros().toPlainString()
                    vatState = 0; vatBase = null
                } else {
                    result?.let {
                        vatBase = it; vatState = -1
                        expr = DecimalEngine.applyVAT(it, vatRate, add = false).stripTrailingZeros().toPlainString()
                    }
                }
            }
            "€→Ft" -> {
                fxOverlay = !fxOverlay
            }
            else -> { expr += k; vatState = 0; vatBase = null }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(palette.background)
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        // Top mini bar: KALK brand + 1-tap VAT & EUR->Ft pills
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(5.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "KALK",
                color = palette.accent,
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                fontFamily = FontFamily.Monospace
            )
            Spacer(Modifier.weight(1f))
            CoverPill("+27%", palette.surfaceElevated, palette.inkSecondary) { tap("+ÁFA") }
            CoverPill("Nettó", palette.surfaceElevated, palette.inkSecondary) { tap("Nettó") }
            CoverPill(
                "€→Ft",
                if (fxOverlay) palette.accent else palette.accentSoft,
                if (fxOverlay) palette.accentInk else palette.accent
            ) { tap("€→Ft") }
        }

        // Giant razor-sharp display
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .weight(0.9f),
            verticalArrangement = Arrangement.Bottom,
            horizontalAlignment = Alignment.End
        ) {
            if (expr.isNotEmpty() && expr != displayText) {
                Text(
                    text = expr.replace("*", "×").replace("/", "÷"),
                    color = palette.inkMuted,
                    fontSize = 13.sp,
                    fontFamily = FontFamily.Monospace,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Text(
                text = displayText,
                color = if (fxOverlay) palette.accent else palette.ink,
                fontSize = 36.sp,
                fontWeight = FontWeight.SemiBold,
                fontFamily = FontFamily.Monospace,
                textAlign = TextAlign.End,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }

        // Compact 4×4 Cover Screen Keypad
        val rows = listOf(
            listOf("7", "8", "9", "÷"),
            listOf("4", "5", "6", "×"),
            listOf("1", "2", "3", "−"),
            listOf("C", "0", "=", "+"),
        )
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .weight(2.2f),
            verticalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            rows.forEach { row ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(1f),
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    row.forEach { k ->
                        val isEq = k == "="
                        val isOp = k in listOf("÷", "×", "−", "+")
                        val isFn = k == "C"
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
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(13.dp))
                                .background(bg)
                                .clickable {
                                    tap(
                                        when (k) {
                                            "÷" -> "/"
                                            "×" -> "*"
                                            "−" -> "-"
                                            else -> k
                                        }
                                    )
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = k,
                                color = fg,
                                fontSize = if (isOp || isEq) 21.sp else 19.sp,
                                fontWeight = if (isEq) FontWeight.Bold else FontWeight.Medium
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CoverPill(
    text: String,
    bg: androidx.compose.ui.graphics.Color,
    fg: androidx.compose.ui.graphics.Color,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(99.dp))
            .background(bg)
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        contentAlignment = Alignment.Center
    ) {
        Text(text = text, color = fg, fontSize = 10.sp, fontWeight = FontWeight.Bold)
    }
}
