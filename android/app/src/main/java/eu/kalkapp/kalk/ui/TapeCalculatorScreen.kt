package eu.kalkapp.kalk.ui

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import java.math.BigDecimal

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun TapeCalculatorScreen(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val context = LocalContext.current
    val sheet = vm.activeSheet
    val evaluated = vm.evaluatedLines
    val listState = rememberLazyListState()

    var showSheetMenu by remember { mutableStateOf(false) }
    var showVATMenu by remember { mutableStateOf(false) }
    var showRenameDialog by remember { mutableStateOf(false) }
    var renameText by remember { mutableStateOf("") }
    var showCustomVATDialog by remember { mutableStateOf(false) }
    var customVATInput by remember { mutableStateOf("") }
    var quickListText by remember { mutableStateOf("") }
    var contextMenuLineId by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(evaluated.size) {
        if (evaluated.isNotEmpty()) {
            listState.animateScrollToItem(evaluated.lastIndex)
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 12.dp, vertical = 4.dp)
    ) {
        // Luxury clean header: [Sheet Name ⌄] + [ÁFA 27%]
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(bottom = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            // Sheet selector + actions menu
            Box(modifier = Modifier.weight(1f, fill = false)) {
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(p.surface)
                        .border(1.dp, p.border, CircleShape)
                        .clickable { showSheetMenu = true }
                        .padding(horizontal = 12.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    if (sheet.isPinned) {
                        KalkVectorIcon(KalkGlyph.PIN, p.accent, 13.dp)
                    }
                    Text(
                        text = sheet.title,
                        color = p.ink,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.inkMuted, 12.dp)
                }

                DropdownMenu(
                    expanded = showSheetMenu,
                    onDismissRequest = { showSheetMenu = false },
                    modifier = Modifier.background(p.surfaceElevated)
                ) {
                    vm.sheets.take(8).forEach { s ->
                        DropdownMenuItem(
                            text = {
                                Text(
                                    text = (if (s.id == sheet.id) "✓ " else "") + s.title,
                                    color = if (s.id == sheet.id) p.accent else p.ink,
                                    fontWeight = if (s.id == sheet.id) FontWeight.Bold else FontWeight.Normal
                                )
                            },
                            onClick = {
                                showSheetMenu = false
                                vm.selectSheet(s.id)
                            }
                        )
                    }
                    HorizontalDivider(color = p.border)
                    DropdownMenuItem(
                        text = { Text(if (hu) "+ Üres lap" else "+ New blank sheet", color = p.ink) },
                        onClick = {
                            showSheetMenu = false
                            vm.createNewSheet(SheetTemplate.BLANK)
                        }
                    )
                    DropdownMenuItem(
                        text = { Text(if (hu) "Átnevezés…" else "Rename…", color = p.ink) },
                        onClick = {
                            renameText = sheet.title
                            showSheetMenu = false
                            showRenameDialog = true
                        }
                    )
                    DropdownMenuItem(
                        text = {
                            Text(
                                text = if (sheet.isPinned) {
                                    if (hu) "Kitűzés levétele" else "Unpin sheet"
                                } else {
                                    if (hu) "Lap kitűzése" else "Pin sheet"
                                },
                                color = p.ink
                            )
                        },
                        onClick = {
                            showSheetMenu = false
                            vm.togglePinSheet(sheet.id)
                        }
                    )
                    DropdownMenuItem(
                        text = { Text(if (hu) "Összes lap…" else "All sheets…", color = p.ink) },
                        onClick = {
                            showSheetMenu = false
                            vm.mode = AppMode.SHEETS
                        }
                    )
                    HorizontalDivider(color = p.border)
                    if (vm.canUndo) {
                        DropdownMenuItem(
                            text = { Text(if (hu) "↶ Visszavonás" else "↶ Undo", color = p.ink) },
                            onClick = { showSheetMenu = false; vm.undo() }
                        )
                    }
                    if (vm.canRedo) {
                        DropdownMenuItem(
                            text = { Text(if (hu) "↷ Újra" else "↷ Redo", color = p.ink) },
                            onClick = { showSheetMenu = false; vm.redo() }
                        )
                    }
                    DropdownMenuItem(
                        text = { Text(if (hu) "Szöveg másolása" else "Copy summary", color = p.ink) },
                        onClick = {
                            showSheetMenu = false
                            vm.copyToClipboard(SheetExport.text(sheet, evaluated, vm.language))
                        }
                    )
                    DropdownMenuItem(
                        text = { Text(if (hu) "Megosztás szövegként…" else "Share text…", color = p.ink) },
                        onClick = {
                            showSheetMenu = false
                            vm.shareSheetText(context, sheet)
                        }
                    )
                    DropdownMenuItem(
                        text = { Text(if (hu) "CSV exportálás (Excel)…" else "Export CSV…", color = p.accent, fontWeight = FontWeight.SemiBold) },
                        onClick = {
                            showSheetMenu = false
                            vm.shareSheetCSV(context, sheet)
                        }
                    )
                }
            }

            Spacer(Modifier.width(8.dp))

            // Sheet VAT selector pill
            Box {
                val vatStr = Formatting.formatDecimal(sheet.vatRate, 1, 0, vm.language)
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(p.accentSoft)
                        .border(1.dp, p.accent.copy(alpha = 0.35f), CircleShape)
                        .clickable { showVATMenu = true }
                        .padding(horizontal = 11.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    Text(
                        text = "${if (hu) "ÁFA" else "VAT"} $vatStr%",
                        color = p.accent,
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                    KalkVectorIcon(KalkGlyph.CHEVRON_DOWN, p.accent, 11.dp)
                }

                DropdownMenu(
                    expanded = showVATMenu,
                    onDismissRequest = { showVATMenu = false },
                    modifier = Modifier
                        .heightIn(max = 360.dp)
                        .background(p.surfaceElevated)
                ) {
                    VATCountryPreset.europePresets.take(6).forEach { country ->
                        val cName = if (hu) country.countryNameHU else country.countryNameEN
                        country.rates.forEach { r ->
                            val rStr = Formatting.formatDecimal(r, 1, 0, vm.language)
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        text = "$cName · $rStr%",
                                        color = if (r.compareTo(sheet.vatRate) == 0) p.accent else p.ink,
                                        fontSize = 13.sp
                                    )
                                },
                                onClick = {
                                    showVATMenu = false
                                    vm.updateActiveSheetVAT(r)
                                }
                            )
                        }
                    }
                    DropdownMenuItem(
                        text = { Text("0% (ÁFA-mentes)", color = p.ink, fontSize = 13.sp) },
                        onClick = {
                            showVATMenu = false
                            vm.updateActiveSheetVAT(BigDecimal.ZERO)
                        }
                    )
                    DropdownMenuItem(
                        text = { Text(if (hu) "Egyedi ÁFA %…" else "Custom VAT %…", color = p.accent, fontWeight = FontWeight.Bold) },
                        onClick = {
                            customVATInput = vatStr
                            showVATMenu = false
                            showCustomVATDialog = true
                        }
                    )
                }
            }
        }

        // Scrollable Live Tape
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .clip(RoundedCornerShape(18.dp))
                .background(p.surface)
                .border(1.dp, p.border, RoundedCornerShape(18.dp))
        ) {
            if (evaluated.isEmpty()) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(24.dp),
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    KalkMark(top = p.inkMuted, bottom = p.accent, size = 44.dp, animated = true)
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = if (hu) "Üres szalag" else "Empty tape",
                        color = p.ink,
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = if (hu) "Írj be egy számot alul, vagy válts Lista módra (pl. „liszt 12x450”)." else "Type below or switch to List mode (e.g. 'flour 12x4.5').",
                        color = p.inkMuted,
                        fontSize = 12.sp,
                        textAlign = TextAlign.Center
                    )
                }
            } else {
                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(10.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                    modifier = Modifier.fillMaxSize()
                ) {
                    itemsIndexed(evaluated, key = { _, item -> item.line.id }) { index, ev ->
                        val isEditingThis = vm.editingLineId == ev.line.id
                        val anyEditing = vm.editingLineId != null
                        val dimmed = anyEditing && !isEditingThis && !ev.line.isHighlightedResult
                        val rowAlpha = if (dimmed) 0.42f else 1f
                        val rowBg by animateColorAsState(
                            targetValue = when {
                                isEditingThis -> p.accentSoft
                                ev.line.isHighlightedResult -> p.surfaceElevated
                                else -> p.background.copy(alpha = 0.45f)
                            },
                            label = "rowBg"
                        )

                        Box {
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .alpha(rowAlpha)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(rowBg)
                                    .border(
                                        width = if (isEditingThis || ev.line.isHighlightedResult) 1.dp else 0.dp,
                                        color = if (isEditingThis) p.accent else if (ev.line.isHighlightedResult) p.borderStrong else p.border,
                                        shape = RoundedCornerShape(12.dp)
                                    )
                                    .combinedClickable(
                                        onClick = {
                                            if (isEditingThis) vm.cancelEditingLine() else vm.startEditingLine(ev.line)
                                        },
                                        onLongClick = { contextMenuLineId = ev.line.id }
                                    )
                                    .padding(horizontal = 11.dp, vertical = 8.dp)
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.SpaceBetween
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        val titleText = ev.line.label.ifBlank {
                                            String.format("#%02d", index + 1)
                                        }
                                        Row(
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                                        ) {
                                            Text(
                                                text = titleText,
                                                color = if (ev.line.isHighlightedResult) p.accent else p.ink,
                                                fontSize = 13.5.sp,
                                                fontWeight = if (ev.line.isHighlightedResult) FontWeight.Bold else FontWeight.SemiBold,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                            ev.line.fxStamp?.let { stamp ->
                                                Text(
                                                    text = "${stamp.source.shortBadge} ${stamp.sourceCurrency.name}",
                                                    color = p.accent,
                                                    fontSize = 9.5.sp,
                                                    fontFamily = FontFamily.Monospace,
                                                    fontWeight = FontWeight.Bold,
                                                    modifier = Modifier
                                                        .clip(RoundedCornerShape(4.dp))
                                                        .background(p.accentSoft)
                                                        .padding(horizontal = 5.dp, vertical = 1.dp)
                                                )
                                            }
                                        }
                                        val prettyFormula = DecimalEngine.displayFormula(ev.line.formula, sheet.lines)
                                        Text(
                                            text = prettyFormula,
                                            color = p.inkMuted,
                                            fontSize = 11.sp,
                                            fontFamily = FontFamily.Monospace,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                    }

                                    Spacer(Modifier.width(8.dp))

                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Text(
                                            text = Formatting.formatLineValue(ev, vm.language),
                                            color = if (ev.line.isHighlightedResult) p.accent else p.ink,
                                            fontSize = if (ev.line.isHighlightedResult) 16.sp else 15.sp,
                                            fontFamily = FontFamily.Monospace,
                                            fontWeight = FontWeight.Bold
                                        )
                                        if (isEditingThis) {
                                            Box(
                                                modifier = Modifier
                                                    .size(26.dp)
                                                    .clip(CircleShape)
                                                    .background(p.danger.copy(alpha = 0.16f))
                                                    .clickable { vm.deleteLine(ev.line.id) },
                                                contentAlignment = Alignment.Center
                                            ) {
                                                KalkVectorIcon(KalkGlyph.TRASH, p.danger, 13.dp)
                                            }
                                        }
                                    }
                                }
                            }

                            // Long-press row context menu
                            DropdownMenu(
                                expanded = contextMenuLineId == ev.line.id,
                                onDismissRequest = { contextMenuLineId = null },
                                modifier = Modifier.background(p.surfaceElevated)
                            ) {
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            text = if (ev.line.isHighlightedResult) {
                                                if (hu) "Kiemelés levétele" else "Unmark main result"
                                            } else {
                                                if (hu) "★ Kiemelt fő eredmény" else "★ Highlight as main result"
                                            },
                                            color = p.accent,
                                            fontWeight = FontWeight.SemiBold
                                        )
                                    },
                                    onClick = {
                                        contextMenuLineId = null
                                        vm.toggleHighlightLine(ev.line.id)
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(if (hu) "Formátum: ${sheet.baseCurrency.name}" else "Format: ${sheet.baseCurrency.name}", color = p.ink) },
                                    onClick = {
                                        contextMenuLineId = null
                                        vm.changeLineFormat(ev.line.id, LineFormat.Currency(sheet.baseCurrency))
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(if (hu) "Formátum: Százalék (%)" else "Format: Percent (%)", color = p.ink) },
                                    onClick = {
                                        contextMenuLineId = null
                                        vm.changeLineFormat(ev.line.id, LineFormat.Percent)
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(if (hu) "Formátum: Darabszám" else "Format: Number", color = p.ink) },
                                    onClick = {
                                        contextMenuLineId = null
                                        vm.changeLineFormat(ev.line.id, LineFormat.Number)
                                    }
                                )
                                DropdownMenuItem(
                                    text = { Text(if (hu) "Sor törlése" else "Delete row", color = p.danger) },
                                    onClick = {
                                        contextMenuLineId = null
                                        vm.deleteLine(ev.line.id)
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(6.dp))

        // Active Stage Card (Label + Lista/Számok toggle + Hero value)
        val heroText = vm.draftPreviewFormatted
            ?: vm.heroEvaluatedLine?.let { Formatting.formatLineValue(it, vm.language) }
            ?: Formatting.formatCurrency(BigDecimal.ZERO, sheet.baseCurrency, vm.language)

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(16.dp))
                .background(p.surface)
                .border(
                    1.dp,
                    if (vm.editingLineId != null) p.accent else p.border,
                    RoundedCornerShape(16.dp)
                )
                .padding(horizontal = 12.dp, vertical = 8.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                if (vm.editingLineId != null) {
                    Text(
                        text = if (hu) "SZERK" else "EDIT",
                        color = p.accentInk,
                        fontSize = 10.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(5.dp))
                            .background(p.accent)
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    )
                }

                if (!vm.quickListMode) {
                    BasicTextField(
                        value = vm.draftLabel,
                        onValueChange = { vm.draftLabel = it },
                        singleLine = true,
                        textStyle = TextStyle(color = p.ink, fontSize = 13.sp, fontWeight = FontWeight.Medium),
                        cursorBrush = SolidColor(p.accent),
                        modifier = Modifier.weight(1f),
                        decorationBox = { inner ->
                            if (vm.draftLabel.isEmpty()) {
                                Text(
                                    text = if (hu) "Címke (pl. Bruttó ár)…" else "Row label (optional)…",
                                    color = p.inkMuted,
                                    fontSize = 13.sp
                                )
                            }
                            inner()
                        }
                    )
                } else {
                    Text(
                        text = if (hu) "Gyors szöveges lista" else "Quick text list",
                        color = p.inkSecondary,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.weight(1f)
                    )
                }

                // Lista / Számok toggle right next to input!
                Box(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(if (vm.quickListMode) p.accent else p.surfaceElevated)
                        .clickable { vm.quickListMode = !vm.quickListMode }
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                ) {
                    Text(
                        text = if (vm.quickListMode) {
                            if (hu) "123 Számok" else "123 Keypad"
                        } else {
                            if (hu) "≡ Lista" else "≡ List"
                        },
                        color = if (vm.quickListMode) p.accentInk else p.inkSecondary,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold
                    )
                }

                Box(
                    modifier = Modifier
                        .size(28.dp)
                        .clip(CircleShape)
                        .background(p.surfaceElevated)
                        .clickable { vm.copyToClipboard(heroText) },
                    contentAlignment = Alignment.Center
                ) {
                    KalkVectorIcon(KalkGlyph.COPY, p.inkSecondary, 13.dp)
                }
            }

            Spacer(Modifier.height(4.dp))

            if (vm.quickListMode) {
                // Fast text list input: "liszt 12x450"
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    BasicTextField(
                        value = quickListText,
                        onValueChange = { quickListText = it },
                        singleLine = true,
                        textStyle = TextStyle(color = p.ink, fontSize = 15.sp, fontFamily = FontFamily.Monospace),
                        cursorBrush = SolidColor(p.accent),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                        keyboardActions = KeyboardActions(onSend = {
                            if (vm.quickAddFromText(quickListText)) {
                                quickListText = ""
                            }
                        }),
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(10.dp))
                            .background(p.background)
                            .border(1.dp, p.border, RoundedCornerShape(10.dp))
                            .padding(horizontal = 10.dp, vertical = 9.dp),
                        decorationBox = { inner ->
                            if (quickListText.isEmpty()) {
                                Text(
                                    text = if (hu) "pl. liszt 12x450" else "e.g. flour 12x4.50",
                                    color = p.inkMuted,
                                    fontSize = 14.sp
                                )
                            }
                            inner()
                        }
                    )

                    // ✨ AI import trigger
                    Box(
                        modifier = Modifier
                            .height(38.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(p.accentSoft)
                            .clickable {
                                vm.aiPrefillInstruction = quickListText
                                vm.showAIImport = true
                            }
                            .padding(horizontal = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        KalkVectorIcon(KalkGlyph.SPARKLES, p.accent, 16.dp)
                    }

                    Box(
                        modifier = Modifier
                            .height(38.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(p.accent)
                            .clickable {
                                if (vm.quickAddFromText(quickListText)) {
                                    quickListText = ""
                                }
                            }
                            .padding(horizontal = 14.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text("+", color = p.accentInk, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                    }
                }
            } else {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.Bottom,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(
                        text = if (vm.draftFormula.isNotBlank()) {
                            DecimalEngine.displayFormula(vm.draftFormula, sheet.lines)
                        } else {
                            vm.heroEvaluatedLine?.line?.label?.takeIf { it.isNotBlank() }
                                ?: (if (hu) "Fő eredmény" else "Key result")
                        },
                        color = p.inkMuted,
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f)
                    )
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = heroText,
                        color = p.accent,
                        fontSize = 24.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1
                    )
                }
            }
        }

        if (!vm.quickListMode) {
            Spacer(Modifier.height(6.dp))

            // Horizontal Quick Bar (+ÁFA, Nettósítás, ÁFA összege, Összesen, ÷2, plus row reference chips!)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                val quickChips = listOf(
                    "addVat" to (if (hu) "+ÁFA" else "+VAT"),
                    "removeVat" to (if (hu) "Nettósítás" else "Strip VAT"),
                    "vatAmount" to (if (hu) "ÁFA összege" else "VAT amt"),
                    "sum" to (if (hu) "∑ Összesen" else "∑ Sum"),
                    "div2" to "÷2",
                    "div3" to "÷3",
                    "div4" to "÷4"
                )
                quickChips.forEach { (id, label) ->
                    Box(
                        modifier = Modifier
                            .height(30.dp)
                            .clip(CircleShape)
                            .background(p.surface)
                            .border(1.dp, p.border, CircleShape)
                            .kalkKeyClickable(0.95f) { vm.tapeQuickAction(id) }
                            .padding(horizontal = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(label, color = p.inkSecondary, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                    }
                }

                // Labeled row reference chips
                val editIdx = sheet.lines.indexOfFirst { it.id == vm.editingLineId }
                val refCandidates = if (editIdx >= 0) sheet.lines.subList(0, editIdx) else sheet.lines
                refCandidates.filter { it.label.isNotBlank() }.forEach { refLine ->
                    Box(
                        modifier = Modifier
                            .height(30.dp)
                            .clip(CircleShape)
                            .background(p.accentSoft)
                            .border(1.dp, p.accent.copy(alpha = 0.35f), CircleShape)
                            .kalkKeyClickable(0.95f) { vm.tapeInsertRowRef(refLine.id) }
                            .padding(horizontal = 10.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "@ ${refLine.label}",
                            color = p.accent,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1
                        )
                    }
                }
            }

            Spacer(Modifier.height(6.dp))

            // Compact 5x4 Tape Keypad
            val decSep = if (hu) "," else "."
            val rows = listOf(
                listOf("C", "⌫", "%", "÷"),
                listOf("7", "8", "9", "×"),
                listOf("4", "5", "6", "−"),
                listOf("1", "2", "3", "+"),
                listOf("( )", "0", decSep, "=")
            )

            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                rows.forEach { r ->
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        r.forEach { key ->
                            val isCommit = key == "="
                            val isOp = key in listOf("÷", "×", "−", "+")
                            val isFn = key in listOf("C", "⌫", "%", "( )")

                            val bg = when {
                                isCommit -> p.accent
                                isOp -> p.accentSoft
                                isFn -> p.keyFn
                                else -> p.key
                            }
                            val fg = when {
                                isCommit -> p.accentInk
                                isOp -> p.accent
                                key == "C" && (vm.draftFormula.isNotEmpty() || vm.editingLineId != null) -> p.danger
                                isFn -> p.inkSecondary
                                else -> p.ink
                            }

                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .height(48.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(bg)
                                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                                    .kalkKeyClickable {
                                        when (key) {
                                            "C" -> vm.tapeClear()
                                            "⌫" -> vm.tapeBackspace()
                                            "%" -> vm.tapeTapToken("%")
                                            "÷" -> vm.tapeTapToken("/")
                                            "×" -> vm.tapeTapToken("*")
                                            "−" -> vm.tapeTapToken("-")
                                            "+" -> vm.tapeTapToken("+")
                                            "( )" -> vm.tapeTapParenthesis()
                                            ",", "." -> vm.tapeTapToken(".")
                                            "=" -> vm.commitCurrentLine()
                                            else -> vm.tapeTapToken(key)
                                        }
                                    },
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    text = if (isCommit && vm.editingLineId != null) "✓" else key,
                                    color = fg,
                                    fontSize = if (isOp || isCommit) 21.sp else 19.sp,
                                    fontWeight = if (isOp || isCommit) FontWeight.Bold else FontWeight.SemiBold
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    // Rename Sheet Dialog
    if (showRenameDialog) {
        AlertDialog(
            onDismissRequest = { showRenameDialog = false },
            containerColor = p.surfaceElevated,
            title = { Text(if (hu) "Lap átnevezése" else "Rename sheet", color = p.ink, fontWeight = FontWeight.Bold) },
            text = {
                OutlinedTextField(
                    value = renameText,
                    onValueChange = { renameText = it },
                    singleLine = true,
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    )
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    vm.renameSheet(sheet.id, renameText)
                    showRenameDialog = false
                }) {
                    Text(if (hu) "Mentés" else "Save", color = p.accent, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showRenameDialog = false }) {
                    Text(if (hu) "Mégse" else "Cancel", color = p.inkSecondary)
                }
            }
        )
    }

    // Custom VAT Dialog
    if (showCustomVATDialog) {
        AlertDialog(
            onDismissRequest = { showCustomVATDialog = false },
            containerColor = p.surfaceElevated,
            title = { Text(if (hu) "Egyedi ÁFA-kulcs (%)" else "Custom VAT rate (%)", color = p.ink, fontWeight = FontWeight.Bold) },
            text = {
                OutlinedTextField(
                    value = customVATInput,
                    onValueChange = { customVATInput = it },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    )
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    Formatting.parseUserDecimal(customVATInput)?.let { vm.updateActiveSheetVAT(it) }
                    showCustomVATDialog = false
                }) {
                    Text("OK", color = p.accent, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showCustomVATDialog = false }) {
                    Text(if (hu) "Mégse" else "Cancel", color = p.inkSecondary)
                }
            }
        )
    }
}
