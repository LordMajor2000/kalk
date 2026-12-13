import Foundation
import CoreGraphics
import Observation
import WidgetKit
import KalkCore

enum AppMode: String, CaseIterable, Identifiable {
    case simple
    case calculator
    case fx
    case sheets

    var id: String { rawValue }
}

/// Kinek az árfolyamán váltasz? Ez határozza meg a díjat.
enum FXProvider: String, CaseIterable, Identifiable {
    case revolut, ecb, bank, manual
    var id: String { rawValue }
}

enum SimpleVATState: Equatable {
    case none
    case added
    case stripped
}

enum FXFeeChoice: String, CaseIterable, Identifiable {
    case none
    case percent
    case fixed

    var id: String { rawValue }
}

@Observable
@MainActor
final class AppViewModel {
    // Navigation & Appearance
    var mode: AppMode = .simple {
        didSet {
            let all = AppMode.allCases
            let a = all.firstIndex(of: oldValue) ?? 0
            let b = all.firstIndex(of: mode) ?? 0
            if a != b { modeDirection = b > a ? 1 : -1 }
        }
    }
    /// Fülváltás iránya (+1 jobbra, −1 balra) — az átmenet ebből csúszik.
    private(set) var modeDirection: CGFloat = 1

    // MARK: Egyszerű számológép (nagy számok, semmi extra)
    var simpleExpr: String = ""
    var simpleHistory: String = ""
    /// Az egyszerű számológép eddigi számításai (újraindítás után is megmaradnak, max. 100).
    var simpleLog: [SimpleLogItem] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(simpleLog) {
                UserDefaults.standard.set(data, forKey: "kalk.simpleLog")
            }
        }
    }

    private func logSimple(_ expression: String, _ result: Decimal) {
        let item = SimpleLogItem(expression: expression,
                                 result: NSDecimalNumber(decimal: DecimalEngine.round(result, scale: 10)).stringValue)
        if simpleLog.last?.expression == item.expression && simpleLog.last?.result == item.result { return }
        simpleLog.append(item)
        if simpleLog.count > 100 { simpleLog.removeFirst(simpleLog.count - 100) }
    }

    /// Előzmény-tétel eredményének visszatöltése a kijelzőre.
    func reuseSimple(_ item: SimpleLogItem) {
        Haptics.light()
        simpleVATState = .none
        simpleVATBase = nil
        simpleExpr = item.result
        simpleHistory = ""
        simpleJustEvaluated = true
    }

    func clearSimpleLog() {
        Haptics.medium()
        simpleLog.removeAll()
    }
    private(set) var simpleJustEvaluated = false
    private(set) var simpleVATState: SimpleVATState = .none
    private var simpleVATBase: Decimal? = nil

    var simpleResult: Decimal? {
        let e = simpleExpr.trimmingCharacters(in: .whitespaces)
        guard !e.isEmpty else { return nil }
        let probe = CalcSheet(title: "", lines: [TapeLine(formula: e, format: .number)])
        return DecimalEngine.evaluate(sheet: probe, rates: rateTable).first?.rawValue
    }

    func simpleTap(_ key: String) {
        let ops = ["+", "-", "*", "/"]
        var e = simpleExpr
        switch key {
        case "AC":
            e = ""; simpleHistory = ""
        case "⌫":
            if e.hasSuffix(" ") { e = String(e.dropLast(3)) } else if !e.isEmpty { e.removeLast() }
        case "=":
            guard let r = simpleResult else { return }
            Haptics.medium()
            simpleVATState = .none
            simpleVATBase = nil
            simpleHistory = DecimalEngine.prettifyOperators(e) + " ="
            logSimple(DecimalEngine.prettifyOperators(e), r)
            e = NSDecimalNumber(decimal: DecimalEngine.round(r, scale: 10)).stringValue
            simpleExpr = e
            simpleJustEvaluated = true
            return
        case "±":
            // az utolsó szám előjelét fordítja
            if let range = e.range(of: #"-?[0-9.]+%?$"#, options: .regularExpression) {
                let num = String(e[range])
                e.replaceSubrange(range, with: num.hasPrefix("-") ? String(num.dropFirst()) : "-" + num)
            }
        case _ where ops.contains(key):
            let trimmed = e.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { e = key == "-" ? "-" : "0 \(key) "; break }
            if let last = trimmed.last, ops.contains(String(last)) {
                e = String(trimmed.dropLast()).trimmingCharacters(in: .whitespaces) + " \(key) "
            } else {
                e = trimmed + " \(key) "
            }
        case ".", ",":
            let lastNumber = e.components(separatedBy: " ").last ?? ""
            if lastNumber.contains(".") { return }
            if simpleJustEvaluated { e = "" }
            e += (lastNumber.isEmpty || simpleJustEvaluated) ? "0." : "."
        default: // számjegy, %, zárójel
            if simpleJustEvaluated && key.first?.isNumber == true { e = "" ; simpleHistory = "" }
            e += key
        }
        simpleJustEvaluated = false
        simpleVATState = .none
        simpleVATBase = nil
        simpleExpr = e
    }

    /// +ÁFA / −ÁFA az egyszerű számológépben: egyszer nyomható irányonként (nem halmozódik duplán),
    /// az ellenkező irány pedig pontosan visszaállítja az eredeti alapösszeget.
    func simpleApplyVAT(add: Bool) {
        // Sametype guard: never apply +VAT twice or -VAT twice
        if add && simpleVATState == .added { return }
        if !add && simpleVATState == .stripped { return }

        // Opposite button pressed after VAT was applied -> restore exact original base
        if (add && simpleVATState == .stripped) || (!add && simpleVATState == .added),
           let original = simpleVATBase {
            Haptics.light()
            simpleExpr = NSDecimalNumber(decimal: DecimalEngine.round(original, scale: 10)).stringValue
            simpleHistory = ""
            simpleVATState = .none
            simpleVATBase = nil
            simpleJustEvaluated = true
            return
        }

        guard let r = simpleResult else { return }
        Haptics.medium()
        simpleVATBase = r
        simpleVATState = add ? .added : .stripped
        recomputeSimpleVATFromBase(logEntry: true)
    }

    private func recomputeSimpleVATFromBase(logEntry: Bool) {
        guard let r = simpleVATBase, simpleVATState != .none else { return }
        let add = (simpleVATState == .added)
        let factor = 1 + defaultVAT / 100
        let out = add ? r * factor : r / factor
        let rate = Formatting.formatDecimal(defaultVAT, scale: defaultVAT == defaultVAT.rounded0 ? 0 : 1, decimalSeparator: language == .hu ? "," : ".")
        let base = NSDecimalNumber(decimal: DecimalEngine.round(r, scale: 2)).stringValue
        simpleHistory = add ? "\(base) + \(rate)% ÁFA =" : "\(base) − \(rate)% ÁFA ="
        if logEntry {
            logSimple(add ? "\(base) + \(rate)% ÁFA" : "\(base) − \(rate)% ÁFA", out)
        }
        simpleExpr = NSDecimalNumber(decimal: DecimalEngine.round(out, scale: 10)).stringValue
        simpleJustEvaluated = true
    }

    /// Az egyszerű számológép eredményét új sorként a szalagra teszi.
    func sendSimpleToTape() {
        guard let r = simpleResult else { return }
        Haptics.success()
        undoStack.recordSnapshot(activeSheet.lines)
        var sheet = activeSheet
        let newLine = TapeLine(
            formula: NSDecimalNumber(decimal: DecimalEngine.round(r, scale: 10)).stringValue,
            format: .currency(sheet.baseCurrency)
        )
        let idx = DecimalEngine.insertionIndexForNewItem(in: sheet.lines, newLine: newLine)
        sheet.lines.insert(newLine, at: idx)
        activeSheet = sheet
        showToast(language == .hu ? "Szalagra téve" : "Added to tape")
    }
    var theme: AppTheme = .graphite {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "kalk.theme") }
    }
    var language: AppLanguage = .hu {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "kalk.language") }
    }
    var showSettings = false
    var toastMessage: String?

    // Sheets & Tape State
    private let repository: SheetRepository
    var sheets: [CalcSheet]
    var activeSheetID: UUID
    var editingLineID: UUID?
    var draftLabel: String = ""
    var draftFormula: String = ""
    var draftFormat: LineFormat?
    var undoStack = SheetUndoStack()

    // FX State (ECB Reference + Manual Rate + Manual Fee + Trading Chart)
    var rateTable: ExchangeRateTable = .defaultFallback
    var isRefreshingRates = false
    var fxAmountString: String = "1000"
    var fxFrom: CurrencyCode = .EUR
    var fxTo: CurrencyCode = .HUF
    var fxUseManualRate: Bool = false
    var fxManualRateString: String = ""
    var fxFeeChoice: FXFeeChoice = .none
    var fxFeeValueString: String = "1"
    var fxTimeframe: FXTimeframe = .month
    var fxProvider: FXProvider = .revolut {
        didSet { UserDefaults.standard.set(fxProvider.rawValue, forKey: "kalk.fxProvider") }
    }
    /// Előre megadott alapértelmezett ÁFA-kulcs (új lapok + egyszerű számológép +ÁFA/−ÁFA).
    var defaultVAT: Decimal = 27 {
        didSet {
            UserDefaults.standard.set(NSDecimalNumber(decimal: defaultVAT).stringValue, forKey: "kalk.defaultVAT")
            if simpleVATState != .none {
                recomputeSimpleVATFromBase(logEntry: false)
            }
        }
    }
    // MARK: AI (saját Anthropic-kulcs)
    var aiModel: AIModel = .opus {
        didSet { UserDefaults.standard.set(aiModel.rawValue, forKey: "kalk.aiModel") }
    }
    var hasAIKey: Bool = KeyStore.read()?.isEmpty == false
    var aiBusy = false
    var aiError: String?
    var aiDraft: AIDraft?
    var showAIImport = false
    var aiPrefillInstruction = ""

    func saveAIKey(_ key: String) {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if k.isEmpty { KeyStore.delete() } else { KeyStore.save(k) }
        hasAIKey = KeyStore.read()?.isEmpty == false
        showToast(hasAIKey ? (language == .hu ? "API-kulcs elmentve" : "API key saved") : (language == .hu ? "API-kulcs törölve" : "API key removed"))
    }

    /// Fotó és/vagy utasítás → tervezet (a szalagra csak jóváhagyás után kerül).
    func runAI(imageData: Data?, instruction: String) async {
        guard let key = KeyStore.read(), !key.isEmpty else {
            aiError = AIError.missingKey.errorDescription
            return
        }
        aiBusy = true
        aiError = nil
        aiDraft = nil
        defer { aiBusy = false }
        let jpeg = imageData.flatMap { ImagePrep.jpeg(from: $0) }
        do {
            let draft = try await ClaudeAI.draft(
                apiKey: key, model: aiModel, imageJPEG: jpeg, instruction: instruction,
                currency: activeSheet.baseCurrency, vatRate: activeSheet.vatRate, language: language
            )
            aiDraft = draft
            Haptics.success()
        } catch {
            aiError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            Haptics.medium()
        }
    }

    var showAIAssistant = false
    var showFloatingAI: Bool = true {
        didSet { UserDefaults.standard.set(showFloatingAI, forKey: "kalk.showFloatingAI") }
    }
    var aiAdvice: AIAdvice?
    var aiAdviceBusy = false
    var aiAdviceError: String?

    func askAIAdvice(_ question: String) async {
        guard let key = KeyStore.read(), !key.isEmpty else {
            aiAdviceError = AIError.missingKey.errorDescription
            return
        }
        aiAdviceBusy = true
        aiAdviceError = nil
        defer { aiAdviceBusy = false }
        do {
            let res = try await ClaudeAI.advise(
                apiKey: key,
                model: aiModel,
                question: question,
                sheet: activeSheet,
                evaluated: evaluatedLines,
                language: language
            )
            aiAdvice = res
            Haptics.success()
        } catch {
            aiAdviceError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            Haptics.medium()
        }
    }

    func applyAIAdviceLines(_ draftLines: [AIDraftLine]) {
        let tape = ClaudeAI.tapeLines(from: AIDraft(title: activeSheet.title, lines: draftLines), currency: activeSheet.baseCurrency)
        guard !tape.isEmpty else { return }
        Haptics.success()
        undoStack.recordSnapshot(activeSheet.lines)
        var sheet = activeSheet
        sheet.lines.append(contentsOf: tape)
        activeSheet = sheet
        editingLineID = nil
        mode = .calculator
        showToast(language == .hu ? "\(tape.count) sor hozzáadva" : "Added \(tape.count) rows")
    }

    /// Jóváhagyott tervezet → szalag (új lapként vagy a mostanihoz).
    func applyAIDraft(_ draft: AIDraft, asNewSheet: Bool) {
        let lines = ClaudeAI.tapeLines(from: draft, currency: activeSheet.baseCurrency)
        guard !lines.isEmpty else { return }
        Haptics.success()
        if asNewSheet {
            let sheet = CalcSheet(title: draft.title.isEmpty ? (language == .hu ? "AI lap" : "AI sheet") : draft.title,
                                  baseCurrency: activeSheet.baseCurrency, vatRate: activeSheet.vatRate, lines: lines)
            sheets.insert(sheet, at: 0)
            activeSheetID = sheet.id
            undoStack.reset()
            repository.saveSheets(sheets)
            persistAndSync()
        } else {
            undoStack.recordSnapshot(activeSheet.lines)
            var sheet = activeSheet
            sheet.lines.append(contentsOf: lines)
            activeSheet = sheet
        }
        editingLineID = nil
        aiDraft = nil
        mode = .calculator
    }

    var revolutPlan: RevolutPlan = .standard {
        didSet { UserDefaults.standard.set(revolutPlan.rawValue, forKey: "kalk.revolutPlan") }
    }
    /// E hónapban már átváltott összeg forintban (a Standard/Plus limithez).
    var revolutUsedString: String = "0"
    var bankFeeString: String = ""
    /// Revolut élő árfolyam (nil = nincs / nem elérhető → EKB-becslés)
    var revolutLive: RevolutLiveQuote?
    var revolutLiveFailed = false
    var fxChartSummary: FXChartSummary = FXChartSummary.fallback(
        from: .EUR,
        to: .HUF,
        rateTable: .defaultFallback,
        timeframe: .month
    )
    var isLoadingChart = false

    private let cloudSync = CloudSyncCoordinator()
    private var deletedSheetIDs: [UUID: Date] = [:]
    private var cloudObserver: NSObjectProtocol?
    var iCloudEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(iCloudEnabled, forKey: "kalk.iCloudEnabled")
            if iCloudEnabled { syncWithICloud(manual: false) }
        }
    }
    var lastSyncedAt: Date?
    /// A Revolut élő árfolyama nem hivatalos végpontról jön → csak kérésre (alapból ki).
    var revolutLiveEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(revolutLiveEnabled, forKey: "kalk.revolutLiveEnabled")
            if !revolutLiveEnabled { revolutLive = nil; revolutLiveFailed = false }
        }
    }

    var l10n: L10n { L10n(lang: language) }
    var palette: ThemePalette { theme.palette }

    init(repository: SheetRepository = SheetRepository()) {
        self.repository = repository
        let loaded = repository.loadSheets(defaultLanguage: .hu)
        self.sheets = loaded
        self.deletedSheetIDs = repository.loadDeletedIDs()
        self.activeSheetID = loaded.first!.id
        if UserDefaults.standard.object(forKey: "kalk.iCloudEnabled") != nil {
            self.iCloudEnabled = UserDefaults.standard.bool(forKey: "kalk.iCloudEnabled")
        }
        self.revolutLiveEnabled = UserDefaults.standard.bool(forKey: "kalk.revolutLiveEnabled")
        if UserDefaults.standard.object(forKey: "kalk.showFloatingAI") != nil {
            self.showFloatingAI = UserDefaults.standard.bool(forKey: "kalk.showFloatingAI")
        }
        if let data = UserDefaults.standard.data(forKey: "kalk.simpleLog"),
           let log = try? JSONDecoder().decode([SimpleLogItem].self, from: data) { self.simpleLog = log }
        if let raw = UserDefaults.standard.string(forKey: "kalk.defaultVAT"), let v = Decimal(string: raw) { self.defaultVAT = v }
        if let raw = UserDefaults.standard.string(forKey: "kalk.aiModel"), let m = AIModel(rawValue: raw) { self.aiModel = m }
        if let raw = UserDefaults.standard.string(forKey: "kalk.fxProvider"), let v = FXProvider(rawValue: raw) { self.fxProvider = v }
        if let raw = UserDefaults.standard.string(forKey: "kalk.revolutPlan"), let v = RevolutPlan(rawValue: raw) { self.revolutPlan = v }
        if let raw = UserDefaults.standard.string(forKey: "kalk.theme"), let t = AppTheme(rawValue: raw) { self.theme = t }
        if let raw = UserDefaults.standard.string(forKey: "kalk.language"), let l = AppLanguage(rawValue: raw) { self.language = l }
        if let data = UserDefaults.standard.data(forKey: Self.ratesCacheKey),
           let cached = try? JSONDecoder().decode(ExchangeRateTable.self, from: data),
           cached.publicationDate >= ExchangeRateTable.defaultFallback.publicationDate {
            self.rateTable = cached
            self.fxChartSummary = FXChartSummary.fallback(from: fxFrom, to: fxTo, rateTable: cached, timeframe: fxTimeframe)
        }

        // Observe iCloud KVS external changes (iPhone <-> Mac live sync)
        self.cloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncWithICloud(manual: false)
            }
        }

        if iCloudEnabled {
            syncWithICloud(manual: false)
        }
        updateWidgetSnapshot()
    }

    func persistAndSync() {
        repository.saveSheets(sheets)
        repository.saveDeletedIDs(deletedSheetIDs)
        updateWidgetSnapshot()
        if iCloudEnabled {
            if cloudSync.push(sheets: sheets, deletedIDs: deletedSheetIDs) {
                lastSyncedAt = Date()
            }
        }
    }

    func updateWidgetSnapshot() {
        guard !sheets.isEmpty else { return }
        let snap = WidgetSnapshotStore.build(sheet: activeSheet, rates: rateTable, language: language)
        WidgetSnapshotStore.save(snap)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func syncWithICloud(manual: Bool = false) {
        guard iCloudEnabled else { return }
        if let remote = cloudSync.pull() {
            let merged = SheetSyncMerger.merge(
                localSheets: sheets,
                localDeleted: deletedSheetIDs,
                remoteSheets: remote.sheets,
                remoteDeleted: remote.deletedIDs
            )
            if !merged.sheets.isEmpty {
                sheets = merged.sheets
                if !sheets.contains(where: { $0.id == activeSheetID }) {
                    activeSheetID = sheets.first!.id
                    editingLineID = nil
                }
            }
            deletedSheetIDs = merged.deletedIDs
            repository.saveSheets(sheets)
            repository.saveDeletedIDs(deletedSheetIDs)
            updateWidgetSnapshot()
        }
        if cloudSync.push(sheets: sheets, deletedIDs: deletedSheetIDs) {
            lastSyncedAt = Date()
            if manual {
                Haptics.success()
                showToast(language == .hu ? "iCloud szinkronizálva" : "iCloud synced")
            }
        } else if manual {
            showToast(language == .hu ? "iCloud nem elérhető" : "iCloud unavailable")
        }
    }

    /// Deep-link kezelő a Widgetből és Siri Parancsokból (`kalk://simple`, `kalk://tape`, `kalk://fx`, `kalk://ai`, `kalk://sheet/<UUID>`).
    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "kalk" else { return }
        let host = url.host?.lowercased() ?? ""
        switch host {
        case "simple":
            mode = .simple
        case "tape", "calculator":
            mode = .calculator
        case "fx":
            mode = .fx
        case "sheets":
            mode = .sheets
        case "ai":
            mode = .calculator
            showAIImport = true
        case "sheet":
            let rawID = url.pathComponents.dropFirst().first ?? ""
            if let uuid = UUID(uuidString: rawID), sheets.contains(where: { $0.id == uuid }) {
                openSheet(uuid)
            } else {
                mode = .calculator
            }
        default:
            break
        }
    }

    private static let ratesCacheKey = "kalk.ecbRates.v1"

    // MARK: - Active Sheet Accessors

    var activeSheetIndex: Int {
        sheets.firstIndex(where: { $0.id == activeSheetID }) ?? 0
    }

    var activeSheet: CalcSheet {
        get { sheets[activeSheetIndex] }
        set {
            var updated = newValue
            updated.updatedAt = Date()
            sheets[activeSheetIndex] = updated
            repository.saveSheets(sheets)
            persistAndSync()
        }
    }

    var evaluatedLines: [EvaluatedLine] {
        DecimalEngine.evaluate(sheet: activeSheet, rates: rateTable)
    }

    var activeEvaluatedDraft: EvaluatedLine? {
        if let editID = editingLineID {
            return evaluatedLines.first(where: { $0.id == editID })
        }
        guard !draftFormula.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        var tempSheet = activeSheet
        let format = draftFormat ?? .currency(activeSheet.baseCurrency)
        let draft = TapeLine(label: draftLabel, formula: draftFormula, format: format)
        let idx = DecimalEngine.insertionIndexForNewItem(in: tempSheet.lines, newLine: draft)
        tempSheet.lines.insert(draft, at: idx)
        return DecimalEngine.evaluate(sheet: tempSheet, rates: rateTable).first(where: { $0.id == draft.id })
    }

    // MARK: - Editing & Keypad Operations

    func selectLineForEditing(_ id: UUID) {
        Haptics.light()
        if editingLineID == id {
            editingLineID = nil
        } else {
            editingLineID = id
        }
    }

    /// Nyilakkal léptetés a szalag sorai között (Mac/hardveres billentyűzet).
    func moveSelection(by delta: Int) {
        let lines = activeSheet.lines
        guard !lines.isEmpty else { return }
        let current = editingLineID.flatMap { id in lines.firstIndex(where: { $0.id == id }) }
        let next: Int
        if let current { next = current + delta } else { next = delta < 0 ? lines.count - 1 : 0 }
        if next < 0 { return }
        if next >= lines.count { editingLineID = nil; return }
        Haptics.light()
        editingLineID = lines[next].id
    }

    /// Beillesztés: a vágólapról csak a számolható részt veszi át (szám, műveleti jel, zárójel).
    func pasteIntoFormula() {
        guard let raw = Pasteboard.read() else { return }
        let allowed = Set("0123456789.,+-*/()% ")
        let cleaned = raw
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .filter { allowed.contains($0) }
            .trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return }
        setCurrentFormula(currentFormula + cleaned)
    }

    /// A teljes aktuális sor törlése (⌘⌫).
    func clearFormulaOnly() {
        setCurrentFormula("")
    }

    func updateSheetTitle(_ title: String) {
        var sheet = activeSheet
        sheet.title = title.isEmpty ? l10n.tplBlank : title
        activeSheet = sheet
    }

    func updateSheetVAT(_ rate: Decimal) {
        Haptics.light()
        var sheet = activeSheet
        sheet.vatRate = max(0, rate)
        activeSheet = sheet
    }

    func updateSheetBaseCurrency(_ currency: CurrencyCode) {
        Haptics.light()
        var sheet = activeSheet
        sheet.baseCurrency = currency
        activeSheet = sheet
    }

    var currentLabelBinding: String {
        get {
            if let id = editingLineID, let line = activeSheet.lines.first(where: { $0.id == id }) {
                return line.label
            }
            return draftLabel
        }
        set {
            if let id = editingLineID, let idx = activeSheet.lines.firstIndex(where: { $0.id == id }) {
                var sheet = activeSheet
                sheet.lines[idx].label = newValue
                activeSheet = sheet
            } else {
                draftLabel = newValue
            }
        }
    }

    var currentFormula: String {
        if let id = editingLineID, let line = activeSheet.lines.first(where: { $0.id == id }) {
            return line.formula
        }
        return draftFormula
    }

    var currentDisplayFormula: String {
        DecimalEngine.displayFormula(currentFormula, lines: activeSheet.lines)
    }

    private func setCurrentFormula(_ newFormula: String, recordUndo: Bool = true) {
        if let id = editingLineID, let idx = activeSheet.lines.firstIndex(where: { $0.id == id }) {
            if recordUndo {
                undoStack.recordSnapshot(activeSheet.lines)
            }
            var sheet = activeSheet
            sheet.lines[idx].formula = newFormula
            activeSheet = sheet
        } else {
            draftFormula = newFormula
        }
    }

    func appendInput(_ token: String) {
        let isOp = ["+", "-", "*", "/"].contains(token)
        Haptics.light()
        var f = currentFormula

        if f.isEmpty && isOp && !activeSheet.lines.isEmpty && editingLineID == nil {
            f = "prev"
        }
        if isOp {
            f = "\(f) \(token) "
        } else {
            f += token
        }
        setCurrentFormula(f.trimmingCharacters(in: .whitespacesAndNewlines) + (isOp ? " " : ""))
    }

    func insertLineReference(_ lineID: UUID) {
        Haptics.light()
        let token = DecimalEngine.token(for: lineID)
        var f = currentFormula.trimmingCharacters(in: .whitespaces)
        if f.isEmpty {
            f = token
        } else if let last = f.last, "+-*/(".contains(last) {
            f = "\(f) \(token)"
        } else {
            f = "\(f) + \(token)"
        }
        setCurrentFormula(f)
    }

    /// Strip an existing outer `+ vat%` or `/ (1 + vat%)` wrapper so VAT buttons never double-stack on a row.
    private func unwrappedVATBase(_ expr: String) -> (base: String, state: SimpleVATState) {
        let s = expr.trimmingCharacters(in: .whitespaces)
        if s == "prev + vat%" { return ("", .added) }
        if s == "prev / (1 + vat%)" { return ("", .stripped) }
        if s.hasPrefix("("), s.hasSuffix(") + vat%") {
            let inner = String(s.dropFirst().dropLast(") + vat%".count))
            return (inner, .added)
        }
        if s.hasPrefix("("), s.hasSuffix(") / (1 + vat%)") {
            let inner = String(s.dropFirst().dropLast(") / (1 + vat%)".count))
            return (inner, .stripped)
        }
        return (s, .none)
    }

    func applyVATAdd() {
        let (base, state) = unwrappedVATBase(currentFormula)
        guard state != .added else { return } // Never apply +VAT twice
        Haptics.light()
        if state == .stripped {
            setCurrentFormula(base.isEmpty ? "prev" : base)
            return
        }
        let expr = base.isEmpty ? "prev + vat%" : "(\(base)) + vat%"
        setCurrentFormula(expr)
    }

    func applyVATNet() {
        let (base, state) = unwrappedVATBase(currentFormula)
        guard state != .stripped else { return } // Never apply -VAT twice
        Haptics.light()
        if state == .added {
            setCurrentFormula(base.isEmpty ? "prev" : base)
            return
        }
        let expr = base.isEmpty ? "prev / (1 + vat%)" : "(\(base)) / (1 + vat%)"
        setCurrentFormula(expr)
    }

    func applyVATAmountOnly() {
        Haptics.light()
        let base = currentFormula.trimmingCharacters(in: .whitespaces)
        let target = base.isEmpty ? "prev" : "(\(base))"
        setCurrentFormula("\(target) - (\(target) / (1 + vat%))")
    }

    func applyQuickDivide(_ divisor: Int) {
        Haptics.light()
        let base = currentFormula.trimmingCharacters(in: .whitespaces)
        let expr = base.isEmpty ? "prev / \(divisor)" : "(\(base)) / \(divisor)"
        setCurrentFormula(expr)
    }

    func backspace() {
        Haptics.light()
        var f = currentFormula.trimmingCharacters(in: .whitespaces)
        guard !f.isEmpty else { return }

        // If ending with a @{UUID} token, remove the whole token cleanly
        if f.hasSuffix("}"), let start = f.range(of: "@{", options: .backwards) {
            f.removeSubrange(start.lowerBound..<f.endIndex)
        } else {
            f.removeLast()
        }
        setCurrentFormula(f.trimmingCharacters(in: .whitespaces))
    }

    func clearCurrent() {
        Haptics.medium()
        if !currentFormula.isEmpty {
            setCurrentFormula("")
        } else if editingLineID != nil {
            editingLineID = nil
        }
    }

    func commitCurrentLine() {
        Haptics.medium()
        if editingLineID != nil {
            editingLineID = nil
            return
        }
        let trimmed = draftFormula.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        undoStack.recordSnapshot(activeSheet.lines)
        var sheet = activeSheet
        let format = draftFormat ?? .currency(sheet.baseCurrency)
        let newLine = TapeLine(label: draftLabel.trimmingCharacters(in: .whitespaces), formula: trimmed, format: format)
        let idx = DecimalEngine.insertionIndexForNewItem(in: sheet.lines, newLine: newLine)
        sheet.lines.insert(newLine, at: idx)
        activeSheet = sheet

        draftLabel = ""
        draftFormula = ""
        draftFormat = nil
    }

    /// Gyors lista: „liszt 12x450” → új sor címkével és képlettel. true, ha sikerült.
    @discardableResult
    func quickAdd(_ text: String) -> Bool {
        guard let parsed = QuickEntry.parse(text) else { return false }
        Haptics.medium()
        undoStack.recordSnapshot(activeSheet.lines)
        var sheet = activeSheet
        let newLine = TapeLine(label: parsed.label, formula: parsed.formula, format: .currency(sheet.baseCurrency))
        // Ha a lapon van összesítő (`sum`) sor (akár ÁFA/Bruttó/Fejenként sorokkal utána, mint Számla vagy Közös utazás),
        // az új tétel az első `sum` sor ELÉ kerül, így minden összesítés automatikusan frissül.
        let idx = DecimalEngine.insertionIndexForNewItem(in: sheet.lines, newLine: newLine)
        sheet.lines.insert(newLine, at: idx)
        activeSheet = sheet
        editingLineID = nil
        return true
    }

    /// A lap összes sorának élő végösszege az alapdevizában (gyors lista lábléc).
    var sheetRunningTotal: Decimal? {
        let sheet = activeSheet
        let leaves = sheet.lines.filter { DecimalEngine.isStandaloneItem($0) && $0.format.currencyCode != nil }
        guard !leaves.isEmpty else { return nil }
        var probe = sheet
        probe.lines = leaves
        probe.lines.append(TapeLine(formula: "sum", format: .currency(sheet.baseCurrency)))
        return DecimalEngine.evaluate(sheet: probe, rates: rateTable).last?.roundedValue
    }

    var quickListMode = false

    func deleteLine(_ id: UUID) {
        Haptics.medium()
        undoStack.recordSnapshot(activeSheet.lines)
        var sheet = activeSheet
        sheet.lines.removeAll(where: { $0.id == id })
        if editingLineID == id { editingLineID = nil }
        activeSheet = sheet
    }

    func performUndo() {
        guard let prev = undoStack.undo(current: activeSheet.lines) else { return }
        Haptics.light()
        var sheet = activeSheet
        sheet.lines = prev
        editingLineID = nil
        activeSheet = sheet
    }

    func performRedo() {
        guard let next = undoStack.redo(current: activeSheet.lines) else { return }
        Haptics.light()
        var sheet = activeSheet
        sheet.lines = next
        editingLineID = nil
        activeSheet = sheet
    }

    // MARK: - Templates & Sheets Management

    func createSheet(from template: SheetTemplate) {
        Haptics.success()
        let vat = template.suggestedVAT(currency: activeSheet.baseCurrency, fallback: defaultVAT)
        let newSheet = template.makeSheet(
            currency: activeSheet.baseCurrency,
            vatRate: vat,
            language: language
        )
        sheets.insert(newSheet, at: 0)
        activeSheetID = newSheet.id
        editingLineID = nil
        draftLabel = ""
        draftFormula = ""
        undoStack.reset()
        persistAndSync()
        mode = .calculator
    }

    func openSheet(_ id: UUID) {
        Haptics.light()
        activeSheetID = id
        editingLineID = nil
        draftLabel = ""
        draftFormula = ""
        undoStack.reset()
        mode = .calculator
    }

    func duplicateSheet(_ sheet: CalcSheet, newTitle: String) {
        Haptics.success()
        let copy = SheetRepository.duplicate(sheet, newTitle: newTitle.isEmpty ? "\(sheet.title) (\(l10n.duplicateDefaultSuffix))" : newTitle)
        sheets.insert(copy, at: 0)
        activeSheetID = copy.id
        editingLineID = nil
        undoStack.reset()
        persistAndSync()
        mode = .calculator
        showToast(copy.title)
    }

    func togglePin(_ id: UUID) {
        guard let idx = sheets.firstIndex(where: { $0.id == id }) else { return }
        Haptics.light()
        sheets[idx].isPinned.toggle()
        sheets[idx].updatedAt = Date()
        persistAndSync()
    }

    func deleteSheet(_ id: UUID) {
        guard sheets.count > 1 else { return }
        Haptics.medium()
        deletedSheetIDs[id] = Date()
        sheets.removeAll(where: { $0.id == id })
        if activeSheetID == id {
            activeSheetID = sheets.first!.id
            editingLineID = nil
            undoStack.reset()
        }
        persistAndSync()
    }

    // MARK: - FX Operations (ECB Reference + Manual Rate & Fee)

    private func dec(_ s: String) -> Decimal? {
        Decimal(string: s.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }

    var fxAmount: Decimal { dec(fxAmountString) ?? 0 }

    /// Revolut-díjak a jelenlegi összegre (csak Revolut módban értelmes).
    var revolutFees: RevolutFeeBreakdown {
        let amountHUF = fxAmount * rateTable.rate(from: fxFrom, to: .HUF)
        return RevolutEstimator.fees(
            plan: revolutPlan,
            amount: fxAmount,
            amountInHUF: amountHUF,
            usedThisMonthHUF: dec(revolutUsedString) ?? 0
        )
    }

    var fxQuote: FXQuote {
        let amount = fxAmount
        switch fxProvider {
        case .ecb:
            return FXEngine.calculate(amount: amount, from: fxFrom, to: fxTo, rateTable: rateTable)
        case .revolut:
            let model = revolutFees
            if let live = revolutLiveForPair {
                // élő Revolut-árfolyam; Standardnál a Revolut saját díját használjuk, a havi limitet mi számoljuk
                var fee = model.total
                if revolutPlan == .standard, let liveFee = live.planFees["STANDARD"] {
                    // A Revolut díja már tartalmazza a limit feletti részt — de 0 Ft havi előzménnyel számolva.
                    // Kivesszük belőle a „nulláról induló” limitdíjat, és a felhasználó valós havi forgalmával tesszük vissza.
                    let amountHUF = fxAmount * rateTable.rate(from: fxFrom, to: .HUF)
                    let fromZero = RevolutEstimator.fees(plan: .standard, amount: fxAmount, amountInHUF: amountHUF, usedThisMonthHUF: 0)
                    fee = max(0, liveFee - fromZero.overLimitFee) + model.overLimitFee
                }
                let f = DateFormatter()
                f.dateFormat = "MM.dd HH:mm"
                return FXEngine.calculate(amount: amount, from: fxFrom, to: fxTo, rateTable: rateTable,
                                          manualRate: live.rate, feeMode: fee > 0 ? .fixed(fee) : .none,
                                          sourceOverride: .revolutLive, rateDateOverride: f.string(from: live.fetchedAt))
            }
            let fee = model.total
            return FXEngine.calculate(amount: amount, from: fxFrom, to: fxTo, rateTable: rateTable,
                                      feeMode: fee > 0 ? .fixed(fee) : .none)
        case .bank:
            return FXEngine.calculate(amount: amount, from: fxFrom, to: fxTo, rateTable: rateTable,
                                      feeMode: .percent(dec(bankFeeString) ?? 0))
        case .manual:
            let manual = dec(fxManualRateString)
            return FXEngine.calculate(amount: amount, from: fxFrom, to: fxTo, rateTable: rateTable,
                                      manualRate: (manual ?? 0) > 0 ? manual : nil)
        }
    }

    var revolutLiveForPair: RevolutLiveQuote? {
        guard revolutLiveEnabled, let live = revolutLive, live.from == fxFrom, live.to == fxTo,
              Date().timeIntervalSince(live.fetchedAt) < 15 * 60 else { return nil }
        return live
    }

    /// Lekéri a Revolut élő árfolyamát; hiba esetén csendben az EKB-becslés marad.
    func refreshRevolutLive() async {
        guard revolutLiveEnabled, fxProvider == .revolut, fxFrom != fxTo else { return }
        let (from, to) = (fxFrom, fxTo)
        do {
            let q = try await RevolutLiveClient.fetch(from: from, to: to, amount: fxAmount, language: language)
            if from == fxFrom && to == fxTo {
                revolutLive = q
                revolutLiveFailed = false
            }
        } catch {
            if !(error is CancellationError) { revolutLiveFailed = true }
        }
    }

    func swapFXCurrencies() {
        Haptics.light()
        let tmp = fxFrom
        fxFrom = fxTo
        fxTo = tmp
        fxManualRateString = ""
        reloadFXChartImmediate()
    }

    func reloadFXChartImmediate() {
        fxChartSummary = FXChartSummary.fallback(
            from: fxFrom,
            to: fxTo,
            rateTable: rateTable,
            timeframe: fxTimeframe
        )
        Task { await fetchLiveFXChart() }
    }

    func selectFXTimeframe(_ tf: FXTimeframe) {
        Haptics.light()
        fxTimeframe = tf
        reloadFXChartImmediate()
    }

    func fetchLiveFXChart() async {
        isLoadingChart = true
        defer { isLoadingChart = false }
        let pairFrom = fxFrom
        let pairTo = fxTo
        let tf = fxTimeframe
        do {
            let live = try await ECBReferenceClient.fetchHistory(from: pairFrom, to: pairTo, timeframe: tf)
            if fxFrom == pairFrom && fxTo == pairTo && fxTimeframe == tf {
                fxChartSummary = live
            }
        } catch {
            // Keep deterministic fallback cleanly when offline
        }
    }

    /// silent: induláskori háttérfrissítés — nincs haptika/toast, offline esetén csendben marad a gyorsítótár.
    func refreshECBRates(silent: Bool = false) async {
        isRefreshingRates = true
        defer { isRefreshingRates = false }
        do {
            let fresh = try await ECBReferenceClient.fetchLatest()
            rateTable = fresh
            if let data = try? JSONEncoder().encode(fresh) {
                UserDefaults.standard.set(data, forKey: Self.ratesCacheKey)
            }
            if !silent {
                Haptics.success()
                showToast("EKB \(fresh.publicationDate)")
            }
            if fxChartSummary.isPlaceholder {
                fxChartSummary = FXChartSummary.fallback(from: fxFrom, to: fxTo, rateTable: fresh, timeframe: fxTimeframe)
            }
            await fetchLiveFXChart()
        } catch {
            if !silent { showToast("Offline · EKB \(rateTable.publicationDate)") }
        }
    }

    func insertFrozenFXIntoTape() {
        let quote = fxQuote
        guard quote.sourceAmount > 0 else { return }
        Haptics.success()
        undoStack.recordSnapshot(activeSheet.lines)
        let line = FXEngine.makeFrozenTapeLine(from: quote)
        var sheet = activeSheet
        let idx = DecimalEngine.insertionIndexForNewItem(in: sheet.lines, newLine: line)
        sheet.lines.insert(line, at: idx)
        activeSheet = sheet
        editingLineID = nil
        mode = .calculator
        showToast(Formatting.formatCurrency(quote.netTargetAmount, currency: quote.targetCurrency, decimalSeparator: language == .hu ? "," : "."))
    }

    // MARK: - Clipboard & Toast

    func copyToClipboard(_ text: String) {
        Pasteboard.copy(text)
        Haptics.success()
        showToast("\(l10n.copied): \(text)")
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }
}

extension Decimal {
    var rounded0: Decimal { DecimalEngine.round(self, scale: 0) }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct SimpleLogItem: Codable, Identifiable, Hashable {
    var id = UUID()
    let expression: String
    let result: String
    var date = Date()
}
