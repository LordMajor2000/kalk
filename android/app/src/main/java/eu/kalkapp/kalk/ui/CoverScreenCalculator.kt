package eu.kalkapp.kalk.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.Formatting
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import eu.kalkapp.kalk.viewmodel.SimpleVATState

private enum class CoverTab { CALC, TAPE, FX }

/**
 * Samsung Galaxy Z Flip5 3.4" Flex Window (Cover Screen: ~720x748px)
 * Shares the exact same `KalkViewModel` as the unfolded main display!
 */
@Composable
fun CoverScreenCalculator(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    var tab by remember { mutableStateOf(CoverTab.CALC) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.background)
            .padding(horizontal = 8.dp, vertical = 6.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        // Ultra-compact top bar for 3.4" Flex Window
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                KalkMark(top = p.inkSecondary, bottom = p.accent, size = 18.dp)
                Text("KALK", color = p.ink, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.5.sp)
            }

            Row(
                modifier = Modifier
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.border, CircleShape)
                    .padding(2.dp),
                horizontalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                listOf(
                    CoverTab.CALC to (if (hu) "Számol" else "Calc"),
                    CoverTab.TAPE to (if (hu) "Szalag" else "Tape"),
                    CoverTab.FX to "FX"
                ).forEach { (t, label) ->
                    val active = tab == t
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(if (active) p.accent else androidx.compose.ui.graphics.Color.Transparent)
                            .clickable { tab = t }
                            .padding(horizontal = 8.dp, vertical = 3.dp)
                    ) {
                        Text(
                            text = label,
                            color = if (active) p.accentInk else p.inkSecondary,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
        }

        when (tab) {
            CoverTab.CALC -> {
                val display = vm.simpleDisplayString
                val vatStr = Formatting.formatDecimal(vm.defaultVAT, 1, 0, vm.language)
                val addLocked = vm.simpleVATState == SimpleVATState.ADDED
                val stripLocked = vm.simpleVATState == SimpleVATState.STRIPPED

                // Compact display + single-apply VAT pills
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 2.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(if (addLocked) p.accent else p.surface)
                                .border(1.dp, p.border, CircleShape)
                                .kalkKeyClickable(0.94f) { vm.simpleAddVAT() }
                                .padding(horizontal = 7.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = if (addLocked) "✓+$vatStr%" else "+$vatStr%",
                                color = if (addLocked) p.accentInk else p.ink,
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        Box(
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(if (stripLocked) p.accent else p.surface)
                                .border(1.dp, p.border, CircleShape)
                                .kalkKeyClickable(0.94f) { vm.simpleRemoveVAT() }
                                .padding(horizontal = 7.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = if (stripLocked) "✓−$vatStr%" else "−$vatStr%",
                                color = if (stripLocked) p.accentInk else p.ink,
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }

                    Text(
                        text = display,
                        color = p.ink,
                        fontSize = if (display.length > 10) 22.sp else 28.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.clickable { vm.copyToClipboard(display) }
                    )
                }

                // 5x4 thumb-friendly grid for 3.4" square screen
                val decSep = if (hu) "," else "."
                val rows = listOf(
                    listOf("AC", "⌫", "%", "÷"),
                    listOf("7", "8", "9", "×"),
                    listOf("4", "5", "6", "−"),
                    listOf("1", "2", "3", "+"),
                    listOf("±", "0", decSep, "=")
                )
                Column(
                    modifier = Modifier.weight(1f),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    rows.forEach { r ->
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            r.forEach { key ->
                                val isEq = key == "="
                                val isOp = key in listOf("÷", "×", "−", "+")
                                val bg = when {
                                    isEq -> p.accent
                                    isOp -> p.accentSoft
                                    key in listOf("AC", "⌫", "%", "±") -> p.keyFn
                                    else -> p.key
                                }
                                val fg = when {
                                    isEq -> p.accentInk
                                    isOp -> p.accent
                                    else -> p.ink
                                }
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .fillMaxHeight()
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(bg)
                                        .kalkKeyClickable {
                                            when (key) {
                                                "AC" -> vm.simpleClear()
                                                "⌫" -> vm.simpleBackspace()
                                                "%" -> vm.simpleTapPercent()
                                                "÷" -> vm.simpleTapOperator("/")
                                                "×" -> vm.simpleTapOperator("*")
                                                "−" -> vm.simpleTapOperator("-")
                                                "+" -> vm.simpleTapOperator("+")
                                                "±" -> vm.simpleToggleSign()
                                                ",", "." -> vm.simpleTapDecimal()
                                                "=" -> vm.simpleEquals()
                                                else -> vm.simpleTapDigit(key)
                                            }
                                        },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(key, color = fg, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }

            CoverTab.TAPE -> {
                val sheet = vm.activeSheet
                val evs = vm.evaluatedLines
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .padding(top = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(sheet.title, color = p.ink, fontSize = 13.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                        vm.heroEvaluatedLine?.let { hero ->
                            Text(
                                text = Formatting.formatLineValue(hero, vm.language),
                                color = p.accent,
                                fontSize = 14.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                    LazyColumn(
                        modifier = Modifier.fillMaxSize(),
                        verticalArrangement = Arrangement.spacedBy(4.dp)
                    ) {
                        items(evs, key = { it.line.id }) { ev ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (ev.line.isHighlightedResult) p.accentSoft else p.surface)
                                    .padding(horizontal = 8.dp, vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(
                                    text = ev.line.label.ifBlank { ev.line.formula },
                                    color = if (ev.line.isHighlightedResult) p.accent else p.inkSecondary,
                                    fontSize = 11.5.sp,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                Text(
                                    text = Formatting.formatLineValue(ev, vm.language),
                                    color = if (ev.line.isHighlightedResult) p.accent else p.ink,
                                    fontSize = 12.sp,
                                    fontFamily = FontFamily.Monospace,
                                    fontWeight = FontWeight.Bold
                                )
                            }
                        }
                    }
                }
            }

            CoverTab.FX -> {
                val quote = vm.currentFXQuote
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .padding(top = 6.dp),
                    verticalArrangement = Arrangement.SpaceEvenly
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(p.surface)
                            .padding(10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        CurrencyMonogram(vm.fxFrom, p, size = 28.dp, highlighted = true)
                        Text(
                            text = Formatting.formatCurrency(quote.sourceAmount, vm.fxFrom, vm.language),
                            color = p.ink,
                            fontSize = 18.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = "1 ${vm.fxFrom.name} = ${Formatting.formatDecimal(quote.effectiveRate, 2, 2, vm.language)} ${vm.fxTo.name}",
                            color = p.inkMuted,
                            fontSize = 11.sp,
                            fontFamily = FontFamily.Monospace
                        )
                        Box(
                            modifier = Modifier
                                .size(30.dp)
                                .clip(CircleShape)
                                .background(p.surfaceElevated)
                                .clickable { vm.swapFXCurrencies() },
                            contentAlignment = Alignment.Center
                        ) {
                            KalkVectorIcon(KalkGlyph.SWAP, p.accent, 14.dp)
                        }
                    }

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(p.accentSoft)
                            .border(1.dp, p.accent.copy(alpha = 0.4f), RoundedCornerShape(12.dp))
                            .padding(10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        CurrencyMonogram(vm.fxTo, p, size = 28.dp)
                        Text(
                            text = Formatting.formatCurrency(quote.netTargetAmount, vm.fxTo, vm.language),
                            color = p.accent,
                            fontSize = 20.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
        }
    }
}
