package eu.kalkapp.kalk.viewmodel

import android.app.Application
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.FileProvider
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import eu.kalkapp.kalk.engine.*
import eu.kalkapp.kalk.ui.AppTheme
import eu.kalkapp.kalk.widget.KalkWidgets
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.math.BigDecimal
import java.math.RoundingMode
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

enum class SimpleVATState {
    NONE, ADDED, STRIPPED
}

class KalkViewModel(application: Application) : AndroidViewModel(application) {

    private val prefs = application.getSharedPreferences("kalk_prefs", Context.MODE_PRIVATE)
    private val securePrefs = application.getSharedPreferences("kalk_keys_private", Context.MODE_PRIVATE)
    private val sheetsFile = File(application.filesDir, "sheets_v1.json")
    private val simpleLogFile = File(application.filesDir, "simple_log_v1.json")

    // Navigation & Global Settings
    var mode by mutableStateOf(AppMode.SIMPLE)
    var modeDirection by mutableStateOf(1)

    fun switchMode(target: AppMode) {
        if (target == mode) return
        modeDirection = if (target.ordinal >= mode.ordinal) 1 else -1
        mode = target
    }
    var language by mutableStateOf(AppLanguage.fromCode(prefs.getString("language", "hu") ?: "hu"))
    var theme by mutableStateOf(AppTheme.fromRaw(prefs.getString("theme", "graphite") ?: "graphite"))
    var defaultCurrency by mutableStateOf(CurrencyCode.fromRaw(prefs.getString("defaultCurrency", "HUF") ?: "HUF"))
    var defaultVAT by mutableStateOf(
        (prefs.getString("defaultVAT", "27")?.toBigDecimalOrNull()) ?: BigDecimal("27")
    )

    // Modals & Toasts
    var showSettings by mutableStateOf(false)
    var showAIImport by mutableStateOf(false)
    var showAIAssistant by mutableStateOf(false)
    var toastMessage by mutableStateOf<String?>(null)
    private var toastJob: Job? = null

    // Mode 1: Simple Calculator ("Számol")
    var simpleInput by mutableStateOf("0")
    var simpleJustEvaluated by mutableStateOf(false)
    var simpleLastExpression by mutableStateOf("")
    var simpleVATState by mutableStateOf(SimpleVATState.NONE)
    var simpleVATBaseFormula by mutableStateOf<String?>(null)
    var simpleVATBaseExpression by mutableStateOf("")
    var simpleLog by mutableStateOf<List<SimpleLogItem>>(emptyList())

    // Mode 2 & 4: Sheets & Tape ("Szalag" & "Lapok")
    var sheets by mutableStateOf<List<CalcSheet>>(emptyList())
    var activeSheetId by mutableStateOf("")
    var editingLineId by mutableStateOf<String?>(null)
    var draftFormula by mutableStateOf("")
    var draftLabel by mutableStateOf("")
    var draftFormat by mutableStateOf<LineFormat?>(null)
    var quickListMode by mutableStateOf(false)
    var sheetSearchQuery by mutableStateOf("")
    private var tapeVATState by mutableStateOf(SimpleVATState.NONE)
    private var tapeVATBaseFormula by mutableStateOf<String?>(null)
    private val undoStack = ArrayDeque<List<TapeLine>>()
    private val redoStack = ArrayDeque<List<TapeLine>>()

    // Mode 3: FX & Charts ("Árfolyam")
    var rateTable by mutableStateOf(loadCachedRateTable())
    var isRefreshingRates by mutableStateOf(false)
    var fxAmountString by mutableStateOf("1000")
    var fxFrom by mutableStateOf(CurrencyCode.fromRaw(prefs.getString("fxFrom", "EUR") ?: "EUR"))
    var fxTo by mutableStateOf(CurrencyCode.fromRaw(prefs.getString("fxTo", "HUF") ?: "HUF"))
    var fxProvider by mutableStateOf(FXProvider.fromRaw(prefs.getString("fxProvider", "revolut") ?: "revolut"))
    var revolutPlan by mutableStateOf(RevolutPlan.fromRaw(prefs.getString("revolutPlan", "standard") ?: "standard"))
    var revolutUsedString by mutableStateOf(prefs.getString("revolutUsed", "0") ?: "0")
    var bankFeeString by mutableStateOf(prefs.getString("bankFee", "1.5") ?: "1.5")
    var fxManualRateString by mutableStateOf("")
    var fxTimeframe by mutableStateOf(FXTimeframe.MONTH)
    var fxChartSummary by mutableStateOf(FXChartSummary.fallback(fxFrom, fxTo, rateTable))
    var isLoadingFXChart by mutableStateOf(false)
    var revolutLiveQuote by mutableStateOf<RevolutLiveQuote?>(null)
    var revolutLiveFailed by mutableStateOf(false)
    /** Nem hivatalos végpont → csak kérésre (alapból ki). */
    var revolutLiveEnabled by mutableStateOf(prefs.getBoolean("revolutLiveEnabled", false))
        private set

    fun setRevolutLive(enabled: Boolean) {
        revolutLiveEnabled = enabled
        prefs.edit().putBoolean("revolutLiveEnabled", enabled).apply()
        if (enabled) refreshRevolutLive() else { revolutLiveQuote = null; revolutLiveFailed = false }
    }

