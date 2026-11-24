package eu.kalkapp.kalk.ui

import android.text.format.DateUtils
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.viewmodel.KalkViewModel

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun SheetsScreen(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    val context = LocalContext.current

    var showTemplateGallery by remember { mutableStateOf(false) }
    var duplicateTarget by remember { mutableStateOf<CalcSheet?>(null) }
    var duplicateTitle by remember { mutableStateOf("") }
    var deleteTarget by remember { mutableStateOf<CalcSheet?>(null) }

    val query = vm.sheetSearchQuery.trim().lowercase()
    val filteredSheets = remember(vm.sheets, query) {
        if (query.isEmpty()) vm.sheets
        else vm.sheets.filter { s ->
            s.title.lowercase().contains(query) ||
                s.lines.any { it.label.lowercase().contains(query) || it.formula.lowercase().contains(query) }
        }
    }

    val now = System.currentTimeMillis()
    val dayMs = 24L * 3600L * 1000L
    val pinned = filteredSheets.filter { it.isPinned }.sortedByDescending { it.updatedAt }
    val unpinned = filteredSheets.filterNot { it.isPinned }.sortedByDescending { it.updatedAt }
    val today = unpinned.filter { now - it.updatedAt < dayMs }
    val thisWeek = unpinned.filter { (now - it.updatedAt) in dayMs..(7 * dayMs) }
    val earlier = unpinned.filter { now - it.updatedAt > 7 * dayMs }

    val groups = buildList {
        if (pinned.isNotEmpty()) add((if (hu) "KITŰZVE" else "PINNED") to pinned)
        if (today.isNotEmpty()) add((if (hu) "MA" else "TODAY") to today)
        if (thisWeek.isNotEmpty()) add((if (hu) "EZEN A HÉTEN" else "THIS WEEK") to thisWeek)
        if (earlier.isNotEmpty()) add((if (hu) "KORÁBBAN" else "EARLIER") to earlier)
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 14.dp),
        contentPadding = PaddingValues(vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                    .padding(horizontal = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                KalkVectorIcon(KalkGlyph.SEARCH, p.inkMuted, 15.dp)
                BasicTextField(
                    value = vm.sheetSearchQuery,
                    onValueChange = { vm.sheetSearchQuery = it },
                    singleLine = true,
                    textStyle = TextStyle(color = p.ink, fontSize = 14.sp),
                    cursorBrush = SolidColor(p.accent),
                    modifier = Modifier.weight(1f),
                    decorationBox = { inner ->
                        if (vm.sheetSearchQuery.isEmpty()) {
                            Text(if (hu) "Keresés lapok és sorok között…" else "Search sheets and rows…", color = p.inkMuted, fontSize = 14.sp)
                        }
                        inner()
                    }
                )
                if (vm.sheetSearchQuery.isNotEmpty()) {
                    Box(
                        modifier = Modifier
                            .size(22.dp)
                            .clip(CircleShape)
                            .background(p.surfaceElevated)
                            .clickable { vm.sheetSearchQuery = "" },
                        contentAlignment = Alignment.Center
                    ) {
                        KalkVectorIcon(KalkGlyph.CLOSE, p.inkSecondary, 11.dp)
                    }
                }
            }
        }

        item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = if (hu) "ÚJ LAP INDÍTÁSA" else "START NEW SHEET",
                        color = p.inkMuted,
                        fontSize = 10.5.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = if (hu) "Összes sablon (13) →" else "All templates (13) →",
                        color = p.accent,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.clickable { showTemplateGallery = true }
                    )
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    StarterTile(
                        badge = "+",
                        title = if (hu) "Üres lap" else "Blank sheet",
                        subtitle = if (hu) "Tiszta szalag" else "Clean tape",
                        accented = true,
                        palette = p,
                        onClick = { vm.createNewSheet(SheetTemplate.BLANK) }
                    )
                    StarterTile(
                        badge = "AI",
                        title = if (hu) "Fotóból / AI" else "Photo / AI",
                        subtitle = if (hu) "Blokk, kézírás" else "Receipt, list",
                        accented = false,
                        palette = p,
                        onClick = { vm.showAIImport = true }
                    )
                    listOf(
                        SheetTemplate.MENU_PRICING,
                        SheetTemplate.DAILY_CLOSE,
                        SheetTemplate.INVENTORY,
                        SheetTemplate.INVOICE
                    ).forEach { tpl ->
                        StarterTile(
                            badge = tpl.badgeGlyph,
                            title = tpl.title(vm.language),
                            subtitle = tpl.subtitle(vm.language),
                            accented = false,
                            palette = p,
                            onClick = { vm.createNewSheet(tpl) }
                        )
                    }
                }
            }
        }

        groups.forEach { (groupName, groupSheets) ->
            item(key = "hdr_$groupName") {
                Text(
                    text = groupName,
                    color = p.inkMuted,
                    fontSize = 10.5.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(top = 4.dp)
                )
            }
            items(groupSheets, key = { it.id }) { sheet ->
                val isActive = sheet.id == vm.activeSheet.id
                val evs = remember(sheet, vm.rateTable) { DecimalEngine.evaluate(sheet, vm.rateTable) }
                val keyEv = evs.lastOrNull { it.line.isHighlightedResult && it.roundedValue != null }
                    ?: evs.lastOrNull { it.roundedValue != null }
                val keyValStr = keyEv?.let { Formatting.formatLineValue(it, vm.language) } ?: "—"
                val relTime = DateUtils.getRelativeTimeSpanString(
                    sheet.updatedAt,
                    System.currentTimeMillis(),
                    DateUtils.MINUTE_IN_MILLIS,
                    DateUtils.FORMAT_ABBREV_RELATIVE
                ).toString()

                var menuOpen by remember { mutableStateOf(false) }

                Row(
                    modifier = Modifier
                        .animateItem(
                            fadeInSpec = tween(220),
                            fadeOutSpec = tween(180),
                            placementSpec = spring(dampingRatio = 0.78f, stiffness = 460f)
                        )
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (isActive) p.surfaceElevated else p.surface)
                        .border(
                            1.dp,
                            if (isActive) p.accent.copy(alpha = 0.65f) else p.border,
                            RoundedCornerShape(18.dp)
                        )
                        .kalkKeyClickable(0.97f) { vm.selectSheet(sheet.id) }
                        .padding(13.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .size(42.dp)
                            .clip(RoundedCornerShape(13.dp))
                            .background(if (isActive) p.accentSoft else p.background)
                            .border(1.dp, p.border, RoundedCornerShape(13.dp)),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = sheet.title.trim().take(2).uppercase(),
                            color = if (isActive) p.accent else p.inkSecondary,
                            fontSize = 13.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                    }

                    Column(modifier = Modifier.weight(1f)) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            if (sheet.isPinned) {
                                KalkVectorIcon(KalkGlyph.PIN, p.accent, 12.dp)
                            }
                            Text(
                                text = sheet.title,
                                color = p.ink,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }
                        Text(
                            text = "${sheet.lines.size} ${if (hu) "sor" else "rows"} · ÁFA ${Formatting.formatDecimal(sheet.vatRate, 1, 0, vm.language)}% · $relTime",
                            color = p.inkMuted,
                            fontSize = 11.sp,
                            fontFamily = FontFamily.Monospace,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }

                    Column(horizontalAlignment = Alignment.End) {
                        Text(
                            text = keyValStr,
                            style = tabularStyle(15.sp, FontWeight.Bold, p.accent, mono = true)
                        )
                        keyEv?.line?.label?.takeIf { it.isNotBlank() }?.let { lbl ->
                            Text(
                                text = lbl,
                                color = p.inkMuted,
                                fontSize = 10.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.widthIn(max = 96.dp)
                            )
                        }
                    }

                    Box {
                        Box(
                            modifier = Modifier
                                .size(30.dp)
                                .clip(CircleShape)
                                .background(p.background.copy(alpha = 0.55f))
                                .clickable { menuOpen = true },
                            contentAlignment = Alignment.Center
                        ) {
                            Text("⋯", color = p.inkSecondary, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        }

                        DropdownMenu(
                            expanded = menuOpen,
                            onDismissRequest = { menuOpen = false },
                            modifier = Modifier.background(p.surfaceElevated)
                        ) {
                            DropdownMenuItem(
                                text = { Text(if (hu) "Megnyitás" else "Open", color = p.ink) },
                                onClick = { menuOpen = false; vm.selectSheet(sheet.id) }
                            )
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        text = if (sheet.isPinned) {
                                            if (hu) "Kitűzés levétele" else "Unpin"
                                        } else {
                                            if (hu) "Kitűzés felülre" else "Pin to top"
                                        },
                                        color = p.ink
                                    )
                                },
                                onClick = { menuOpen = false; vm.togglePinSheet(sheet.id) }
                            )
                            DropdownMenuItem(
                                text = { Text(if (hu) "Duplikálás (pl. Akciós ár)…" else "Duplicate…", color = p.ink) },
                                onClick = {
                                    menuOpen = false
                                    duplicateTitle = if (hu) "${sheet.title} – Akciós ár" else "${sheet.title} – Promo"
                                    duplicateTarget = sheet
                                }
                            )
                            DropdownMenuItem(
                                text = { Text(if (hu) "Megosztás szövegként" else "Share text", color = p.ink) },
                                onClick = { menuOpen = false; vm.shareSheetText(context, sheet) }
                            )
                            DropdownMenuItem(
                                text = { Text(if (hu) "CSV exportálás" else "Export CSV", color = p.accent) },
                                onClick = { menuOpen = false; vm.shareSheetCSV(context, sheet) }
                            )
                            DropdownMenuItem(
                                text = { Text(if (hu) "Törlés…" else "Delete…", color = p.danger) },
                                onClick = { menuOpen = false; deleteTarget = sheet }
                            )
                        }
                    }
                }
            }
        }
    }

    if (showTemplateGallery) {
        ModalBottomSheet(
            onDismissRequest = { showTemplateGallery = false },
            containerColor = p.background
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .fillMaxHeight(0.86f)
                    .padding(horizontal = 16.dp)
            ) {
                Text(
                    text = if (hu) "Sablontár (13 munkalap)" else "Template Gallery (13 sheets)",
                    color = p.ink,
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(bottom = 12.dp)
                )
                LazyColumn(
                    contentPadding = PaddingValues(bottom = 32.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    TemplateCategory.entries.forEach { cat ->
                        item {
                            Text(
                                text = cat.title(vm.language).uppercase(),
                                color = p.inkMuted,
                                fontSize = 11.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(top = 6.dp)
                            )
                        }
                        items(SheetTemplate.templatesIn(cat)) { tpl ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(15.dp))
                                    .background(p.surface)
                                    .border(1.dp, p.border, RoundedCornerShape(15.dp))
                                    .kalkKeyClickable(0.97f) {
                                        showTemplateGallery = false
                                        vm.createNewSheet(tpl)
                                    }
                                    .padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(38.dp)
                                        .clip(RoundedCornerShape(11.dp))
                                        .background(p.accentSoft),
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(tpl.badgeGlyph, color = p.accent, fontSize = 13.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                                }
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(tpl.title(vm.language), color = p.ink, fontSize = 14.5.sp, fontWeight = FontWeight.Bold)
                                    Text(tpl.subtitle(vm.language), color = p.inkSecondary, fontSize = 12.sp)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    duplicateTarget?.let { target ->
        AlertDialog(
            onDismissRequest = { duplicateTarget = null },
            containerColor = p.surfaceElevated,
            title = { Text(if (hu) "Lap duplikálása" else "Duplicate sheet", color = p.ink, fontWeight = FontWeight.Bold) },
            text = {
                OutlinedTextField(
                    value = duplicateTitle,
                    onValueChange = { duplicateTitle = it },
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
                TextButton(onClick = { vm.duplicateSheet(target.id, duplicateTitle); duplicateTarget = null }) {
                    Text(if (hu) "Létrehozás" else "Create", color = p.accent, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { duplicateTarget = null }) {
                    Text(if (hu) "Mégse" else "Cancel", color = p.inkSecondary)
                }
            }
        )
    }

    deleteTarget?.let { target ->
        AlertDialog(
            onDismissRequest = { deleteTarget = null },
            containerColor = p.surfaceElevated,
            title = { Text(if (hu) "Lap törlése" else "Delete sheet", color = p.ink, fontWeight = FontWeight.Bold) },
            text = { Text(if (hu) "Biztosan törlöd a(z) „${target.title}” lapot?" else "Delete '${target.title}'?", color = p.inkSecondary) },
            confirmButton = {
                TextButton(onClick = { vm.deleteSheet(target.id); deleteTarget = null }) {
                    Text(if (hu) "Törlés" else "Delete", color = p.danger, fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { deleteTarget = null }) {
                    Text(if (hu) "Mégse" else "Cancel", color = p.inkSecondary)
                }
            }
        )
    }
}

@Composable
private fun StarterTile(
    badge: String,
    title: String,
    subtitle: String,
    accented: Boolean,
    palette: ThemePalette,
    onClick: () -> Unit
) {
    Column(
        modifier = Modifier
            .width(138.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(if (accented) palette.accentSoft else palette.surface)
            .border(1.dp, if (accented) palette.accent.copy(alpha = 0.45f) else palette.border, RoundedCornerShape(16.dp))
            .kalkKeyClickable(0.95f, onClick = onClick)
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Box(
            modifier = Modifier
                .size(30.dp)
                .clip(RoundedCornerShape(9.dp))
                .background(if (accented) palette.accent else palette.surfaceElevated),
            contentAlignment = Alignment.Center
        ) {
            Text(badge, color = if (accented) palette.accentInk else palette.accent, fontSize = 12.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
        }
        Text(title, color = palette.ink, fontSize = 13.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(subtitle, color = palette.inkMuted, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
