package eu.kalkapp.kalk.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.DecimalEngine
import eu.kalkapp.kalk.engine.Formatting
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import eu.kalkapp.kalk.viewmodel.SimpleVATState
import java.math.BigDecimal

@Composable
fun SimpleCalculatorScreen(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    var historyOpen by remember { mutableStateOf(false) }
    var editingCustomVAT by remember { mutableStateOf(false) }
    var customVATText by remember { mutableStateOf("") }
    var showVATMenu by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 14.dp, vertical = 6.dp),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        // Top display + frosted-mist history peek / drawer
        Column(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .pointerInput(historyOpen) {
                    detectVerticalDragGestures { _, dragAmount ->
                        if (dragAmount > 18f && !historyOpen && vm.simpleLog.isNotEmpty()) {
                            historyOpen = true
                        } else if (dragAmount < -18f && historyOpen) {
                            historyOpen = false
                        }
                    }
                },
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            // Frosted-mist history peek OR expanded drawer
            Column(modifier = Modifier.fillMaxWidth()) {
                if (vm.simpleLog.isNotEmpty()) {
                    Row(
                        modifier = Modifier
                            .align(Alignment.CenterHorizontally)
                            .clip(CircleShape)
                            .background(p.surface)
                            .border(1.dp, p.border, CircleShape)
                            .clickable { historyOpen = !historyOpen }
                            .padding(horizontal = 12.dp, vertical = 5.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .width(18.dp)
                                .height(3.dp)
                                .clip(CircleShape)
                                .background(p.inkMuted)
                        )
                        Text(
                            text = if (hu) "Előzmények (${vm.simpleLog.size})" else "History (${vm.simpleLog.size})",
                            color = p.inkSecondary,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }

                AnimatedVisibility(
                    visible = historyOpen,
                    enter = expandVertically() + fadeIn(),
                    exit = shrinkVertically() + fadeOut()
                ) {
                    Column(
                        modifier = Modifier
                            .padding(top = 8.dp)
                            .fillMaxWidth()
                            .heightIn(max = 210.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(p.surface)
                            .border(1.dp, p.borderStrong, RoundedCornerShape(18.dp))
                            .padding(12.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = if (hu) "SZÁMOLÁSI ELŐZMÉNYEK" else "CALCULATION HISTORY",
                                color = p.inkMuted,
                                fontSize = 10.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                            Text(
                                text = if (hu) "Törlés" else "Clear",
                                color = p.danger,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.clickable {
                                    vm.clearSimpleLog()
                                    historyOpen = false
                                }
                            )
                        }
                        Spacer(Modifier.height(6.dp))
                        LazyColumn(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            items(vm.simpleLog, key = { it.id }) { item ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(p.surfaceElevated.copy(alpha = 0.55f))
                                        .clickable {
                                            vm.reuseSimpleLogItem(item)
                                            historyOpen = false
                                        }
                                        .padding(horizontal = 10.dp, vertical = 8.dp),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = item.expression,
                                        color = p.inkSecondary,
                                        fontSize = 12.sp,
                                        fontFamily = FontFamily.Monospace,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        text = item.result,
                                        color = p.ink,
                                        fontSize = 14.sp,
                                        fontFamily = FontFamily.Monospace,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                            }
                        }
                    }
                }

                // Misty blurred peek when drawer is closed
                if (!historyOpen && vm.simpleLog.isNotEmpty()) {
                    Box(
                        modifier = Modifier
                            .padding(top = 6.dp)
                            .fillMaxWidth()
                            .clickable { historyOpen = true }
                    ) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .blur(3.5.dp)
                                .alpha(0.36f),
                            horizontalAlignment = Alignment.End,
                            verticalArrangement = Arrangement.spacedBy(2.dp)
                        ) {
                            vm.simpleLog.take(2).reversed().forEach { item ->
                                Text(
                                    text = "${item.expression} ${item.result}",
                                    color = p.inkSecondary,
                                    fontSize = 13.sp,
                                    fontFamily = FontFamily.Monospace,
                                    maxLines = 1
                                )
                            }
                        }
                        Box(
                            modifier = Modifier
                                .matchParentSize()
                                .background(
                                    Brush.verticalGradient(
                                        listOf(p.background.copy(alpha = 0.65f), Color.Transparent)
                                    )
                                )
                        )
                    }
                }
            }

            // Giant main display
            val displayStr = vm.simpleDisplayString
            val exprPreview = if (vm.simpleLastExpression.isNotBlank()) {
                vm.simpleLastExpression
            } else if (vm.simpleInput.drop(1).any { "+-*/%".contains(it) }) {
                DecimalEngine.prettifyOperators(vm.simpleInput)
            } else ""

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 8.dp)
                    .clickable { vm.copyToClipboard(displayStr) },
                horizontalAlignment = Alignment.End
            ) {
                if (exprPreview.isNotEmpty()) {
                    Text(
                        text = exprPreview,
                        color = p.inkSecondary,
                        fontSize = 17.sp,
                        fontFamily = FontFamily.Monospace,
                        maxLines = 2,
                        textAlign = TextAlign.End
                    )
                    Spacer(Modifier.height(4.dp))
                }
                val dynSize = when {
                    displayStr.length > 14 -> 32.sp
                    displayStr.length > 10 -> 42.sp
                    displayStr.length > 7 -> 52.sp
                    else -> 64.sp
                }
                Text(
                    text = displayStr,
                    color = p.ink,
                    fontSize = dynSize,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    softWrap = false,
                    overflow = TextOverflow.Ellipsis,
                    letterSpacing = (-1).sp
                )
            }
        }

        // Action strip: + ÁFA | − ÁFA | Editable % chip | Copy | Send to Tape
        val vatLabel = Formatting.formatDecimal(vm.defaultVAT, 1, 0, vm.language)
        val addedLocked = vm.simpleVATState == SimpleVATState.ADDED
        val strippedLocked = vm.simpleVATState == SimpleVATState.STRIPPED

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(bottom = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(7.dp)
        ) {
            // + ÁFA
            Box(
                modifier = Modifier
                    .height(38.dp)
                    .clip(CircleShape)
                    .background(if (addedLocked) p.accent else p.surface)
                    .border(1.dp, if (addedLocked) p.accent else p.border, CircleShape)
                    .kalkKeyClickable(0.95f) { vm.simpleAddVAT() }
                    .padding(horizontal = 13.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (addedLocked) "✓ +ÁFA" else "+ ÁFA",
                    color = if (addedLocked) p.accentInk else p.ink,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.Bold
                )
            }

            // − ÁFA
            Box(
                modifier = Modifier
                    .height(38.dp)
                    .clip(CircleShape)
                    .background(if (strippedLocked) p.accent else p.surface)
                    .border(1.dp, if (strippedLocked) p.accent else p.border, CircleShape)
                    .kalkKeyClickable(0.95f) { vm.simpleRemoveVAT() }
                    .padding(horizontal = 13.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (strippedLocked) "✓ −ÁFA" else "− ÁFA",
                    color = if (strippedLocked) p.accentInk else p.ink,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.Bold
                )
            }

            // Inline VAT % chip with dropdown + custom input
            Box {
                if (editingCustomVAT) {
                    Row(
                        modifier = Modifier
                            .height(38.dp)
                            .clip(CircleShape)
                            .background(p.surfaceElevated)
                            .border(1.dp, p.accent, CircleShape)
                            .padding(horizontal = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        BasicTextField(
                            value = customVATText,
                            onValueChange = { customVATText = it },
                            singleLine = true,
                            textStyle = TextStyle(
                                color = p.ink,
                                fontSize = 13.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.End
                            ),
                            cursorBrush = SolidColor(p.accent),
                            keyboardOptions = KeyboardOptions(
                                keyboardType = KeyboardType.Decimal,
                                imeAction = ImeAction.Done
                            ),
                            keyboardActions = KeyboardActions(onDone = {
                                Formatting.parseUserDecimal(customVATText)?.let { vm.updateDefaultVAT(it) }
                                editingCustomVAT = false
                            }),
                            modifier = Modifier.width(38.dp)
                        )
                        Text("%", color = p.accent, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.width(4.dp))
                        Box(
                            modifier = Modifier
                                .size(22.dp)
                                .clip(CircleShape)
                                .background(p.accent)
                                .clickable {
                                    Formatting.parseUserDecimal(customVATText)?.let { vm.updateDefaultVAT(it) }
                                    editingCustomVAT = false
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            KalkVectorIcon(KalkGlyph.CHECK, p.accentInk, 12.dp)
                        }
                    }
                } else {
                    Row(
                        modifier = Modifier
                            .height(38.dp)
                            .clip(CircleShape)
                            .background(p.accentSoft)
                            .border(1.dp, p.accent.copy(alpha = 0.35f), CircleShape)
                            .clickable { showVATMenu = true }
                            .padding(horizontal = 11.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(3.dp)
                    ) {
                        Text(
                            text = "$vatLabel%",
                            color = p.accent,
                            fontSize = 12.5.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                        KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.accent, 11.dp)
                    }
                }

                DropdownMenu(
                    expanded = showVATMenu,
                    onDismissRequest = { showVATMenu = false },
                    modifier = Modifier.background(p.surfaceElevated)
                ) {
                    listOf("27", "18", "5", "0").forEach { preset ->
                        DropdownMenuItem(
                            text = { Text("$preset%", color = p.ink, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold) },
                            onClick = {
                                vm.updateDefaultVAT(BigDecimal(preset))
                                showVATMenu = false
                            }
                        )
                    }
                    DropdownMenuItem(
                        text = { Text(if (hu) "Egyedi %…" else "Custom %…", color = p.accent, fontWeight = FontWeight.Bold) },
                        onClick = {
                            customVATText = vatLabel
                            showVATMenu = false
                            editingCustomVAT = true
                        }
                    )
                }
            }

            Spacer(Modifier.weight(1f))

            // Copy icon button
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.border, CircleShape)
                    .kalkKeyClickable(0.92f) { vm.copyToClipboard(vm.simpleDisplayString) },
                contentAlignment = Alignment.Center
            ) {
                KalkVectorIcon(KalkGlyph.COPY, p.inkSecondary, 16.dp)
            }

            // Send to Tape button
            Box(
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.border, CircleShape)
                    .kalkKeyClickable(0.92f) { vm.sendSimpleToTape() },
                contentAlignment = Alignment.Center
            ) {
                KalkVectorIcon(KalkGlyph.SEND_TAPE, p.accent, 17.dp)
            }
        }

        // 5x4 Keypad
        val decSep = if (hu) "," else "."
        val rows = listOf(
            listOf("AC", "⌫", "%", "÷"),
            listOf("7", "8", "9", "×"),
            listOf("4", "5", "6", "−"),
            listOf("1", "2", "3", "+"),
            listOf("±", "0", decSep, "=")
        )

        Column(
            modifier = Modifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            rows.forEach { row ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    row.forEach { key ->
                        val isEquals = key == "="
                        val isOp = key in listOf("÷", "×", "−", "+")
                        val isFn = key in listOf("AC", "⌫", "%", "±")

                        val bg = when {
                            isEquals -> p.accent
                            isOp -> p.accentSoft
                            isFn -> p.keyFn
                            else -> p.key
                        }
                        val fg = when {
                            isEquals -> p.accentInk
                            isOp -> p.accent
                            key == "AC" && vm.simpleInput != "0" -> p.danger
                            isFn -> p.inkSecondary
                            else -> p.ink
                        }

                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(62.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(bg)
                                .border(1.dp, p.border, RoundedCornerShape(18.dp))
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
                            Text(
                                text = if (key == "AC" && vm.simpleInput != "0" && !vm.simpleJustEvaluated) "C" else key,
                                color = fg,
                                fontSize = if (isOp || isEquals) 25.sp else 23.sp,
                                fontWeight = if (isOp || isEquals) FontWeight.Bold else FontWeight.SemiBold
                            )
                        }
                    }
                }
            }
        }
    }
}
