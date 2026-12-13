package eu.kalkapp.kalk.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.viewmodel.KalkViewModel
import java.io.ByteArrayOutputStream
import java.math.BigDecimal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AIAssistantModal(vm: KalkViewModel, onDismiss: () -> Unit) {
    val p = vm.theme.palette
    val hu = vm.hu
    val sheet = vm.activeSheet
    var question by remember { mutableStateOf("") }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = p.background
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .fillMaxHeight(0.82f)
                .padding(horizontal = 16.dp)
                .padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            // Header
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    KalkVectorIcon(KalkGlyph.SPARKLES, p.accent, 18.dp)
                    Text("KALK AI", color = p.ink, fontSize = 18.sp, fontWeight = FontWeight.Bold)
                }
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(p.surfaceElevated)
                        .clickable {
                            onDismiss()
                            vm.showAIImport = true
                        }
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    KalkVectorIcon(KalkGlyph.CAMERA, p.accent, 14.dp)
                    Text(if (hu) "Fotó beolvasás" else "Scan photo", color = p.ink, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
            }

            // Active Sheet Context Card
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column {
                    Text(sheet.title, color = p.ink, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    Text(
                        text = "${sheet.lines.size} ${if (hu) "sor" else "rows"} · ÁFA ${Formatting.formatDecimal(sheet.vatRate, 1, 0, vm.language)}%",
                        color = p.inkMuted,
                        fontSize = 11.5.sp,
                        fontFamily = FontFamily.Monospace
                    )
                }
                vm.heroEvaluatedLine?.let { hero ->
                    Text(
                        text = Formatting.formatLineValue(hero, vm.language),
                        color = p.accent,
                        fontSize = 15.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold
                    )
                }
            }

            // Quick Prompt Chips
            val prompts = if (hu) listOf(
                "Belefér 15% akció?",
                "Elemezd a fedezetet",
                "Hol tudok spórolni?",
                "Mennyi legyen az ár 40% fedezethez?"
            ) else listOf(
                "Can we afford 15% off?",
                "Analyze the margin",
                "Where can I cut costs?",
                "Price for 40% margin?"
            )

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                prompts.forEach { pr ->
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(p.surface)
                            .border(1.dp, p.border, CircleShape)
                            .clickable { vm.askAIAdvice(pr) }
                            .padding(horizontal = 12.dp, vertical = 7.dp)
                    ) {
                        Text(pr, color = p.inkSecondary, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            }

            // Content body
            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                if (!vm.hasAIKey) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(p.surface)
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(
                            text = if (hu) "Állíts be saját Anthropic API-kulcsot a Beállításokban, és az AI látja az aktív lapodat, tanácsot ad, vagy sorokat szúr be."
                            else "Add your Anthropic API key in Settings so the AI can analyze your live sheet and suggest rows.",
                            color = p.inkSecondary,
                            fontSize = 13.sp
                        )
                        Button(
                            onClick = { onDismiss(); vm.showSettings = true },
                            colors = ButtonDefaults.buttonColors(containerColor = p.accent, contentColor = p.accentInk)
                        ) {
                            Text(if (hu) "Beállítások megnyitása" else "Open Settings", fontWeight = FontWeight.Bold)
                        }
                    }
                } else if (vm.aiAdviceBusy) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(p.surface)
                            .padding(16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        CircularProgressIndicator(color = p.accent, modifier = Modifier.size(20.dp), strokeWidth = 2.dp)
                        Text(if (hu) "Az AI elemzi a lapodat…" else "Analyzing your sheet…", color = p.inkSecondary, fontSize = 13.5.sp)
                    }
                } else if (vm.aiAdviceError != null) {
                    Text(
                        text = vm.aiAdviceError!!,
                        color = p.danger,
                        fontSize = 13.sp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(p.danger.copy(alpha = 0.12f))
                            .padding(14.dp)
                    )
                } else if (vm.aiAdvice != null) {
                    val adv = vm.aiAdvice!!
                    Text(
                        text = adv.reply,
                        color = p.ink,
                        fontSize = 14.5.sp,
                        lineHeight = 21.sp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(p.surface)
                            .border(1.dp, p.border, RoundedCornerShape(16.dp))
                            .padding(14.dp)
                    )
                    if (adv.suggestedLines.isNotEmpty()) {
                        Text(
                            text = if (hu) "JAVASOLT SOROK A SZALAGRA" else "SUGGESTED ROWS",
                            color = p.inkMuted,
                            fontSize = 10.5.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                        adv.suggestedLines.forEach { sl ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(p.surfaceElevated)
                                    .padding(horizontal = 12.dp, vertical = 8.dp),
                                horizontalArrangement = Arrangement.SpaceBetween
                            ) {
                                Text(sl.label, color = p.ink, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                                Text(sl.formula, color = p.accent, fontSize = 12.5.sp, fontFamily = FontFamily.Monospace)
                            }
                        }
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(44.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(p.accent)
                                .clickable {
                                    vm.applyAIAdviceLines(adv.suggestedLines)
                                    onDismiss()
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = if (hu) "Sorok hozzáadása a laphoz →" else "Add rows to sheet →",
                                color = p.accentInk,
                                fontSize = 14.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }
            }

            // Question input bar
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedTextField(
                    value = question,
                    onValueChange = { question = it },
                    placeholder = { Text(if (hu) "Kérdezz a lapodról…" else "Ask about your sheet…", color = p.inkMuted, fontSize = 13.5.sp) },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                    keyboardActions = KeyboardActions(onSend = {
                        if (question.isNotBlank()) {
                            vm.askAIAdvice(question)
                            question = ""
                        }
                    }),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    ),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.weight(1f)
                )
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(CircleShape)
                        .background(p.accent)
                        .clickable {
                            if (question.isNotBlank()) {
                                vm.askAIAdvice(question)
                                question = ""
                            }
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Text("↑", color = p.accentInk, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AIImportModal(vm: KalkViewModel, onDismiss: () -> Unit) {
    val p = vm.theme.palette
    val hu = vm.hu
    val context = LocalContext.current

    var instruction by remember { mutableStateOf(vm.aiPrefillInstruction) }
    var imageBytes by remember { mutableStateOf<ByteArray?>(null) }
    var previewBitmap by remember { mutableStateOf<Bitmap?>(null) }

    val cameraLauncher = rememberLauncherForActivityResult(ActivityResultContracts.TakePicturePreview()) { bmp ->
        if (bmp != null) {
            previewBitmap = bmp
            val out = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, 86, out)
            imageBytes = out.toByteArray()
        }
    }

    val galleryLauncher = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            runCatching {
                context.contentResolver.openInputStream(uri)?.use { stream ->
                    val raw = stream.readBytes()
                    val decoded = BitmapFactory.decodeByteArray(raw, 0, raw.size)
                    if (decoded != null) {
                        previewBitmap = decoded
                        val out = ByteArrayOutputStream()
                        decoded.compress(Bitmap.CompressFormat.JPEG, 84, out)
                        imageBytes = out.toByteArray()
                    }
                }
            }
        }
    }

    ModalBottomSheet(
        onDismissRequest = {
            vm.aiDraft = null
            onDismiss()
        },
        containerColor = p.background
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .fillMaxHeight(0.85f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                KalkVectorIcon(KalkGlyph.SPARKLES, p.accent, 18.dp)
                Text(if (hu) "AI beolvasás (Fotó / Szöveg)" else "AI Import (Photo / Text)", color = p.ink, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            }

            if (!vm.hasAIKey) {
                Text(
                    text = if (hu) "Ehhez add meg a saját Anthropic API-kulcsodat a Beállításokban." else "Please enter your Anthropic API key in Settings first.",
                    color = p.inkSecondary,
                    fontSize = 14.sp
                )
                Button(
                    onClick = { onDismiss(); vm.showSettings = true },
                    colors = ButtonDefaults.buttonColors(containerColor = p.accent, contentColor = p.accentInk)
                ) {
                    Text(if (hu) "Beállítások megnyitása" else "Open Settings", fontWeight = FontWeight.Bold)
                }
            } else if (vm.aiBusy) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 40.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    KalkMark(top = p.inkMuted, bottom = p.accent, size = 56.dp, animated = true)
                    Text(if (hu) "Olvasom a tételeket…" else "Reading items…", color = p.ink, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                }
            } else if (vm.aiDraft != null) {
                var localDraft by remember(vm.aiDraft) { mutableStateOf(vm.aiDraft!!) }

                OutlinedTextField(
                    value = localDraft.title,
                    onValueChange = { localDraft = localDraft.copy(title = it) },
                    label = { Text(if (hu) "Lap neve" else "Sheet title", color = p.inkMuted) },
                    singleLine = true,
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    ),
                    modifier = Modifier.fillMaxWidth()
                )

                localDraft.lines.forEachIndexed { idx, line ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(p.surface)
                            .border(1.dp, p.border, RoundedCornerShape(12.dp))
                            .clickable {
                                val updated = localDraft.lines.toMutableList()
                                updated[idx] = line.copy(included = !line.included)
                                localDraft = localDraft.copy(lines = updated)
                            }
                            .padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Checkbox(
                            checked = line.included,
                            onCheckedChange = { chk ->
                                val updated = localDraft.lines.toMutableList()
                                updated[idx] = line.copy(included = chk)
                                localDraft = localDraft.copy(lines = updated)
                            },
                            colors = CheckboxDefaults.colors(checkedColor = p.accent, checkmarkColor = p.accentInk)
                        )
                        Column(modifier = Modifier.weight(1f)) {
                            Text(line.label, color = p.ink, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                            Text(line.formula, color = p.accent, fontSize = 12.sp, fontFamily = FontFamily.Monospace)
                        }
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    Button(
                        onClick = { vm.commitAIDraft(localDraft, intoNewSheet = false) },
                        colors = ButtonDefaults.buttonColors(containerColor = p.surfaceElevated, contentColor = p.ink),
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(if (hu) "Aktív laphoz" else "Add to sheet", fontWeight = FontWeight.Bold)
                    }
                    Button(
                        onClick = { vm.commitAIDraft(localDraft, intoNewSheet = true) },
                        colors = ButtonDefaults.buttonColors(containerColor = p.accent, contentColor = p.accentInk),
                        modifier = Modifier.weight(1f)
                    ) {
                        Text(if (hu) "Új lapként →" else "New sheet →", fontWeight = FontWeight.Bold)
                    }
                }
            } else {
                Text(
                    text = if (hu) "Fotózz le egy blokkot, kézzel írt listát vagy szállítólevelet, vagy diktáld/írd le a tételeket."
                    else "Snap a receipt or handwritten list, or type what to calculate.",
                    color = p.inkSecondary,
                    fontSize = 13.5.sp
                )

                if (previewBitmap != null) {
                    Box(modifier = Modifier.fillMaxWidth()) {
                        Image(
                            bitmap = previewBitmap!!.asImageBitmap(),
                            contentDescription = null,
                            modifier = Modifier
                                .fillMaxWidth()
                                .heightIn(max = 200.dp)
                                .clip(RoundedCornerShape(14.dp))
                        )
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopEnd)
                                .padding(8.dp)
                                .size(28.dp)
                                .clip(CircleShape)
                                .background(p.background.copy(alpha = 0.8f))
                                .clickable { previewBitmap = null; imageBytes = null },
                            contentAlignment = Alignment.Center
                        ) {
                            KalkVectorIcon(KalkGlyph.CLOSE, p.ink, 14.dp)
                        }
                    }
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .height(46.dp)
                                .clip(RoundedCornerShape(13.dp))
                                .background(p.surface)
                                .border(1.dp, p.border, RoundedCornerShape(13.dp))
                                .clickable { cameraLauncher.launch(null) },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center
                        ) {
                            KalkVectorIcon(KalkGlyph.CAMERA, p.accent, 16.dp)
                            Spacer(Modifier.width(8.dp))
                            Text(if (hu) "Kamera" else "Camera", color = p.ink, fontWeight = FontWeight.SemiBold)
                        }
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .height(46.dp)
                                .clip(RoundedCornerShape(13.dp))
                                .background(p.surface)
                                .border(1.dp, p.border, RoundedCornerShape(13.dp))
                                .clickable { galleryLauncher.launch("image/*") },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center
                        ) {
                            Text(if (hu) "Képtár" else "Gallery", color = p.ink, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }

                OutlinedTextField(
                    value = instruction,
                    onValueChange = { instruction = it },
                    placeholder = { Text(if (hu) "pl. 3 pizza 2990, 2 kóla 690, plusz ÁFA" else "e.g. 3 pizzas 2990, 2 colas 690, plus VAT", color = p.inkMuted) },
                    minLines = 2,
                    maxLines = 4,
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    ),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth()
                )

                vm.aiError?.let { err ->
                    Text(err, color = p.danger, fontSize = 13.sp)
                }

                Button(
                    onClick = { vm.runAIDraft(imageBytes, instruction) },
                    enabled = imageBytes != null || instruction.isNotBlank(),
                    colors = ButtonDefaults.buttonColors(containerColor = p.accent, contentColor = p.accentInk),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(50.dp)
                ) {
                    Text(if (hu) "Beolvasás" else "Read items", fontSize = 15.sp, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsModal(vm: KalkViewModel, onDismiss: () -> Unit) {
    val p = vm.theme.palette
    val hu = vm.hu
    var customVatStr by remember(vm.defaultVAT) {
        mutableStateOf(Formatting.formatDecimal(vm.defaultVAT, 1, 0, vm.language))
    }
    var keyDraft by remember(vm.aiKey) { mutableStateOf(vm.aiKey) }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        containerColor = p.background
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .fillMaxHeight(0.88f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 18.dp)
                .padding(bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp)
        ) {
            Text(
                text = if (hu) "Beállítások" else "Settings",
                color = p.ink,
                fontSize = 22.sp,
                fontWeight = FontWeight.Bold
            )

            // 1. Themes (All 6!)
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    text = if (hu) "MEGJELENÉS / TÉMÁK" else "THEMES",
                    color = p.inkMuted,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold
                )
                AppTheme.entries.chunked(2).forEach { pair ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        pair.forEach { th ->
                            val tp = th.palette
                            val selected = vm.theme == th
                            Row(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(tp.surface)
                                    .border(
                                        width = if (selected) 2.dp else 1.dp,
                                        color = if (selected) tp.accent else p.border,
                                        shape = RoundedCornerShape(14.dp)
                                    )
                                    .clickable { vm.updateTheme(th) }
                                    .padding(11.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(9.dp)
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(tp.accent)
                                )
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(th.displayName(vm.language), color = tp.ink, fontSize = 13.5.sp, fontWeight = FontWeight.Bold)
                                    Text(th.tagline(vm.language), color = tp.inkSecondary, fontSize = 10.sp, maxLines = 1)
                                }
                            }
                        }
                    }
                }
            }

            // 2. Language
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    text = if (hu) "NYELV" else "LANGUAGE",
                    color = p.inkMuted,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold
                )
                SlidingSegment(
                    items = AppLanguage.entries.map { it to it.displayName },
                    selected = vm.language,
                    onSelect = { vm.updateLanguage(it) },
                    palette = p
                )
            }

            // 3. Default VAT + Custom Rate
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    text = if (hu) "ALAPÉRTELMEZETT ÁFA (SZÁMOL + ÚJ LAPOK)" else "DEFAULT VAT",
                    color = p.inkMuted,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                    listOf("27", "18", "5", "0").forEach { preset ->
                        val active = vm.defaultVAT.compareTo(BigDecimal(preset)) == 0
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(38.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (active) p.accent else p.surface)
                                .border(1.dp, if (active) p.accent else p.border, RoundedCornerShape(10.dp))
                                .clickable {
                                    customVatStr = preset
                                    vm.updateDefaultVAT(BigDecimal(preset))
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = "$preset%",
                                color = if (active) p.accentInk else p.ink,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Text(if (hu) "Egyedi ÁFA-kulcs (%):" else "Custom VAT rate (%):", color = p.inkSecondary, fontSize = 13.sp)
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        OutlinedTextField(
                            value = customVatStr,
                            onValueChange = {
                                customVatStr = it
                                Formatting.parseUserDecimal(it)?.let { bd -> vm.updateDefaultVAT(bd) }
                            },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                            colors = OutlinedTextFieldDefaults.colors(
                                focusedTextColor = p.ink,
                                unfocusedTextColor = p.ink,
                                focusedBorderColor = p.accent,
                                unfocusedBorderColor = p.border
                            ),
                            modifier = Modifier.width(96.dp)
                        )
                    }
                }
            }

            // 4. Base Currency
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(
                    text = if (hu) "ALAPDEVIZA" else "BASE CURRENCY",
                    color = p.inkMuted,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold
                )
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    CurrencyCode.entries.forEach { code ->
                        val active = vm.activeSheet.baseCurrency == code
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(11.dp))
                                .background(if (active) p.accentSoft else p.surface)
                                .border(1.dp, if (active) p.accent else p.border, RoundedCornerShape(11.dp))
                                .clickable {
                                    vm.updateDefaultCurrency(code)
                                    vm.updateActiveSheetBaseCurrency(code)
                                }
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            Text(code.symbol, color = p.accent, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Text(code.name, color = p.ink, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, fontSize = 12.sp)
                        }
                    }
                }
            }

            // 5. ECB Refresh
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column {
                    Text(if (hu) "EKB-referencia árfolyamok" else "ECB Reference Rates", color = p.ink, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    Text(vm.rateTable.publicationDate, color = p.inkMuted, fontSize = 11.5.sp, fontFamily = FontFamily.Monospace)
                }
                Button(
                    onClick = { vm.refreshECBRatesSilently(showFeedback = true) },
                    colors = ButtonDefaults.buttonColors(containerColor = p.surfaceElevated, contentColor = p.ink)
                ) {
                    Text(if (hu) "Frissítés" else "Refresh", fontWeight = FontWeight.SemiBold)
                }
            }

            // 5b. Revolut élő árfolyam (opt-in)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(14.dp))
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(if (hu) "Revolut élő árfolyam" else "Revolut live rate", color = p.ink, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    Text(
                        if (hu) "Nem hivatalos végpont, bármikor megszűnhet. Kikapcsolva EKB-árfolyam + Revolut díjtáblázat."
                        else "Unofficial endpoint, may stop working anytime. When off: ECB rate + Revolut fee table.",
                        color = p.inkMuted, fontSize = 11.5.sp
                    )
                }
                Switch(
                    checked = vm.revolutLiveEnabled,
                    onCheckedChange = { vm.setRevolutLive(it) },
                    colors = SwitchDefaults.colors(checkedTrackColor = p.accent, checkedThumbColor = p.accentInk)
                )
            }

            // 6. Claude AI Key & Model
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(p.surface)
                    .border(1.dp, p.border, RoundedCornerShape(16.dp))
                    .padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Text("CLAUDE AI (ANTHROPIC API)", color = p.inkMuted, fontSize = 11.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                SlidingSegment(
                    items = AIModel.entries.map { it to it.title(vm.language) },
                    selected = vm.aiModel,
                    onSelect = { vm.updateAIModel(it) },
                    palette = p
                )
                OutlinedTextField(
                    value = keyDraft,
                    onValueChange = {
                        keyDraft = it
                        vm.saveAIKey(it)
                    },
                    placeholder = { Text("sk-ant-...", color = p.inkMuted) },
                    singleLine = true,
                    visualTransformation = PasswordVisualTransformation(),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = p.ink,
                        unfocusedTextColor = p.ink,
                        focusedBorderColor = p.accent,
                        unfocusedBorderColor = p.border
                    ),
                    modifier = Modifier.fillMaxWidth()
                )
                Text(
                    text = if (hu) "A kulcs kizárólag ezen az eszközön tárolódik." else "Stored privately on this device only.",
                    color = p.inkMuted,
                    fontSize = 11.sp
                )
            }
        }
    }
}
