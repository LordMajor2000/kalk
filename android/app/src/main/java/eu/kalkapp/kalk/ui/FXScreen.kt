package eu.kalkapp.kalk.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import kotlinx.coroutines.delay
import java.math.BigDecimal
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FXScreen(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val quote = vm.currentFXQuote
    var showChart by remember { mutableStateOf(true) }
    var pickingForSource by remember { mutableStateOf<Boolean?>(null) }
    var swapCount by remember { mutableIntStateOf(0) }
    val swapAngle by animateFloatAsState(
        targetValue = swapCount * 180f,
        animationSpec = spring(dampingRatio = 0.65f, stiffness = 400f),
        label = "swapRot"
    )

    // Live Revolut refresh while on FX screen
    LaunchedEffect(vm.fxFrom, vm.fxTo, vm.fxAmountString, vm.fxProvider) {
        if (vm.fxProvider == FXProvider.REVOLUT) {
            delay(350)
            vm.refreshRevolutLive()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 14.dp, vertical = 6.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Stacked Küldesz -> Kapsz cards with floating Swap button
        Box(modifier = Modifier.fillMaxWidth()) {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                // Source card ("Küldesz")
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(p.surface)
                        .border(1.dp, p.border, RoundedCornerShape(18.dp))
                        .padding(14.dp)
                ) {
                    Text(
                        text = if (hu) "KÜLDESZ" else "YOU SEND",
                        color = p.inkMuted,
                        fontSize = 10.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                    Spacer(Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(p.surfaceElevated)
                                .clickable { pickingForSource = true }
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            CurrencyMonogram(vm.fxFrom, p, size = 30.dp, highlighted = true)
                            Text(
                                text = vm.fxFrom.name,
                                color = p.ink,
                                fontSize = 15.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                            KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.inkMuted, 12.dp)
                        }

                        BasicTextField(
                            value = vm.fxAmountString,
                            onValueChange = { vm.fxAmountString = it },
                            singleLine = true,
                            textStyle = TextStyle(
                                color = p.ink,
                                fontSize = 26.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold,
                                textAlign = TextAlign.End
                            ),
                            cursorBrush = SolidColor(p.accent),
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                            modifier = Modifier.weight(1f)
                        )
                    }
                }

                // Target card ("Kapsz")
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(p.surface)
                        .border(1.dp, p.borderStrong, RoundedCornerShape(18.dp))
                        .padding(14.dp)
                ) {
                    Text(
                        text = if (hu) "KAPSZ (NETTÓ)" else "YOU GET (NET)",
                        color = p.inkMuted,
                        fontSize = 10.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                    Spacer(Modifier.height(6.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(p.surfaceElevated)
                                .clickable { pickingForSource = false }
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            CurrencyMonogram(vm.fxTo, p, size = 30.dp)
                            Text(
                                text = vm.fxTo.name,
                                color = p.ink,
                                fontSize = 15.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                            KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.inkMuted, 12.dp)
                        }

                        val formattedNet = Formatting.formatCurrency(quote.netTargetAmount, vm.fxTo, vm.language)
                        Text(
                            text = formattedNet,
                            color = p.accent,
                            fontSize = 26.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            modifier = Modifier.clickable { vm.copyToClipboard(formattedNet) }
                        )
                    }

                    Spacer(Modifier.height(10.dp))
                    HorizontalDivider(color = p.border)
                    Spacer(Modifier.height(8.dp))

                    // Effective rate + fee breakdown row
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Column {
                            Text(
                                text = if (hu) "TÉNYLEGES ÁRFOLYAM" else "EFFECTIVE RATE",
                                color = p.inkMuted,
                                fontSize = 9.5.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                            Text(
                                text = "1 ${vm.fxFrom.name} = ${Formatting.formatDecimal(quote.effectiveRate, 4, 2, vm.language)} ${vm.fxTo.name}",
                                color = p.ink,
                                fontSize = 12.5.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text(
                                text = if (hu) "DÍJ" else "FEE",
                                color = p.inkMuted,
                                fontSize = 9.5.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                            val feeCol = if (quote.feeInSource > BigDecimal.ZERO) p.warning else p.positive
                            Text(
                                text = if (quote.feeInSource > BigDecimal.ZERO) {
                                    "−${Formatting.formatCurrency(quote.feeInSource, vm.fxFrom, vm.language)}"
                                } else {
                                    if (hu) "0 (díjmentes)" else "0 (no fee)"
                                },
                                color = feeCol,
                                fontSize = 12.5.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }
            }

            // Floating rotating Swap button
            Box(
                modifier = Modifier
                    .align(Alignment.Center)
                    .offset(y = (-14).dp)
                    .size(40.dp)
                    .clip(CircleShape)
                    .background(p.surfaceElevated)
                    .border(1.5.dp, p.borderStrong, CircleShape)
                    .kalkKeyClickable(0.9f) {
                        swapCount++
                        vm.swapFXCurrencies()
                    },
                contentAlignment = Alignment.Center
            ) {
                Box(modifier = Modifier.rotate(swapAngle)) {
                    KalkVectorIcon(KalkGlyph.SWAP, p.accent, 18.dp)
                }
            }
        }

        // Provider Panel: Revolut | EKB | Bank | Saját
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(p.surface)
                .border(1.dp, p.border, RoundedCornerShape(18.dp))
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            SlidingSegment(
                items = listOf(
                    FXProvider.REVOLUT to "Revolut",
                    FXProvider.ECB to (if (hu) "EKB" else "ECB"),
                    FXProvider.BANK to "Bank",
                    FXProvider.MANUAL to (if (hu) "Saját" else "Custom")
                ),
                selected = vm.fxProvider,
                onSelect = { vm.setFXProviderChoice(it) },
                palette = p
            )

            when (vm.fxProvider) {
                FXProvider.REVOLUT -> {
                    val fees = vm.revolutFees
                    SlidingSegment(
                        items = RevolutPlan.entries.map { it to it.displayName },
                        selected = vm.revolutPlan,
                        onSelect = { vm.setRevolutPlanChoice(it) },
                        palette = p
                    )

                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(7.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .size(8.dp)
                                .clip(CircleShape)
                                .background(if (fees.isWeekend) p.warning else p.positive)
                        )
                        Text(
                            text = if (fees.isWeekend) {
                                if (hu) "Hétvégi sáv (NY P 17:00 – V 18:00): +${Formatting.formatDecimal(vm.revolutPlan.weekendPercent, 1, 0, vm.language)}%"
                                else "Weekend window: +${Formatting.formatDecimal(vm.revolutPlan.weekendPercent, 1, 0, vm.language)}%"
                            } else {
                                if (hu) "Hétköznapi sáv – nincs hétvégi felár" else "Weekday window – no weekend markup"
                            },
                            color = p.ink,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }

                    val limit = vm.revolutPlan.monthlyLimitHUF
                    if (limit != null) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(
                                text = if (hu) "Ebben a hónapban már váltott:" else "Exchanged this month:",
                                color = p.inkSecondary,
                                fontSize = 12.sp
                            )
                            FXFieldBox(
                                value = vm.revolutUsedString,
                                onValueChange = { vm.updateRevolutUsed(it) },
                                unit = "Ft",
                                palette = p
                            )
                        }
                        Text(
                            text = "Limit: ${Formatting.formatCurrency(limit, CurrencyCode.HUF, vm.language)}/hó · Felette: +${Formatting.formatDecimal(vm.revolutPlan.overLimitPercent, 1, 0, vm.language)}%",
                            color = if (fees.excessHUF > BigDecimal.ZERO) p.warning else p.inkMuted,
                            fontSize = 11.sp,
                            fontFamily = FontFamily.Monospace
                        )
                    }

                    // Live Revolut status
                    val live = vm.revolutLiveForPair
                    val statusText = when {
                        live != null -> {
                            val t = SimpleDateFormat("HH:mm", Locale.US).format(Date(live.fetchedAtMillis))
                            if (hu) "Revolut élő árfolyam · $t" else "Revolut live rate · $t"
                        }
                        vm.revolutLiveFailed -> if (hu) "Revolut nem elérhető – EKB-becslés" else "Revolut unavailable – ECB estimate"
                        else -> if (hu) "Revolut árfolyam lekérése…" else "Fetching Revolut rate…"
                    }
                    val statusCol = when {
                        live != null -> p.positive
                        vm.revolutLiveFailed -> p.warning
                        else -> p.inkMuted
                    }
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        Box(modifier = Modifier.size(7.dp).clip(CircleShape).background(statusCol))
                        Text(statusText, color = statusCol, fontSize = 11.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold)
                    }
                }

                FXProvider.ECB -> {
                    Text(
                        text = if (hu) "Hivatalos EKB-referencia középárfolyam (${vm.rateTable.publicationDate}), banki felár nélkül."
                        else "Official ECB reference mid-market rate (${vm.rateTable.publicationDate}), zero fee.",
                        color = p.inkMuted,
                        fontSize = 11.5.sp
                    )
                }

                FXProvider.BANK -> {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(
                            text = if (hu) "Banki konverziós felár (%):" else "Bank conversion spread (%):",
                            color = p.inkSecondary,
                            fontSize = 12.sp
                        )
                        FXFieldBox(
                            value = vm.bankFeeString,
                            onValueChange = { vm.updateBankFee(it) },
                            unit = "%",
                            palette = p
                        )
                    }
                }

                FXProvider.MANUAL -> {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(
                            text = "1 ${vm.fxFrom.name} =",
                            color = p.inkSecondary,
                            fontSize = 13.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.SemiBold
                        )
                        FXFieldBox(
                            value = vm.fxManualRateString,
                            onValueChange = { vm.fxManualRateString = it },
                            unit = vm.fxTo.name,
                            placeholder = Formatting.formatDecimal(vm.rateTable.rate(vm.fxFrom, vm.fxTo), 4, 2, vm.language),
                            palette = p
                        )
                    }
                }
            }
        }

        // Interactive Trading Chart (Collapsible)
        val summary = vm.fxChartSummary
        val chartColor = if (summary.isPlaceholder) p.inkMuted else if (summary.isPositive) p.positive else p.danger

        if (!showChart) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                    .clickable { showChart = true }
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                KalkVectorIcon(KalkGlyph.CHART, chartColor, 16.dp)
                Text("${vm.fxFrom.name}/${vm.fxTo.name}", color = p.ink, fontSize = 13.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                if (!summary.isPlaceholder) {
                    Text(
                        text = "${if (summary.isPositive) "+" else ""}${Formatting.formatDecimal(summary.changePercent, 2, 2, vm.language)}% · ${vm.fxTimeframe.label(vm.language)}",
                        color = chartColor,
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.SemiBold
                    )
                }
                Spacer(Modifier.weight(1f))
                KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.inkMuted, 13.dp)
            }
        } else {
            FXTradingChartCard(
                vm = vm,
                summary = summary,
                chartColor = chartColor,
                onCollapse = { showChart = false }
            )
        }

        // Insert Frozen FX into Tape CTA
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(50.dp)
                .clip(RoundedCornerShape(15.dp))
                .background(p.accent)
                .kalkKeyClickable(0.97f) { vm.insertFrozenFXIntoTape() },
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = if (hu) "Beszúrás a szalagra (rögzítve) →" else "Insert into tape (frozen rate) →",
                color = p.accentInk,
                fontSize = 14.5.sp,
                fontWeight = FontWeight.Bold
            )
        }

        Spacer(Modifier.height(12.dp))
    }

    // Currency Picker Bottom Sheet (Typographic Monograms — NO emoji flags!)
    if (pickingForSource != null) {
        val isSource = pickingForSource == true
        ModalBottomSheet(
            onDismissRequest = { pickingForSource = null },
            containerColor = p.surfaceElevated
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .padding(bottom = 28.dp)
            ) {
                Text(
                    text = if (isSource) {
                        if (hu) "Forrásdeviza választása" else "Select source currency"
                    } else {
                        if (hu) "Céldeviza választása" else "Select target currency"
                    },
                    color = p.ink,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(bottom = 12.dp)
                )
                LazyColumn(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(CurrencyCode.entries) { code ->
                        val selected = if (isSource) code == vm.fxFrom else code == vm.fxTo
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (selected) p.accentSoft else p.surface)
                                .border(1.dp, if (selected) p.accent else p.border, RoundedCornerShape(14.dp))
                                .clickable {
                                    if (isSource) vm.setFXPair(code, vm.fxTo) else vm.setFXPair(vm.fxFrom, code)
                                    pickingForSource = null
                                }
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            CurrencyMonogram(code, p, size = 36.dp, highlighted = selected)
                            Column(modifier = Modifier.weight(1f)) {
                                Text(code.name, color = p.ink, fontSize = 15.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                                Text(code.displayName(vm.language), color = p.inkSecondary, fontSize = 12.sp)
                            }
                            if (selected) {
                                KalkVectorIcon(KalkGlyph.CHECK, p.accent, 18.dp)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FXFieldBox(
    value: String,
    onValueChange: (String) -> Unit,
    unit: String,
    placeholder: String = "0",
    palette: ThemePalette
) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(10.dp))
            .background(palette.background)
            .border(1.dp, palette.border, RoundedCornerShape(10.dp))
            .padding(horizontal = 10.dp, vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        BasicTextField(
            value = value,
            onValueChange = onValueChange,
            singleLine = true,
            textStyle = TextStyle(
                color = palette.ink,
                fontSize = 14.sp,
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.End
            ),
            cursorBrush = SolidColor(palette.accent),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
            modifier = Modifier.width(86.dp),
            decorationBox = { inner ->
                if (value.isEmpty()) {
                    Text(placeholder, color = palette.inkMuted, fontSize = 14.sp, fontFamily = FontFamily.Monospace, textAlign = TextAlign.End, modifier = Modifier.fillMaxWidth())
                }
                inner()
            }
        )
        Text(unit, color = palette.inkMuted, fontSize = 12.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun FXTradingChartCard(
    vm: KalkViewModel,
    summary: FXChartSummary,
    chartColor: Color,
    onCollapse: () -> Unit
) {
    val p = vm.theme.palette
    val hu = vm.hu
    var scrubFraction by remember { mutableStateOf<Float?>(null) }

    val pts = summary.points
    val activeIdx = scrubFraction?.let { f ->
        ((pts.size - 1) * f).toInt().coerceIn(0, (pts.size - 1).coerceAtLeast(0))
    }
    val activePoint = activeIdx?.let { pts.getOrNull(it) }
    val headlineRate = activePoint?.rate ?: summary.latestRate
    val headlineDate = activePoint?.dateString ?: summary.points.lastOrNull()?.dateString.orEmpty()

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(p.surface)
            .border(1.dp, p.border, RoundedCornerShape(18.dp))
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Column {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = "${vm.fxFrom.name} / ${vm.fxTo.name}",
                        color = p.ink,
                        fontSize = 14.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                    if (!summary.isPlaceholder) {
                        Text(
                            text = "${if (summary.isPositive) "+" else ""}${Formatting.formatDecimal(summary.changePercent, 2, 2, vm.language)}%",
                            color = chartColor,
                            fontSize = 11.5.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .background(chartColor.copy(alpha = 0.14f))
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        )
                    }
                }
                Text(
                    text = "${Formatting.formatDecimal(headlineRate, 4, 2, vm.language)} ${vm.fxTo.name} · $headlineDate",
                    color = p.inkSecondary,
                    fontSize = 12.sp,
                    fontFamily = FontFamily.Monospace
                )
            }

            Box(
                modifier = Modifier
                    .size(28.dp)
                    .clip(CircleShape)
                    .background(p.surfaceElevated)
                    .clickable { onCollapse() },
                contentAlignment = Alignment.Center
            ) {
                KalkVectorIcon(KalkGlyph.CLOSE, p.inkMuted, 13.dp)
            }
        }

        // Timeframe selector: 1H · 1HÓ · 3HÓ · 1ÉV
        SlidingSegment(
            items = FXTimeframe.entries.map { it to it.label(vm.language) },
            selected = vm.fxTimeframe,
            onSelect = {
                scrubFraction = null
                vm.setChartTimeframe(it)
            },
            palette = p
        )

        // Interactive Canvas Line + Area + Touch Scrubbing Crosshair
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(145.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(p.background.copy(alpha = 0.55f))
                .pointerInput(pts) {
                    detectDragGestures(
                        onDragStart = { offset ->
                            scrubFraction = (offset.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                        },
                        onDrag = { change, _ ->
                            scrubFraction = (change.position.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                        },
                        onDragEnd = { scrubFraction = null },
                        onDragCancel = { scrubFraction = null }
                    )
                }
                .pointerInput(pts) {
                    detectTapGestures(
                        onPress = { offset ->
                            scrubFraction = (offset.x / size.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                            tryAwaitRelease()
                            scrubFraction = null
                        }
                    )
                }
                .padding(vertical = 10.dp, horizontal = 6.dp)
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                if (pts.size < 2) return@Canvas
                val w = size.width
                val h = size.height
                val minD = summary.minRate.toDouble()
                val maxD = summary.maxRate.toDouble()
                val span = (maxD - minD).takeIf { it > 1e-9 } ?: 1.0

                fun xAt(i: Int): Float = (i.toFloat() / (pts.size - 1).toFloat()) * w
                fun yAt(rate: Double): Float {
                    val norm = ((rate - minD) / span).toFloat().coerceIn(0f, 1f)
                    return h - (norm * (h * 0.84f) + h * 0.08f)
                }

                // Avg dashed line
                val avgY = yAt(summary.avgRate.toDouble())
                drawLine(
                    color = p.inkMuted.copy(alpha = 0.35f),
                    start = Offset(0f, avgY),
                    end = Offset(w, avgY),
                    strokeWidth = 1.5f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 6f))
                )

                val linePath = Path()
                val fillPath = Path()
                pts.forEachIndexed { idx, pt ->
                    val px = xAt(idx)
                    val py = yAt(pt.doubleRate)
                    if (idx == 0) {
                        linePath.moveTo(px, py)
                        fillPath.moveTo(px, h)
                        fillPath.lineTo(px, py)
                    } else {
                        linePath.lineTo(px, py)
                        fillPath.lineTo(px, py)
                    }
                }
                fillPath.lineTo(w, h)
                fillPath.close()

                drawPath(
                    path = fillPath,
                    brush = Brush.verticalGradient(
                        listOf(chartColor.copy(alpha = 0.26f), Color.Transparent)
                    )
                )
                drawPath(
                    path = linePath,
                    color = chartColor,
                    style = Stroke(width = 3.2f, cap = StrokeCap.Round, join = StrokeJoin.Round)
                )

                // Scrubbing crosshair or end dot
                val sel = activeIdx ?: (pts.size - 1)
                val sx = xAt(sel)
                val sy = yAt(pts[sel].doubleRate)
                if (activeIdx != null) {
                    drawLine(
                        color = p.inkSecondary.copy(alpha = 0.6f),
                        start = Offset(sx, 0f),
                        end = Offset(sx, h),
                        strokeWidth = 1.5f
                    )
                }
                drawCircle(color = p.surface, radius = 6.5f, center = Offset(sx, sy))
                drawCircle(color = chartColor, radius = 4.5f, center = Offset(sx, sy))
            }
        }

        // MIN · ÁTLAG · MAX range bar
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(
                    text = "MIN ${Formatting.formatDecimal(summary.minRate, 2, 2, vm.language)}",
                    color = p.inkMuted,
                    fontSize = 10.5.sp,
                    fontFamily = FontFamily.Monospace
                )
                Text(
                    text = "${if (hu) "ÁTL" else "AVG"} ${Formatting.formatDecimal(summary.avgRate, 2, 2, vm.language)}",
                    color = p.inkSecondary,
                    fontSize = 10.5.sp,
                    fontFamily = FontFamily.Monospace
                )
                Text(
                    text = "MAX ${Formatting.formatDecimal(summary.maxRate, 2, 2, vm.language)}",
                    color = p.inkMuted,
                    fontSize = 10.5.sp,
                    fontFamily = FontFamily.Monospace
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(5.dp)
                    .clip(CircleShape)
                    .background(p.surfaceElevated)
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth(summary.rangePosition.coerceIn(0.05f, 1f))
                        .fillMaxHeight()
                        .clip(CircleShape)
                        .background(chartColor)
                )
            }
        }
    }
}
