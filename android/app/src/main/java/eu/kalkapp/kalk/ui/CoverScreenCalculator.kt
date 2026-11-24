package eu.kalkapp.kalk.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.DecimalEngine
import eu.kalkapp.kalk.engine.Formatting
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import eu.kalkapp.kalk.viewmodel.SimpleVATState
import kotlinx.coroutines.launch

/**
 * Bespoke Samsung Galaxy Z Flip5 3.4" Flex Window (748x720 px = 374x360 dp) instrument UI.
 * - Respects the Flip5 bottom folder-tab camera cutout (`WindowInsets.displayCutout`)
 * - Supports fluid horizontal swipe (`HorizontalPager`) across 3 dedicated Flex decks:
 *   0: Számol (OLED tactile calculator + single-apply VAT + pop physics)
 *   1: Szalag (Live active sheet + 1-tap sheet switcher + hero badge)
 *   2: Árfolyam (Live EUR/HUF + real Canvas sparkline + quick amount presets + swap)
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun CoverScreenCalculator(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val scope = rememberCoroutineScope()
    val pagerState = rememberPagerState(initialPage = 0, pageCount = { 3 })

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(p.background)
            .windowInsetsPadding(WindowInsets.displayCutout)
            .padding(horizontal = 10.dp, vertical = 6.dp)
    ) {
        // Sleek Flex Window Header with Sliding Capsule Switcher
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(bottom = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp)
            ) {
                KalkMark(top = p.ink, bottom = p.accent, size = 19.dp)
                Text(
                    text = "KALK",
                    color = p.ink,
                    fontSize = 12.5.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 0.4.sp
                )
            }

            // Animated sliding pill switcher for the 3 Flex decks
            val labels = listOf(
                if (hu) "Számol" else "Calc",
                if (hu) "Szalag" else "Tape",
                if (hu) "Árfolyam" else "FX"
            )
            val tabWidth = 58.dp
            val indicatorX by animateDpAsState(
                targetValue = tabWidth * pagerState.currentPage,
                animationSpec = spring(dampingRatio = 0.76f, stiffness = 500f),
                label = "coverTabSlide"
            )

            Box(
                modifier = Modifier
                    .height(27.dp)
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.borderStrong, CircleShape)
                    .padding(2.dp)
            ) {
                Box(
                    modifier = Modifier
                        .offset(x = indicatorX)
                        .width(tabWidth)
                        .fillMaxHeight()
                        .clip(CircleShape)
                        .background(p.accent)
                )
                Row {
                    labels.forEachIndexed { idx, title ->
                        val active = pagerState.currentPage == idx
                        Box(
                            modifier = Modifier
                                .width(tabWidth)
                                .fillMaxHeight()
                                .clickable {
                                    scope.launch { pagerState.animateScrollToPage(idx) }
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = title,
                                color = if (active) p.accentInk else p.inkSecondary,
                                fontSize = 10.5.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }
            }
        }

        // Swipeable Flex Window Decks
        HorizontalPager(
            state = pagerState,
            pageSpacing = 10.dp,
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
        ) { page ->
            when (page) {
                0 -> FlexCalcDeck(vm = vm)
                1 -> FlexTapeDeck(vm = vm)
                else -> FlexFXDeck(vm = vm)
            }
        }
    }
}

@Composable
private fun FlexCalcDeck(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val scope = rememberCoroutineScope()
    val popScale = remember { Animatable(1f) }

    fun triggerPop() {
        scope.launch {
            popScale.snapTo(1f)
            popScale.animateTo(1.07f, tween(85))
            popScale.animateTo(1f, spring(dampingRatio = 0.5f, stiffness = 450f))
        }
    }

    val display = vm.simpleDisplayString
    val vatStr = Formatting.formatDecimal(vm.defaultVAT, 1, 0, vm.language)
    val addLocked = vm.simpleVATState == SimpleVATState.ADDED
    val stripLocked = vm.simpleVATState == SimpleVATState.STRIPPED

    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        // Elevated Display + Single-Apply VAT Bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(p.surface)
                .border(1.dp, p.borderStrong, RoundedCornerShape(16.dp))
                .padding(horizontal = 10.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    val addBg by animateColorAsState(if (addLocked) p.accent else p.surfaceElevated, label = "cAdd")
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(addBg)
                            .border(1.dp, if (addLocked) p.accent else p.border, CircleShape)
                            .kalkKeyClickable(0.92f) {
                                vm.simpleAddVAT()
                                triggerPop()
                            }
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = if (addLocked) "✓+$vatStr%" else "+$vatStr%",
                            color = if (addLocked) p.accentInk else p.ink,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }

                    val stripBg by animateColorAsState(if (stripLocked) p.accent else p.surfaceElevated, label = "cStrip")
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(stripBg)
                            .border(1.dp, if (stripLocked) p.accent else p.border, CircleShape)
                            .kalkKeyClickable(0.92f) {
                                vm.simpleRemoveVAT()
                                triggerPop()
                            }
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = if (stripLocked) "✓−$vatStr%" else "−$vatStr%",
                            color = if (stripLocked) p.accentInk else p.ink,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }

                    // 1-tap Send to Tape right from Cover Screen!
                    Box(
                        modifier = Modifier
                            .size(24.dp)
                            .clip(CircleShape)
                            .background(p.accentSoft)
                            .kalkKeyClickable(0.90f) { vm.sendSimpleToTape() },
                        contentAlignment = Alignment.Center
                    ) {
                        KalkVectorIcon(KalkGlyph.SEND_TAPE, p.accent, 12.dp)
                    }
                }

                val expr = vm.simpleLastExpression.ifBlank {
                    if (vm.simpleInput.drop(1).any { "+-*/%".contains(it) }) DecimalEngine.prettifyOperators(vm.simpleInput) else ""
                }
                if (expr.isNotEmpty()) {
                    Text(
                        text = expr,
                        style = tabularStyle(10.sp, FontWeight.Medium, p.inkMuted, mono = true),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }

            AnimatedContent(
                targetState = display,
                transitionSpec = { fadeIn(tween(100)) togetherWith fadeOut(tween(80)) },
                label = "coverNum"
            ) { target ->
                Text(
                    text = target,
                    style = tabularStyle(
                        fontSize = when {
                            target.length > 11 -> 20.sp
                            target.length > 8 -> 24.sp
                            else -> 30.sp
                        },
                        fontWeight = FontWeight.ExtraBold,
                        color = p.ink,
                        letterSpacing = (-0.8).sp
                    ),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier
                        .graphicsLayer {
                            scaleX = popScale.value
                            scaleY = popScale.value
                            transformOrigin = TransformOrigin(1f, 0.5f)
                        }
                        .clickable { vm.copyToClipboard(target) }
                )
            }
        }

        // Tactile 5x4 OLED Squircle Keypad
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
            verticalArrangement = Arrangement.spacedBy(4.5.dp)
        ) {
            rows.forEach { r ->
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(5.dp)
                ) {
                    r.forEach { key ->
                        val isEq = key == "="
                        val isOp = key in listOf("÷", "×", "−", "+")
                        val isFn = key in listOf("AC", "⌫", "%", "±")
                        val bg = when {
                            isEq -> p.accent
                            isOp -> p.accentSoft
                            isFn -> p.keyFn
                            else -> p.key
                        }
                        val fg = when {
                            isEq -> p.accentInk
                            isOp -> p.accent
                            key == "AC" && vm.simpleInput != "0" -> p.danger
                            isFn -> p.inkSecondary
                            else -> p.ink
                        }
                        val kShape = RoundedCornerShape(12.dp)
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxHeight()
                                .then(if (isEq) Modifier.shadow(6.dp, kShape, spotColor = p.accent) else Modifier)
                                .clip(kShape)
                                .background(bg)
                                .border(1.dp, if (isEq) p.accent else p.border, kShape)
                                .kalkKeyClickable(0.90f) {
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
                                    fontSize = if (isOp || isEq) 18.sp else 16.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = fg
                                )
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FlexTapeDeck(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val sheet = vm.activeSheet
    val evs = vm.evaluatedLines

    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        // Sheet Switcher + Hero Result Banner
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(15.dp))
                .background(p.surface)
                .border(1.dp, p.borderStrong, RoundedCornerShape(15.dp))
                .padding(horizontal = 11.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            // Tap to cycle through sheets right on Cover Screen!
            Row(
                modifier = Modifier
                    .weight(1f)
                    .clip(CircleShape)
                    .background(p.surfaceElevated)
                    .kalkKeyClickable(0.95f) {
                        if (vm.sheets.size > 1) {
                            val idx = vm.sheets.indexOfFirst { it.id == sheet.id }
                            val next = vm.sheets[(idx + 1) % vm.sheets.size]
                            vm.activeSheetId = next.id
                        }
                    }
                    .padding(horizontal = 9.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp)
            ) {
                if (sheet.isPinned) KalkVectorIcon(KalkGlyph.PIN, p.accent, 11.dp)
                Text(
                    text = sheet.title,
                    color = p.ink,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
                if (vm.sheets.size > 1) {
                    Text("↻", color = p.accent, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                }
            }

            Spacer(Modifier.width(8.dp))

            vm.heroEvaluatedLine?.let { hero ->
                Text(
                    text = Formatting.formatLineValue(hero, vm.language),
                    style = tabularStyle(16.sp, FontWeight.ExtraBold, p.accent, mono = true)
                )
            }
        }

        // Scrollable live rows
        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(4.dp)
        ) {
            items(evs, key = { it.line.id }) { ev ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(11.dp))
                        .background(if (ev.line.isHighlightedResult) p.accentSoft else p.surface)
                        .border(
                            width = 1.dp,
                            color = if (ev.line.isHighlightedResult) p.accent.copy(alpha = 0.45f) else p.border,
                            shape = RoundedCornerShape(11.dp)
                        )
                        .padding(horizontal = 10.dp, vertical = 7.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = ev.line.label.ifBlank { DecimalEngine.displayFormula(ev.line.formula, sheet.lines) },
                        color = if (ev.line.isHighlightedResult) p.accent else p.inkSecondary,
                        fontSize = 12.sp,
                        fontWeight = if (ev.line.isHighlightedResult) FontWeight.Bold else FontWeight.Medium,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = Formatting.formatLineValue(ev, vm.language),
                        style = tabularStyle(
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = if (ev.line.isHighlightedResult) p.accent else p.ink,
                            mono = true
                        )
                    )
                }
            }
        }

        // Quick Outer-Screen Actions (+ÁFA | Nettósítás | Copy)
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(30.dp)
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.border, CircleShape)
                    .kalkKeyClickable(0.94f) { vm.tapeQuickAction("addVat") },
                contentAlignment = Alignment.Center
            ) {
                Text(if (hu) "+ ÁFA sor" else "+ VAT row", color = p.ink, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            }
            Box(
                modifier = Modifier
                    .weight(1f)
                    .height(30.dp)
                    .clip(CircleShape)
                    .background(p.surface)
                    .border(1.dp, p.border, CircleShape)
                    .kalkKeyClickable(0.94f) { vm.tapeQuickAction("removeVat") },
                contentAlignment = Alignment.Center
            ) {
                Text(if (hu) "Nettósítás" else "Strip VAT", color = p.ink, fontSize = 11.sp, fontWeight = FontWeight.Bold)
            }
        }
    }
}

