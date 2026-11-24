package eu.kalkapp.kalk.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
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
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.math.BigDecimal

@Composable
fun SimpleCalculatorScreen(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val scope = rememberCoroutineScope()

    var historyOpen by remember { mutableStateOf(false) }
    var dragOffsetPx by remember { mutableFloatStateOf(0f) }
    var editingCustomVAT by remember { mutableStateOf(false) }
    var customVATText by remember { mutableStateOf("") }
    var showVATMenu by remember { mutableStateOf(false) }
    var copiedRecently by remember { mutableStateOf(false) }

    // Bouncy pop animation on '=' or '+/-ÁFA' just like iOS KeyframeAnimator!
    val popScale = remember { Animatable(1f) }
    fun triggerPop() {
        scope.launch {
            popScale.snapTo(1f)
            popScale.animateTo(1.075f, tween(95))
            popScale.animateTo(1f, spring(dampingRatio = 0.48f, stiffness = 420f))
        }
    }

    val revealProgress by animateFloatAsState(
        targetValue = when {
            historyOpen -> (1f + dragOffsetPx / 260f).coerceIn(0f, 1f)
            else -> (dragOffsetPx / 240f).coerceIn(0f, 1f)
        },
        animationSpec = spring(dampingRatio = 0.82f, stiffness = 480f),
        label = "mistReveal"
    )

    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        val screenH = maxHeight
        val keypadGap = 10.dp
        val keyHeight = ((screenH * 0.54f - keypadGap * 4) / 5).coerceIn(54.dp, 72.dp)

        Box(modifier = Modifier.fillMaxSize()) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 16.dp)
                    .padding(bottom = 12.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                // Upper frosted-mist area + Giant Readout
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .pointerInput(historyOpen, vm.simpleLog.size) {
                            detectVerticalDragGestures(
                                onVerticalDrag = { _, delta ->
                                    if (vm.simpleLog.isNotEmpty()) {
                                        dragOffsetPx = (dragOffsetPx + delta).coerceIn(-220f, 280f)
                                    }
                                },
                                onDragEnd = {
                                    if (!historyOpen && dragOffsetPx > 85f && vm.simpleLog.isNotEmpty()) {
                                        historyOpen = true
                                    } else if (historyOpen && dragOffsetPx < -75f) {
                                        historyOpen = false
                                    }
                                    dragOffsetPx = 0f
                                },
                                onDragCancel = { dragOffsetPx = 0f }
                            )
                        },
                    verticalArrangement = Arrangement.SpaceBetween
                ) {
                    // Frosted-mist history peek
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 2.dp)
                    ) {
                        if (vm.simpleLog.isNotEmpty()) {
                            Column(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                // Subtle pull handle capsule
                                Row(
                                    modifier = Modifier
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
                                            .background(p.accent.copy(alpha = 0.75f))
                                    )
                                    Text(
                                        text = if (hu) "Előzmények · ${vm.simpleLog.size}" else "History · ${vm.simpleLog.size}",
                                        color = p.inkSecondary,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.SemiBold
                                    )
                                }

                                // Misty blurred lines behind glass that progressively sharpen as you pull down!
                                if (!historyOpen) {
                                    val blurDp = ((1f - revealProgress) * 4.2f).dp
                                    val mistAlpha = (0.34f + revealProgress * 0.58f).coerceIn(0.2f, 0.95f)
                                    Box(
                                        modifier = Modifier
                                            .padding(top = 8.dp)
                                            .fillMaxWidth()
                                            .clickable(
                                                interactionSource = remember { MutableInteractionSource() },
                                                indication = null
                                            ) { historyOpen = true }
                                    ) {
                                        Column(
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .blur(blurDp)
                                                .alpha(mistAlpha),
                                            horizontalAlignment = Alignment.End,
                                            verticalArrangement = Arrangement.spacedBy(3.dp)
                                        ) {
                                            vm.simpleLog.take(3).reversed().forEachIndexed { idx, item ->
                                                Text(
                                                    text = "${item.expression} ${item.result}",
                                                    style = tabularStyle(
                                                        fontSize = if (idx == 2) 14.sp else 12.5.sp,
                                                        fontWeight = FontWeight.Medium,
                                                        color = p.inkSecondary,
                                                        mono = true
                                                    ),
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis
                                                )
                                            }
                                        }
                                        Box(
                                            modifier = Modifier
                                                .matchParentSize()
                                                .background(
                                                    Brush.verticalGradient(
                                                        listOf(
                                                            p.background.copy(alpha = 0.72f * (1f - revealProgress)),
                                                            Color.Transparent
                                                        )
                                                    )
                                                )
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Giant Hero Number + Live Expression Preview
                    val displayStr = vm.simpleDisplayString
                    val exprPreview = if (vm.simpleLastExpression.isNotBlank()) {
                        vm.simpleLastExpression
                    } else if (vm.simpleInput.drop(1).any { "+-*/%".contains(it) }) {
                        DecimalEngine.prettifyOperators(vm.simpleInput)
                    } else ""

                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 4.dp, vertical = 6.dp)
                            .clickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null
                            ) {
                                vm.copyToClipboard(displayStr)
                                copiedRecently = true
                                scope.launch { delay(1200); copiedRecently = false }
                            },
                        horizontalAlignment = Alignment.End
                    ) {
                        Text(
                            text = exprPreview.ifEmpty { " " },
                            style = tabularStyle(
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Medium,
                                color = p.inkSecondary,
                                mono = true
                            ),
                            maxLines = 2,
                            textAlign = TextAlign.End
                        )
                        Spacer(Modifier.height(2.dp))

                        val dynSize = when {
                            displayStr.length > 14 -> 36.sp
                            displayStr.length > 11 -> 46.sp
                            displayStr.length > 8 -> 58.sp
                            displayStr.length > 6 -> 70.sp
                            else -> 82.sp
                        }

                        AnimatedContent(
                            targetState = displayStr,
                            transitionSpec = {
                                fadeIn(tween(110)) togetherWith fadeOut(tween(90))
                            },
                            label = "heroNum"
                        ) { targetStr ->
                            Text(
                                text = targetStr,
                                style = tabularStyle(
                                    fontSize = dynSize,
                                    fontWeight = FontWeight.Bold,
                                    color = p.ink,
                                    letterSpacing = (-1.8).sp
                                ),
                                maxLines = 1,
                                softWrap = false,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.graphicsLayer {
                                    scaleX = popScale.value
                                    scaleY = popScale.value
                                    transformOrigin = TransformOrigin(1f, 0.5f)
                                }
                            )
                        }
                    }
                }

                // Action Strip: + ÁFA | − ÁFA | % VAT chip | Copy | Send to Tape
                val vatLabel = Formatting.formatDecimal(vm.defaultVAT, 1, 0, vm.language)
                val addedLocked = vm.simpleVATState == SimpleVATState.ADDED
                val strippedLocked = vm.simpleVATState == SimpleVATState.STRIPPED

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(7.dp)
                ) {
                    if (!editingCustomVAT) {
                        val addBg by animateColorAsState(if (addedLocked) p.accent else p.surface, label = "addVatBg")
                        Box(
                            modifier = Modifier
                                .height(38.dp)
                                .clip(CircleShape)
                                .background(addBg)
                                .border(1.dp, if (addedLocked) p.accent else p.borderStrong, CircleShape)
                                .kalkKeyClickable(0.94f) {
                                    vm.simpleAddVAT()
                                    triggerPop()
                                }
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

                        val stripBg by animateColorAsState(if (strippedLocked) p.accent else p.surface, label = "stripVatBg")
                        Box(
                            modifier = Modifier
                                .height(38.dp)
                                .clip(CircleShape)
                                .background(stripBg)
                                .border(1.dp, if (strippedLocked) p.accent else p.borderStrong, CircleShape)
                                .kalkKeyClickable(0.94f) {
                                    vm.simpleRemoveVAT()
                                    triggerPop()
                                }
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
                    }

                    // Inline VAT % chip
                    Box {
                        if (editingCustomVAT) {
                            Row(
                                modifier = Modifier
                                    .height(38.dp)
                                    .clip(CircleShape)
                                    .background(p.surfaceElevated)
                                    .border(1.5.dp, p.accent, CircleShape)
                                    .padding(horizontal = 12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                BasicTextField(
                                    value = customVATText,
                                    onValueChange = { customVATText = it },
                                    singleLine = true,
                                    textStyle = TextStyle(
                                        color = p.ink,
                                        fontSize = 14.sp,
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
                                    modifier = Modifier.width(44.dp)
                                )
                                Text("%", color = p.accent, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                                Spacer(Modifier.width(6.dp))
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
                                    .border(1.dp, p.accent.copy(alpha = 0.4f), CircleShape)
                                    .kalkKeyClickable(0.94f) { showVATMenu = true }
                                    .padding(horizontal = 11.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(3.dp)
                            ) {
                                Text(
                                    text = "$vatLabel%",
                                    style = tabularStyle(12.5.sp, FontWeight.Bold, p.accent, mono = true)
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

                    if (!editingCustomVAT) {
                        // Copy button with checkmark bounce
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .background(if (copiedRecently) p.positiveSoft else p.surface)
                                .border(1.dp, if (copiedRecently) p.positive else p.border, CircleShape)
                                .kalkKeyClickable(0.90f) {
                                    vm.copyToClipboard(vm.simpleDisplayString)
                                    copiedRecently = true
                                    scope.launch { delay(1200); copiedRecently = false }
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            KalkVectorIcon(
                                glyph = if (copiedRecently) KalkGlyph.CHECK else KalkGlyph.COPY,
                                tint = if (copiedRecently) p.positive else p.inkSecondary,
                                size = 16.dp
                            )
                        }

                        // Send to Tape button
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .background(p.surface)
                                .border(1.dp, p.border, CircleShape)
                                .kalkKeyClickable(0.90f) { vm.sendSimpleToTape() },
                            contentAlignment = Alignment.Center
                        ) {
                            KalkVectorIcon(KalkGlyph.SEND_TAPE, p.accent, 17.dp)
                        }
                    }
                }

                // Luxury 5x4 Tactile Keypad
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
                    verticalArrangement = Arrangement.spacedBy(keypadGap)
                ) {
                    rows.forEach { row ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(keypadGap)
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
                                val keyShape = RoundedCornerShape(22.dp)

                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(keyHeight)
                                        .then(
                                            if (isEquals) Modifier.shadow(10.dp, keyShape, spotColor = p.accent, ambientColor = p.accent)
                                            else Modifier
                                        )
                                        .clip(keyShape)
                                        .background(bg)
                                        .border(
                                            width = 1.dp,
                                            color = if (isEquals) p.accent else if (isOp) p.accent.copy(alpha = 0.28f) else p.border,
                                            shape = keyShape
                                        )
                                        .kalkKeyClickable(pressedScale = 0.91f) {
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
                                                "=" -> {
                                                    vm.simpleEquals()
                                                    triggerPop()
                                                }
                                                else -> vm.simpleTapDigit(key)
                                            }
                                        },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(
                                        text = if (key == "AC" && vm.simpleInput != "0" && !vm.simpleJustEvaluated) "C" else key,
                                        style = tabularStyle(
                                            fontSize = if (isOp || isEquals) 27.sp else 24.sp,
                                            fontWeight = if (isOp || isEquals) FontWeight.Bold else FontWeight.SemiBold,
                                            color = fg
                                        )
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // Frosted History Overlay Drawer (slides down from top with backdrop dimming!)
            AnimatedVisibility(
                visible = historyOpen && vm.simpleLog.isNotEmpty(),
                enter = fadeIn(tween(200)),
                exit = fadeOut(tween(180))
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.42f))
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null
                        ) { historyOpen = false }
                )
            }

            AnimatedVisibility(
                visible = historyOpen && vm.simpleLog.isNotEmpty(),
                enter = slideInVertically(
                    initialOffsetY = { -it },
                    animationSpec = spring(dampingRatio = 0.78f, stiffness = 460f)
                ) + fadeIn(),
                exit = slideOutVertically(
                    targetOffsetY = { -it },
                    animationSpec = spring(dampingRatio = 0.85f, stiffness = 520f)
                ) + fadeOut()
            ) {
                Column(
                    modifier = Modifier
                        .padding(horizontal = 12.dp, vertical = 6.dp)
                        .fillMaxWidth()
                        .heightIn(max = screenH * 0.62f)
                        .shadow(20.dp, RoundedCornerShape(24.dp))
                        .clip(RoundedCornerShape(24.dp))
                        .background(p.surface.copy(alpha = 0.97f))
                        .border(1.dp, p.borderStrong, RoundedCornerShape(24.dp))
                        .padding(16.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            text = if (hu) "SZÁMOLÁSI ELŐZMÉNYEK" else "CALCULATION HISTORY",
                            color = p.inkMuted,
                            fontSize = 10.5.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                            Text(
                                text = if (hu) "Törlés" else "Clear",
                                color = p.danger,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.clickable {
                                    vm.clearSimpleLog()
                                    historyOpen = false
                                }
                            )
                            Text(
                                text = if (hu) "Kész" else "Done",
                                color = p.accent,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.clickable { historyOpen = false }
                            )
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    LazyColumn(verticalArrangement = Arrangement.spacedBy(7.dp)) {
                        items(vm.simpleLog, key = { it.id }) { item ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(13.dp))
                                    .background(p.surfaceElevated)
                                    .border(1.dp, p.border, RoundedCornerShape(13.dp))
                                    .kalkKeyClickable(0.97f) {
                                        vm.reuseSimpleLogItem(item)
                                        historyOpen = false
                                    }
                                    .padding(horizontal = 12.dp, vertical = 10.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    text = item.expression,
                                    style = tabularStyle(12.5.sp, FontWeight.Medium, p.inkSecondary, mono = true),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f)
                                )
                                Spacer(Modifier.width(10.dp))
                                Text(
                                    text = item.result,
                                    style = tabularStyle(15.sp, FontWeight.Bold, p.ink, mono = true)
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