    // AI State
    var aiKey by mutableStateOf(securePrefs.getString("anthropic_api_key", "") ?: "")
    var aiModel by mutableStateOf(AIModel.fromRaw(prefs.getString("aiModel", AIModel.OPUS.raw) ?: AIModel.OPUS.raw))
    var aiBusy by mutableStateOf(false)
    var aiError by mutableStateOf<String?>(null)
    var aiDraft by mutableStateOf<AIDraft?>(null)
    var aiPrefillInstruction by mutableStateOf("")
    var aiAdviceBusy by mutableStateOf(false)
    var aiAdviceError by mutableStateOf<String?>(null)
    var aiAdvice by mutableStateOf<AIAdvice?>(null)

    val hu: Boolean get() = language == AppLanguage.HU
    val canUndo: Boolean get() = undoStack.isNotEmpty()
    val canRedo: Boolean get() = redoStack.isNotEmpty()
    val hasAIKey: Boolean get() = aiKey.isNotBlank()

    init {
        loadSheetsAndLog()
        refreshECBRatesSilently()
        reloadFXChart()
    }

    // --- Persistence ---

    private fun loadCachedRateTable(): ExchangeRateTable {
        val raw = prefs.getString("cached_ecb_rates", null) ?: return ExchangeRateTable.defaultFallback
        return runCatching { ExchangeRateTable.fromJson(JSONObject(raw)) }.getOrNull()
            ?: ExchangeRateTable.defaultFallback
    }

    private fun loadSheetsAndLog() {
        val loadedSheets = runCatching {
            if (!sheetsFile.exists()) emptyList()
            else {
                val arr = JSONArray(sheetsFile.readText(Charsets.UTF_8))
                buildList {
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { add(CalcSheet.fromJson(it)) }
                    }
                }
            }
        }.getOrDefault(emptyList())

        if (loadedSheets.isEmpty()) {
            val s1 = SheetTemplate.WEBSHOP_PRICING.makeSheet(defaultCurrency, defaultVAT, language)
            val s2 = SheetTemplate.RESTAURANT_FOOD_COST.makeSheet(
                defaultCurrency,
                SheetTemplate.RESTAURANT_FOOD_COST.suggestedVAT(defaultCurrency, defaultVAT),
                language
            )
            sheets = listOf(s1, s2)
            activeSheetId = s1.id
            saveSheets()
        } else {
            sheets = loadedSheets
            val savedId = prefs.getString("activeSheetId", null)
            activeSheetId = sheets.firstOrNull { it.id == savedId }?.id ?: sheets.first().id
        }