@Composable
private fun FlexFXDeck(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val quote = vm.currentFXQuote
    val summary = vm.fxChartSummary
    val chartColor = if (summary.isPlaceholder) p.accent else if (summary.isPositive) p.positive else p.danger
    var swapCount by remember { mutableIntStateOf(0) }
    val swapAngle by animateFloatAsState(
        targetValue = swapCount * 180f,
        animationSpec = spring(dampingRatio = 0.6f, stiffness = 420f),
        label = "coverSwap"
    )

    Column(
        modifier = Modifier.fillMaxSize(),
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        // Quick Amount Presets Bar (100 · 500 · 1 000 · 5 000)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            listOf("100", "500", "1000", "5000", "10000").forEach { preset ->
                val active = vm.fxAmountString.trim() == preset
                Box(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(if (active) p.accent else p.surface)
                        .border(1.dp, if (active) p.accent else p.border, CircleShape)
                        .kalkKeyClickable(0.94f) { vm.fxAmountString = preset }
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                ) {
                    Text(
                        text = "${preset.toBigDecimal().let { Formatting.formatDecimal(it, 0, 0, vm.language) }} ${vm.fxFrom.symbol}",
                        style = tabularStyle(
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = if (active) p.accentInk else p.inkSecondary,
                            mono = true
                        )
                    )
                }
            }
        }

        // Conversion Hero Card + Live Sparkline!
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(p.surface)
                .border(1.dp, p.borderStrong, RoundedCornerShape(18.dp))
                .padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    CurrencyMonogram(vm.fxFrom, p, size = 28.dp, highlighted = true)
                    Text(
                        text = Formatting.formatCurrency(quote.sourceAmount, vm.fxFrom, vm.language),
                        style = tabularStyle(16.sp, FontWeight.Bold, p.ink, mono = true)
                    )
                }

                Box(
                    modifier = Modifier
                        .size(30.dp)
                        .clip(CircleShape)
                        .background(p.surfaceElevated)
                        .border(1.dp, p.borderStrong, CircleShape)
                        .kalkKeyClickable(0.88f) {
                            swapCount++
                            vm.swapFXCurrencies()
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Box(modifier = Modifier.rotate(swapAngle)) {
                        KalkVectorIcon(KalkGlyph.SWAP, p.accent, 14.dp)
                    }
                }
            }

            // Live Mini Sparkline right on the Cover Screen!
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(48.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .background(p.background.copy(alpha = 0.55f))
                    .padding(horizontal = 6.dp, vertical = 6.dp)
            ) {
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val pts = summary.points
                    if (pts.size < 2) return@Canvas
                    val w = size.width
                    val h = size.height
                    val minD = summary.minRate.toDouble()
                    val maxD = summary.maxRate.toDouble()
                    val span = (maxD - minD).takeIf { it > 1e-9 } ?: 1.0
                    val path = Path()
                    val fill = Path()
                    pts.forEachIndexed { i, pt ->
                        val x = (i.toFloat() / (pts.size - 1)) * w
                        val y = h - (((pt.doubleRate - minD) / span).toFloat().coerceIn(0f, 1f) * h * 0.82f + h * 0.09f)
                        if (i == 0) {
                            path.moveTo(x, y)
                            fill.moveTo(x, h)
                            fill.lineTo(x, y)
                        } else {
                            path.lineTo(x, y)
                            fill.lineTo(x, y)
                        }
                    }
                    fill.lineTo(w, h)
                    fill.close()
                    drawPath(fill, Brush.verticalGradient(listOf(chartColor.copy(alpha = 0.25f), Color.Transparent)))
                    drawPath(path, chartColor, style = Stroke(width = 2.6f, cap = StrokeCap.Round, join = StrokeJoin.Round))
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                    CurrencyMonogram(vm.fxTo, p, size = 28.dp)
                    Text(
                        text = "1 ${vm.fxFrom.name} = ${Formatting.formatDecimal(quote.effectiveRate, 2, 2, vm.language)}",
                        style = tabularStyle(11.sp, FontWeight.Medium, p.inkMuted, mono = true)
                    )
                }

                Text(
                    text = Formatting.formatCurrency(quote.netTargetAmount, vm.fxTo, vm.language),
                    style = tabularStyle(20.sp, FontWeight.ExtraBold, p.accent, mono = true)
                )
            }
        }

        // Bottom Frozen Stamp CTA
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(34.dp)
                .clip(RoundedCornerShape(11.dp))
                .background(p.accent)
                .kalkKeyClickable(0.95f) { vm.insertFrozenFXIntoTape() },
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = if (hu) "Beszúrás a szalagra →" else "Insert into tape →",
                color = p.accentInk,
                fontSize = 12.sp,
                fontWeight = FontWeight.Bold
            )
        }
    }
}