        simpleLog = runCatching {
            if (!simpleLogFile.exists()) emptyList()
            else {
                val arr = JSONArray(simpleLogFile.readText(Charsets.UTF_8))
                buildList {
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { add(SimpleLogItem.fromJson(it)) }
                    }
                }
            }
        }.getOrDefault(emptyList())
    }

    private fun saveSheets() {
        runCatching {
            val arr = JSONArray()
            sheets.forEach { arr.put(it.toJson()) }
            sheetsFile.writeText(arr.toString(), Charsets.UTF_8)
            prefs.edit().putString("activeSheetId", activeSheetId).apply()
            KalkWidgets.updateAll(getApplication())
        }
    }

    private fun saveSimpleLog() {
        runCatching {
            val arr = JSONArray()
            simpleLog.take(100).forEach { arr.put(it.toJson()) }
            simpleLogFile.writeText(arr.toString(), Charsets.UTF_8)
        }
    }

    fun updateLanguage(lang: AppLanguage) {
        language = lang
        prefs.edit().putString("language", lang.code).apply()
        KalkWidgets.updateAll(getApplication())
    }

    fun updateTheme(newTheme: AppTheme) {
        theme = newTheme
        prefs.edit().putString("theme", newTheme.raw).apply()
        KalkWidgets.updateAll(getApplication())
    }

    fun updateDefaultVAT(newVat: BigDecimal) {
        val clamped = newVat.max(BigDecimal.ZERO).min(BigDecimal("100"))
        defaultVAT = clamped
        prefs.edit().putString("defaultVAT", clamped.stripTrailingZeros().toPlainString()).apply()
        KalkWidgets.updateAll(getApplication())

        // Recompute if Simple VAT is locked!
        val base = simpleVATBaseFormula
        if (simpleVATState != SimpleVATState.NONE && base != null) {
            val baseVal = DecimalEngine.evaluateSimple(base, clamped).value
            if (baseVal != null) {
                val factor = BigDecimal.ONE.add(clamped.divide(BigDecimal(100), 8, RoundingMode.HALF_UP))
                val updated = if (simpleVATState == SimpleVATState.ADDED) {
                    baseVal.multiply(factor)
                } else {
                    baseVal.divide(factor, 8, RoundingMode.HALF_UP)
                }
                val vatTxt = Formatting.formatDecimal(clamped, 1, 0, language)
                simpleInput = Formatting.formatInputPlain(updated)
                simpleLastExpression = if (simpleVATState == SimpleVATState.ADDED) {
                    "${Formatting.formatDecimal(baseVal, 2, 0, language)} + $vatTxt% ÁFA"
                } else {
                    "${Formatting.formatDecimal(baseVal, 2, 0, language)} − $vatTxt% ÁFA"
                }
            }
        }
    }

    fun updateDefaultCurrency(code: CurrencyCode) {
        defaultCurrency = code
        prefs.edit().putString("defaultCurrency", code.name).apply()
    }

    fun updateActiveSheetBaseCurrency(code: CurrencyCode) {
        updateActiveSheet { it.copy(baseCurrency = code, updatedAt = System.currentTimeMillis()) }
    }

    fun updateActiveSheetVAT(rate: BigDecimal) {
        val clamped = rate.max(BigDecimal.ZERO).min(BigDecimal("100"))
        updateActiveSheet { it.copy(vatRate = clamped, updatedAt = System.currentTimeMillis()) }
    }

    fun saveAIKey(key: String) {
        aiKey = key.trim()
        securePrefs.edit().putString("anthropic_api_key", aiKey).apply()
    }

    fun updateAIModel(model: AIModel) {
        aiModel = model
        prefs.edit().putString("aiModel", model.raw).apply()
    }

    fun showToast(msg: String) {
        toastMessage = msg
        toastJob?.cancel()
        toastJob = viewModelScope.launch {
            delay(2000)
            toastMessage = null
        }
    }

    fun copyToClipboard(text: String) {
        val cm = getApplication<Application>().getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("KALK", text))
        showToast(if (hu) "Vágólapra másolva" else "Copied")
    }

    // --- Mode 1: Simple Calculator ("Számol") ---

    val simpleLiveResult: BigDecimal?
        get() = DecimalEngine.evaluateSimple(simpleInput, defaultVAT).value

    val simpleDisplayString: String
        get() {
            val trimmed = simpleInput.trim()
            val isPureNum = trimmed.all { it.isDigit() || it == '.' || it == ',' || it == '-' }
            if (isPureNum && !simpleJustEvaluated) {
                val neg = trimmed.startsWith("-")
                val body = if (neg) trimmed.drop(1) else trimmed
                val parts = body.replace(',', '.').split('.')
                val intPart = parts.firstOrNull()?.toBigDecimalOrNull()
                if (intPart != null) {
                    val formattedInt = Formatting.formatDecimal(intPart, 0, 0, language)
                    val sep = if (hu) "," else "."
                    val frac = if (parts.size > 1) "$sep${parts[1]}" else if (body.endsWith(".") || body.endsWith(",")) sep else ""
                    return (if (neg) "−" else "") + formattedInt + frac
                }
            }
            val v = simpleLiveResult
            if (v != null) {
                return Formatting.formatDecimal(v, maxFractionDigits = 6, minFractionDigits = 0, language = language)
            }
            return DecimalEngine.prettifyOperators(simpleInput)
        }

    private fun resetSimpleVATLock() {
        simpleVATState = SimpleVATState.NONE
        simpleVATBaseFormula = null
        simpleVATBaseExpression = ""
    }

    fun simpleTapDigit(d: String) {
        resetSimpleVATLock()
        if (simpleJustEvaluated) {
            simpleInput = d
            simpleLastExpression = ""
            simpleJustEvaluated = false
            return
        }
        simpleInput = if (simpleInput == "0") d else simpleInput + d
    }

    fun simpleTapDecimal() {
        resetSimpleVATLock()
        if (simpleJustEvaluated) {
            simpleInput = "0."
            simpleLastExpression = ""
            simpleJustEvaluated = false
            return
        }
        val lastNumber = simpleInput.takeLastWhile { it.isDigit() || it == '.' || it == ',' }
        if (!lastNumber.contains('.') && !lastNumber.contains(',')) {
            simpleInput = if (lastNumber.isEmpty()) "${simpleInput}0." else "$simpleInput."
        }
    }

    fun simpleTapOperator(op: String) {
        resetSimpleVATLock()
        simpleJustEvaluated = false
        val t = simpleInput.trimEnd()
        if (t.isEmpty()) return
        val last = t.last()
        simpleInput = if ("+-*/".contains(last)) {
            t.dropLast(1) + op
        } else {
            "$t$op"
        }
    }

    fun simpleTapPercent() {
        resetSimpleVATLock()
        simpleJustEvaluated = false
        if (!simpleInput.endsWith("%")) {
            simpleInput += "%"
        }
    }

    fun simpleToggleSign() {
        resetSimpleVATLock()
        val v = simpleLiveResult ?: return
        val neg = v.negate()
        simpleInput = Formatting.formatInputPlain(neg)
        simpleJustEvaluated = true
    }

    fun simpleBackspace() {
        resetSimpleVATLock()
        if (simpleJustEvaluated) {
            simpleClear()
            return
        }
        simpleInput = if (simpleInput.length <= 1) "0" else simpleInput.dropLast(1)
    }

    fun simpleClear() {
        resetSimpleVATLock()
        simpleInput = "0"
        simpleLastExpression = ""
        simpleJustEvaluated = false
    }

    fun simpleEquals() {
        val v = simpleLiveResult ?: return
        val prettyExpr = DecimalEngine.prettifyOperators(simpleInput)
        val formattedRes = Formatting.formatDecimal(v, 4, 0, language)
        val rawPlain = Formatting.formatInputPlain(v)
        val hasOperator = simpleInput.drop(1).any { "+-*/%".contains(it) }
        if (hasOperator) {
            val item = SimpleLogItem(
                expression = "$prettyExpr =",
                result = formattedRes,
                rawFormula = rawPlain
            )
            simpleLog = (listOf(item) + simpleLog).take(100)
            saveSimpleLog()
        }
        resetSimpleVATLock()
        simpleLastExpression = "$prettyExpr ="
        simpleInput = rawPlain
        simpleJustEvaluated = true
    }

    fun simpleAddVAT() {
        if (simpleVATState == SimpleVATState.ADDED) return
        if (simpleVATState == SimpleVATState.STRIPPED && simpleVATBaseFormula != null) {
            simpleInput = simpleVATBaseFormula!!
            simpleLastExpression = simpleVATBaseExpression
            simpleJustEvaluated = true
            resetSimpleVATLock()
            return
        }
        val baseVal = simpleLiveResult ?: return
        val baseRaw = Formatting.formatInputPlain(baseVal)
        val prevExpr = simpleLastExpression
        val factor = BigDecimal.ONE.add(defaultVAT.divide(BigDecimal(100), 8, RoundingMode.HALF_UP))
        val gross = baseVal.multiply(factor)
        val vatTxt = Formatting.formatDecimal(defaultVAT, 1, 0, language)

        simpleVATBaseFormula = baseRaw
        simpleVATBaseExpression = prevExpr
        simpleVATState = SimpleVATState.ADDED
        simpleLastExpression = "${Formatting.formatDecimal(baseVal, 2, 0, language)} + $vatTxt% ÁFA"
        simpleInput = Formatting.formatInputPlain(gross)
        simpleJustEvaluated = true

        val item = SimpleLogItem(
            expression = simpleLastExpression,
            result = Formatting.formatDecimal(gross, 2, 0, language),
            rawFormula = simpleInput
        )
        simpleLog = (listOf(item) + simpleLog).take(100)
        saveSimpleLog()
    }

    fun simpleRemoveVAT() {
        if (simpleVATState == SimpleVATState.STRIPPED) return
        if (simpleVATState == SimpleVATState.ADDED && simpleVATBaseFormula != null) {
            simpleInput = simpleVATBaseFormula!!
            simpleLastExpression = simpleVATBaseExpression
            simpleJustEvaluated = true
            resetSimpleVATLock()
            return
        }
        val baseVal = simpleLiveResult ?: return
        val baseRaw = Formatting.formatInputPlain(baseVal)
        val prevExpr = simpleLastExpression
        val factor = BigDecimal.ONE.add(defaultVAT.divide(BigDecimal(100), 8, RoundingMode.HALF_UP))
        if (factor.compareTo(BigDecimal.ZERO) == 0) return
        val net = baseVal.divide(factor, 8, RoundingMode.HALF_UP)
        val vatTxt = Formatting.formatDecimal(defaultVAT, 1, 0, language)

        simpleVATBaseFormula = baseRaw
        simpleVATBaseExpression = prevExpr
        simpleVATState = SimpleVATState.STRIPPED
        simpleLastExpression = "${Formatting.formatDecimal(baseVal, 2, 0, language)} − $vatTxt% ÁFA"
        simpleInput = Formatting.formatInputPlain(net)
        simpleJustEvaluated = true

        val item = SimpleLogItem(
            expression = simpleLastExpression,
            result = Formatting.formatDecimal(net, 2, 0, language),
            rawFormula = simpleInput
        )
        simpleLog = (listOf(item) + simpleLog).take(100)
        saveSimpleLog()
    }

    fun reuseSimpleLogItem(item: SimpleLogItem) {
        resetSimpleVATLock()
        simpleInput = item.rawFormula
        simpleLastExpression = item.expression
        simpleJustEvaluated = true
    }

    fun clearSimpleLog() {
        simpleLog = emptyList()
        saveSimpleLog()
    }

    fun sendSimpleToTape() {
        val v = simpleLiveResult ?: return
        val sheet = activeSheet
        val newLine = TapeLine(
            label = if (simpleLastExpression.isNotBlank()) simpleLastExpression.removeSuffix("=").trim() else "",
            formula = Formatting.formatInputPlain(v),
            format = LineFormat.Currency(sheet.baseCurrency)
        )
        pushUndo()
        updateActiveSheet { s ->
            val mutable = s.lines.toMutableList()
            val idx = DecimalEngine.insertionIndexForNewItem(mutable, newLine)
            mutable.add(idx, newLine)
            s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
        }
        mode = AppMode.CALCULATOR
        showToast(if (hu) "Átküldve a szalagra" else "Sent to tape")
    }

    // --- Mode 2 & 4: Sheets & Tape ("Szalag" & "Lapok") ---

    val activeSheet: CalcSheet
        get() = sheets.firstOrNull { it.id == activeSheetId } ?: sheets.firstOrNull()
            ?: CalcSheet(title = if (hu) "Új lap" else "New Sheet", baseCurrency = defaultCurrency, vatRate = defaultVAT)

    val evaluatedLines: List<EvaluatedLine>
        get() = DecimalEngine.evaluate(activeSheet, rateTable)

    val heroEvaluatedLine: EvaluatedLine?
        get() {
            val evs = evaluatedLines
            return evs.lastOrNull { it.line.isHighlightedResult && it.roundedValue != null }
                ?: evs.lastOrNull { it.roundedValue != null }
        }

    val draftPreviewFormatted: String?
        get() {
            if (draftFormula.isBlank()) return null
            val sheet = activeSheet
            val evs = evaluatedLines
            val above = if (editingLineId != null) {
                val idx = evs.indexOfFirst { it.line.id == editingLineId }
                if (idx >= 0) evs.subList(0, idx) else evs
            } else evs
            val targetFmt = draftFormat ?: LineFormat.Currency(sheet.baseCurrency)
            val res = DecimalEngine.evaluateDraft(draftFormula, sheet, above, targetFmt, rateTable)
            val valBd = res.value ?: return null
            val scale = when (targetFmt) {
                is LineFormat.Currency -> targetFmt.code.defaultScale
                LineFormat.Percent -> 1
                LineFormat.Number -> 2
            }
            val fakeLine = TapeLine(formula = draftFormula, format = targetFmt)
            return Formatting.formatLineValue(
                EvaluatedLine(fakeLine, valBd, DecimalEngine.round(valBd, scale)),
                language
            )
        }

    private fun updateActiveSheet(transform: (CalcSheet) -> CalcSheet) {
        val id = activeSheet.id
        sheets = sheets.map { if (it.id == id) transform(it) else it }
        saveSheets()
    }

    private fun pushUndo() {
        undoStack.addLast(activeSheet.lines)
        if (undoStack.size > 40) undoStack.removeFirst()
        redoStack.clear()
    }

    fun undo() {
        if (undoStack.isEmpty()) return
        redoStack.addLast(activeSheet.lines)
        val prev = undoStack.removeLast()
        cancelEditingLine()
        updateActiveSheet { it.copy(lines = prev, updatedAt = System.currentTimeMillis()) }
    }

    fun redo() {
        if (redoStack.isEmpty()) return
        undoStack.addLast(activeSheet.lines)
        val next = redoStack.removeLast()
        cancelEditingLine()
        updateActiveSheet { it.copy(lines = next, updatedAt = System.currentTimeMillis()) }
    }

    fun selectSheet(id: String) {
        cancelEditingLine()
        undoStack.clear()
        redoStack.clear()
        activeSheetId = id
        prefs.edit().putString("activeSheetId", id).apply()
        KalkWidgets.updateAll(getApplication())
        switchMode(AppMode.CALCULATOR)
    }

    fun createNewSheet(template: SheetTemplate) {
        val vat = template.suggestedVAT(defaultCurrency, defaultVAT)
        val created = template.makeSheet(defaultCurrency, vat, language)
        sheets = listOf(created) + sheets
        selectSheet(created.id)
    }

    fun renameSheet(id: String, newTitle: String) {
        val trimmed = newTitle.trim()
        if (trimmed.isEmpty()) return
        sheets = sheets.map { if (it.id == id) it.copy(title = trimmed, updatedAt = System.currentTimeMillis()) else it }
        saveSheets()
    }

    fun togglePinSheet(id: String) {
        sheets = sheets.map { if (it.id == id) it.copy(isPinned = !it.isPinned) else it }
        saveSheets()
    }

    fun duplicateSheet(id: String, customTitle: String? = null) {
        val orig = sheets.firstOrNull { it.id == id } ?: return
        val idMap = orig.lines.associate { it.id to java.util.UUID.randomUUID().toString() }
        val copiedLines = orig.lines.map { line ->
            var newFormula = line.formula
            idMap.forEach { (oldId, newId) ->
                newFormula = newFormula.replace("@{$oldId}", "@{$newId}", ignoreCase = true)
            }
            line.copy(id = idMap[line.id]!!, formula = newFormula)
        }
        val title = customTitle?.trim()?.takeIf { it.isNotEmpty() } ?: "${orig.title} (2)"
        val copy = orig.copy(
            id = java.util.UUID.randomUUID().toString(),
            title = title,
            lines = copiedLines,
            isPinned = false,
            createdAt = System.currentTimeMillis(),
            updatedAt = System.currentTimeMillis()
        )
        sheets = listOf(copy) + sheets
        selectSheet(copy.id)
    }

    fun deleteSheet(id: String) {
        val remaining = sheets.filterNot { it.id == id }
        if (remaining.isEmpty()) {
            val blank = SheetTemplate.BLANK.makeSheet(defaultCurrency, defaultVAT, language)
            sheets = listOf(blank)
            activeSheetId = blank.id
        } else {
            sheets = remaining
            if (activeSheetId == id) activeSheetId = remaining.first().id
        }
        saveSheets()
    }

    fun startEditingLine(line: TapeLine) {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        editingLineId = line.id
        draftFormula = line.formula
        draftLabel = line.label
        draftFormat = line.format
    }

    fun cancelEditingLine() {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        editingLineId = null
        draftFormula = ""
        draftLabel = ""
        draftFormat = null
    }

    fun deleteLine(lineId: String) {
        pushUndo()
        if (editingLineId == lineId) cancelEditingLine()
        updateActiveSheet { s ->
            s.copy(lines = s.lines.filterNot { it.id == lineId }, updatedAt = System.currentTimeMillis())
        }
    }

    fun toggleHighlightLine(lineId: String) {
        pushUndo()
        updateActiveSheet { s ->
            s.copy(
                lines = s.lines.map { if (it.id == lineId) it.copy(isHighlightedResult = !it.isHighlightedResult) else it },
                updatedAt = System.currentTimeMillis()
            )
        }
    }

    fun changeLineFormat(lineId: String, format: LineFormat) {
        pushUndo()
        updateActiveSheet { s ->
            s.copy(
                lines = s.lines.map { if (it.id == lineId) it.copy(format = format) else it },
                updatedAt = System.currentTimeMillis()
            )
        }
    }

    fun tapeTapToken(tok: String) {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        draftFormula += tok
    }

    fun tapeTapParenthesis() {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        val opens = draftFormula.count { it == '(' }
        val closes = draftFormula.count { it == ')' }
        val last = draftFormula.trimEnd().lastOrNull()
        val shouldOpen = opens <= closes || last == null || "+-*/(".contains(last)
        draftFormula += if (shouldOpen) "(" else ")"
    }

    fun tapeInsertRowRef(lineId: String) {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        val tok = DecimalEngine.token(lineId)
        val trimmed = draftFormula.trimEnd()
        val needsPlus = trimmed.isNotEmpty() && !"+-*/(".contains(trimmed.last())
        draftFormula = if (needsPlus) "$trimmed + $tok" else "$trimmed$tok"
    }

    fun tapeBackspace() {
        tapeVATState = SimpleVATState.NONE
        tapeVATBaseFormula = null
        val refMatch = Regex("""@\{[0-9A-Fa-f\-]{36}\}$""").find(draftFormula)
        draftFormula = if (refMatch != null) {
            draftFormula.removeRange(refMatch.range)
        } else if (draftFormula.isNotEmpty()) {
            draftFormula.dropLast(1)
        } else ""
    }

    fun tapeClear() {
        if (draftFormula.isNotEmpty() || draftLabel.isNotEmpty()) {
            draftFormula = ""
            draftLabel = ""
            tapeVATState = SimpleVATState.NONE
            tapeVATBaseFormula = null
        } else {
            cancelEditingLine()
        }
    }

    fun commitCurrentLine() {
        val f = draftFormula.trim()
        if (f.isEmpty()) {
            cancelEditingLine()
            return
        }
        pushUndo()
        val editId = editingLineId
        val sheet = activeSheet
        if (editId != null) {
            updateActiveSheet { s ->
                s.copy(
                    lines = s.lines.map { line ->
                        if (line.id == editId) {
                            line.copy(
                                label = draftLabel.trim(),
                                formula = f,
                                format = draftFormat ?: line.format
                            )
                        } else line
                    },
                    updatedAt = System.currentTimeMillis()
                )
            }
        } else {
            val isSum = DecimalEngine.formulaUsesSum(f)
            val newLine = TapeLine(
                label = draftLabel.trim().ifEmpty {
                    if (isSum) (if (hu) "Összesen" else "Total") else ""
                },
                formula = f,
                format = draftFormat ?: LineFormat.Currency(sheet.baseCurrency),
                isHighlightedResult = isSum
            )
            updateActiveSheet { s ->
                val mutable = s.lines.toMutableList()
                val idx = DecimalEngine.insertionIndexForNewItem(mutable, newLine)
                mutable.add(idx, newLine)
                s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
            }
        }
        cancelEditingLine()
    }

    fun quickAddFromText(raw: String): Boolean {
        val parsed = QuickEntry.parse(raw) ?: return false
        pushUndo()
        val sheet = activeSheet
        val newLine = TapeLine(
            label = parsed.first,
            formula = parsed.second,
            format = LineFormat.Currency(sheet.baseCurrency)
        )
        updateActiveSheet { s ->
            val mutable = s.lines.toMutableList()
            val idx = DecimalEngine.insertionIndexForNewItem(mutable, newLine)
            mutable.add(idx, newLine)
            s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
        }
        return true
    }

    fun tapeQuickAction(kind: String) {
        val sheet = activeSheet
        val evs = evaluatedLines
        // Single-apply VAT guard on draft formula if active
        if (draftFormula.isNotBlank()) {
            when (kind) {
                "addVat" -> {
                    if (tapeVATState == SimpleVATState.ADDED) return
                    if (tapeVATState == SimpleVATState.STRIPPED && tapeVATBaseFormula != null) {
                        draftFormula = tapeVATBaseFormula!!
                        tapeVATState = SimpleVATState.NONE
                        tapeVATBaseFormula = null
                        return
                    }
                    tapeVATBaseFormula = draftFormula
                    tapeVATState = SimpleVATState.ADDED
                    draftFormula = "($draftFormula) * (1 + vat%)"
                    return
                }
                "removeVat" -> {
                    if (tapeVATState == SimpleVATState.STRIPPED) return
                    if (tapeVATState == SimpleVATState.ADDED && tapeVATBaseFormula != null) {
                        draftFormula = tapeVATBaseFormula!!
                        tapeVATState = SimpleVATState.NONE
                        tapeVATBaseFormula = null
                        return
                    }
                    tapeVATBaseFormula = draftFormula
                    tapeVATState = SimpleVATState.STRIPPED
                    draftFormula = "($draftFormula) / (1 + vat%)"
                    return
                }
            }
        }

        // Otherwise append a derived row referencing the last valid row
        val lastEv = evs.lastOrNull { it.roundedValue != null } ?: return
        val refTok = DecimalEngine.token(lastEv.line.id)
        // Guard against adding duplicate +ÁFA or Nettósítás right after doing the exact same thing
        if (kind == "addVat" && lastEv.line.formula.contains("* (1 + vat%)")) return
        if (kind == "removeVat" && lastEv.line.formula.contains("/ (1 + vat%)")) return

        val (lbl, form) = when (kind) {
            "addVat" -> (if (hu) "Bruttó (+ÁFA)" else "Gross (+VAT)") to "$refTok * (1 + vat%)"
            "removeVat" -> (if (hu) "Nettó (−ÁFA)" else "Net (−VAT)") to "$refTok / (1 + vat%)"
            "vatAmount" -> (if (hu) "ÁFA összege" else "VAT amount") to "$refTok * vat%"
            "sum" -> (if (hu) "Összesen" else "Total") to "sum"
            "div2" -> "÷ 2" to "$refTok / 2"
            "div3" -> "÷ 3" to "$refTok / 3"
            "div4" -> "÷ 4" to "$refTok / 4"
            else -> return
        }
        pushUndo()
        val added = TapeLine(
            label = lbl,
            formula = form,
            format = LineFormat.Currency(sheet.baseCurrency),
            isHighlightedResult = kind == "sum" || kind == "addVat" || kind == "removeVat"
        )
        updateActiveSheet { s ->
            s.copy(lines = s.lines + added, updatedAt = System.currentTimeMillis())
        }
    }

    // --- Export & Sharing ---

    fun shareSheetText(context: Context, sheet: CalcSheet = activeSheet) {
        val ev = DecimalEngine.evaluate(sheet, rateTable)
        val txt = SheetExport.text(sheet, ev, language)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, sheet.title)
            putExtra(Intent.EXTRA_TEXT, txt)
        }
        context.startActivity(Intent.createChooser(intent, sheet.title))
    }

    fun shareSheetCSV(context: Context, sheet: CalcSheet = activeSheet) {
        val ev = DecimalEngine.evaluate(sheet, rateTable)
        val csvContent = SheetExport.csv(sheet, ev, language)
        runCatching {
            val exportDir = File(context.cacheDir, "exports").apply { mkdirs() }
            val safeName = sheet.title.replace(Regex("[^\\p{L}\\p{N}_\\-]"), "_").ifBlank { "kalk_sheet" }
            val file = File(exportDir, "$safeName.csv")
            file.writeText(csvContent, Charsets.UTF_8)
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/csv"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(Intent.createChooser(intent, "$safeName.csv"))
        }.onFailure {
            // Fallback to plain text CSV share if provider not ready
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/csv"
                putExtra(Intent.EXTRA_TEXT, csvContent)
            }
            context.startActivity(Intent.createChooser(intent, "${sheet.title}.csv"))
        }
    }

    // --- Mode 3: FX & Charts ---

    val fxAmount: BigDecimal
        get() = Formatting.parseUserDecimal(fxAmountString) ?: BigDecimal.ZERO

    val revolutFees: RevolutFeeBreakdown
        get() {
            val amt = fxAmount
            val amtHuf = rateTable.convert(amt, fxFrom, CurrencyCode.HUF)
            val used = Formatting.parseUserDecimal(revolutUsedString) ?: BigDecimal.ZERO
            return RevolutEstimator.fees(revolutPlan, amt, amtHuf, used)
        }

    val revolutLiveForPair: RevolutLiveQuote?
        get() = revolutLiveQuote?.takeIf { revolutLiveEnabled && it.from == fxFrom && it.to == fxTo }

    val currentFXQuote: FXQuote
        get() {
            val amt = fxAmount
            return when (fxProvider) {
                FXProvider.REVOLUT -> {
                    val live = revolutLiveForPair
                    val fees = revolutFees
                    val timeLabel = live?.let {
                        SimpleDateFormat("HH:mm", Locale.US).format(Date(it.fetchedAtMillis))
                    }
                    FXEngine.calculate(
                        amount = amt,
                        from = fxFrom,
                        to = fxTo,
                        rateTable = rateTable,
                        manualRate = live?.rate,
                        feeMode = FXFeeMode.Fixed(fees.total),
                        sourceOverride = if (live != null) FXRateSource.REVOLUT_LIVE else FXRateSource.ECB_REFERENCE,
                        rateDateOverride = timeLabel ?: rateTable.publicationDate,
                        language = language
                    )
                }
                FXProvider.ECB -> FXEngine.calculate(
                    amount = amt,
                    from = fxFrom,
                    to = fxTo,
                    rateTable = rateTable,
                    language = language
                )
                FXProvider.BANK -> {
                    val pct = Formatting.parseUserDecimal(bankFeeString) ?: BigDecimal.ZERO
                    FXEngine.calculate(
                        amount = amt,
                        from = fxFrom,
                        to = fxTo,
                        rateTable = rateTable,
                        feeMode = FXFeeMode.Percent(pct),
                        language = language
                    )
                }
                FXProvider.MANUAL -> {
                    val manual = Formatting.parseUserDecimal(fxManualRateString)
                    FXEngine.calculate(
                        amount = amt,
                        from = fxFrom,
                        to = fxTo,
                        rateTable = rateTable,
                        manualRate = manual,
                        sourceOverride = FXRateSource.MANUAL,
                        language = language
                    )
                }
            }
        }

    fun swapFXCurrencies() {
        val tmp = fxFrom
        fxFrom = fxTo
        fxTo = tmp
        prefs.edit().putString("fxFrom", fxFrom.name).putString("fxTo", fxTo.name).apply()
        reloadFXChart()
        refreshRevolutLive()
    }

    fun setFXPair(from: CurrencyCode, to: CurrencyCode) {
        fxFrom = from
        fxTo = to
        prefs.edit().putString("fxFrom", from.name).putString("fxTo", to.name).apply()
        reloadFXChart()
        refreshRevolutLive()
    }

    fun setFXProviderChoice(p: FXProvider) {
        fxProvider = p
        prefs.edit().putString("fxProvider", p.raw).apply()
        if (p == FXProvider.REVOLUT) refreshRevolutLive()
    }

    fun setRevolutPlanChoice(p: RevolutPlan) {
        revolutPlan = p
        prefs.edit().putString("revolutPlan", p.raw).apply()
    }

    fun updateRevolutUsed(s: String) {
        revolutUsedString = s
        prefs.edit().putString("revolutUsed", s).apply()
    }

    fun updateBankFee(s: String) {
        bankFeeString = s
        prefs.edit().putString("bankFee", s).apply()
    }

    fun setChartTimeframe(tf: FXTimeframe) {
        fxTimeframe = tf
        reloadFXChart()
    }

    fun refreshECBRatesSilently(showFeedback: Boolean = false) {
        if (isRefreshingRates) return
        isRefreshingRates = true
        viewModelScope.launch {
            runCatching { FXNetworkClient.fetchLatestECB() }
                .onSuccess { fresh ->
                    rateTable = fresh
                    prefs.edit().putString("cached_ecb_rates", fresh.toJson().toString()).apply()
                    KalkWidgets.updateAll(getApplication())
                    if (showFeedback) showToast(if (hu) "EKB árfolyam frissítve (${fresh.publicationDate})" else "ECB rates updated")
                }
                .onFailure {
                    if (showFeedback) showToast(if (hu) "Offline – mentett EKB árfolyam" else "Offline – cached ECB rates")
                }
            isRefreshingRates = false
        }
    }

    fun reloadFXChart() {
        isLoadingFXChart = true
        val f = fxFrom
        val t = fxTo
        val tf = fxTimeframe
        viewModelScope.launch {
            val summary = runCatching { FXNetworkClient.fetchECBHistory(f, t, tf, rateTable) }
                .getOrElse { FXChartSummary.fallback(f, t, rateTable) }
            if (f == fxFrom && t == fxTo && tf == fxTimeframe) {
                fxChartSummary = summary
                isLoadingFXChart = false
            }
        }
    }

    fun refreshRevolutLive() {
        if (!revolutLiveEnabled || fxProvider != FXProvider.REVOLUT) return
        val f = fxFrom
        val t = fxTo
        val amt = fxAmount
        viewModelScope.launch {
            runCatching { FXNetworkClient.fetchRevolutLive(f, t, amt, language) }
                .onSuccess { q ->
                    revolutLiveQuote = q
                    revolutLiveFailed = false
                }
                .onFailure {
                    revolutLiveFailed = true
                }
        }
    }

    fun insertFrozenFXIntoTape() {
        val quote = currentFXQuote
        val line = FXEngine.makeFrozenTapeLine(quote)
        pushUndo()
        updateActiveSheet { s ->
            val mutable = s.lines.toMutableList()
            val idx = DecimalEngine.insertionIndexForNewItem(mutable, line)
            mutable.add(idx, line)
            s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
        }
        mode = AppMode.CALCULATOR
        showToast(if (hu) "Rögzített árfolyammal beszúrva" else "Inserted with frozen FX")
    }

    // --- AI Actions ---

    fun runAIDraft(imageBytes: ByteArray?, instruction: String) {
        if (aiBusy) return
        aiBusy = true
        aiError = null
        val sheet = activeSheet
        viewModelScope.launch {
            runCatching {
                ClaudeAI.draft(
                    apiKey = aiKey,
                    model = aiModel,
                    imageJpegBytes = imageBytes,
                    instruction = instruction,
                    currency = sheet.baseCurrency,
                    vatRate = sheet.vatRate,
                    language = language
                )
            }.onSuccess { d ->
                aiDraft = d
            }.onFailure { e ->
                aiError = e.message ?: "AI error"
            }
            aiBusy = false
        }
    }

    fun commitAIDraft(draft: AIDraft, intoNewSheet: Boolean) {
        val sheet = activeSheet
        val newLines = ClaudeAI.tapeLines(draft, sheet.baseCurrency)
        if (intoNewSheet) {
            val created = CalcSheet(
                title = draft.title.ifBlank { if (hu) "AI lap" else "AI Sheet" },
                baseCurrency = sheet.baseCurrency,
                vatRate = sheet.vatRate,
                lines = newLines
            )
            sheets = listOf(created) + sheets
            selectSheet(created.id)
        } else {
            pushUndo()
            updateActiveSheet { s ->
                val mutable = s.lines.toMutableList()
                for (l in newLines) {
                    val idx = DecimalEngine.insertionIndexForNewItem(mutable, l)
                    mutable.add(idx, l)
                }
                s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
            }
            mode = AppMode.CALCULATOR
        }
        aiDraft = null
        showAIImport = false
    }

    fun askAIAdvice(question: String) {
        if (aiAdviceBusy || question.isBlank()) return
        aiAdviceBusy = true
        aiAdviceError = null
        val sheet = activeSheet
        val ev = evaluatedLines
        viewModelScope.launch {
            runCatching {
                ClaudeAI.advise(
                    apiKey = aiKey,
                    model = aiModel,
                    question = question,
                    sheet = sheet,
                    evaluated = ev,
                    language = language
                )
            }.onSuccess { adv ->
                aiAdvice = adv
            }.onFailure { e ->
                aiAdviceError = e.message ?: "AI error"
            }
            aiAdviceBusy = false
        }
    }

    fun applyAIAdviceLines(lines: List<AIDraftLine>) {
        val sheet = activeSheet
        val converted = lines.map { d ->
            TapeLine(
                label = d.label,
                formula = d.formula,
                format = LineFormat.Currency(sheet.baseCurrency),
                isHighlightedResult = d.kind == "total"
            )
        }
        pushUndo()
        updateActiveSheet { s ->
            val mutable = s.lines.toMutableList()
            for (l in converted) {
                val idx = DecimalEngine.insertionIndexForNewItem(mutable, l)
                mutable.add(idx, l)
            }
            s.copy(lines = mutable, updatedAt = System.currentTimeMillis())
        }
        mode = AppMode.CALCULATOR
        showToast(if (hu) "AI sorok hozzáadva" else "AI rows added")
    }
}
