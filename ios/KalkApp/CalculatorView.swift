import SwiftUI
import KalkCore

struct CalculatorView: View {
    @Bindable var vm: AppViewModel
    @State private var showVATPicker = false
    @State private var copyTick = 0
    @State private var commitTick = 0
    @State private var quickText = ""
    @State private var flashKey: String?
    @State private var showRename = false
    @State private var renameText = ""
    @State private var quickShake = 0
    @FocusState private var quickFocused: Bool

    var body: some View {
        let p = vm.palette
        let evaluated = vm.evaluatedLines

        VStack(spacing: 0) {
            // Sheet Title + Undo/Redo + Always-Visible Active VAT Pill
            HStack(spacing: 8) {
                // Lapváltó: a lap neve egy menü — legutóbbi lapok, új lap, átnevezés
                Menu {
                    let recent = vm.sheets.sorted { $0.updatedAt > $1.updatedAt }.prefix(8)
                    Section(vm.language == .hu ? "Lapok" : "Sheets") {
                        ForEach(Array(recent)) { sh in
                            Button {
                                vm.openSheet(sh.id)
                            } label: {
                                if sh.id == vm.activeSheetID {
                                    Label(sh.title.isEmpty ? "—" : sh.title, systemImage: "checkmark")
                                } else {
                                    Text(sh.title.isEmpty ? "—" : sh.title)
                                }
                            }
                        }
                    }
                    Divider()
                    Button { vm.createSheet(from: .blank) } label: {
                        Label(vm.language == .hu ? "Új üres lap" : "New blank sheet", systemImage: "plus")
                    }
                    Button {
                        renameText = vm.activeSheet.title
                        showRename = true
                    } label: {
                        Label(vm.language == .hu ? "Átnevezés…" : "Rename…", systemImage: "pencil")
                    }
                    Button {
                        vm.togglePin(vm.activeSheet.id)
                    } label: {
                        Label(
                            vm.activeSheet.isPinned
                                ? (vm.language == .hu ? "Kitűzés levétele" : "Unpin sheet")
                                : (vm.language == .hu ? "Lap kitűzése" : "Pin sheet"),
                            systemImage: vm.activeSheet.isPinned ? "pin.slash" : "pin"
                        )
                    }
                    Button { vm.mode = .sheets } label: {
                        Label(vm.language == .hu ? "Összes lap" : "All sheets", systemImage: "square.stack")
                    }
                    Divider()
                    let sheet = vm.activeSheet
                    let csv = CSVExportFile(
                        fileName: sheet.title.isEmpty ? "KALK" : sheet.title,
                        content: SheetExport.csv(sheet, evaluated: evaluated, language: vm.language)
                    )
                    let exportText = SheetExport.text(sheet, evaluated: evaluated, language: vm.language)
                    ShareLink(item: csv, preview: SharePreview("\(sheet.title).csv")) {
                        Label(vm.l10n.exportCSV, systemImage: "tablecells")
                    }
                    .disabled(evaluated.isEmpty)
                    ShareLink(item: exportText) {
                        Label(vm.language == .hu ? "Megosztás szövegként" : "Share as text", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        vm.copyToClipboard(exportText)
                    } label: {
                        Label(vm.l10n.exportText, systemImage: "doc.on.doc")
                    }
                    Divider()
                    Button { vm.performUndo() } label: {
                        Label(vm.l10n.undo, systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!vm.undoStack.canUndo)
                    Button { vm.performRedo() } label: {
                        Label(vm.l10n.redo, systemImage: "arrow.uturn.forward")
                    }
                    .disabled(!vm.undoStack.canRedo)
                } label: {
                    HStack(spacing: 5) {
                        Text(vm.activeSheet.title.isEmpty ? (vm.language == .hu ? "Névtelen lap" : "Untitled") : vm.activeSheet.title)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(p.ink)
                            .lineLimit(1)
                            .contentTransition(.opacity)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(p.inkMuted)
                    }
                    .animation(.snappy, value: vm.activeSheetID)
                }
                .menuIndicator(.hidden)
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                // AI beolvasás (fotó / utasítás)
                Button {
                    Haptics.light()
                    vm.showAIImport = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.accent)
                        .frame(width: 30, height: 26)
                        .background(p.accentSoft, in: Capsule())
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel(vm.language == .hu ? "AI beolvasás" : "AI import")

                // ÁFA-kulcs gyorsváltó
                VATQuickMenu(vm: vm, current: vm.activeSheet.vatRate, onPick: { vm.updateSheetVAT($0) },
                             onCustom: { showVATPicker = true }) {
                    let vatStr = Formatting.formatDecimal(
                        vm.activeSheet.vatRate,
                        scale: vm.activeSheet.vatRate == vm.activeSheet.vatRate.rounded0 ? 0 : 1,
                        decimalSeparator: vm.language == .hu ? "," : "."
                    )
                    Text("\(vm.l10n.vatLabel) \(vatStr)%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(p.accentSoft, in: Capsule())
                        .contentTransition(.numericText())
                        .animation(.snappy, value: vatStr)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            // Live Editable Tape
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        if evaluated.isEmpty {
                            KalkMark(top: p.inkMuted.opacity(0.6), bottom: p.accent, animated: true)
                                .frame(width: 64, height: 64)
                                .padding(.top, 28)
                                .transition(.scale.combined(with: .opacity))
                            Text(vm.l10n.emptyTapeHint)
                                .font(.system(size: 13))
                                .foregroundStyle(p.inkMuted)
                                .multilineTextAlignment(.center)
                                .padding(.vertical, 36)
                                .padding(.horizontal, 24)
                        } else {
                            ForEach(Array(evaluated.enumerated()), id: \.element.id) { idx, item in
                                tapeRowView(index: idx, item: item)
                                    .id(item.id)
                                    .transition(.asymmetric(
                                        insertion: .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.96, anchor: .bottom)),
                                        removal: .opacity.combined(with: .scale(scale: 0.9))
                                    ))
                            }
                        }
                    }
                    .animation(.spring(response: 0.42, dampingFraction: 0.8), value: evaluated.map(\.id))
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
                .onChange(of: evaluated.count) { _, _ in
                    if let last = evaluated.last {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            if vm.quickListMode {
                quickListPanel
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                Group {
                    // Active Line Display & Editor
                    activeStageView(evaluated: evaluated)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)

                    // Business-first Quick Bar (VAT + Row References + Secondary ÷2/÷3 Menu)
                    quickBarView(evaluated: evaluated)
                        .padding(.bottom, 8)

                    // Modern Floating Keypad
                    keypadView
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .kalkKeyboard(enabled: !vm.quickListMode) { handleHardwareKey($0) }
        .onChange(of: vm.quickListMode) { _, on in
            if on { quickFocused = true }
        }
        .alert(vm.language == .hu ? "Lap átnevezése" : "Rename sheet", isPresented: $showRename) {
            TextField(vm.language == .hu ? "Lap neve" : "Sheet name", text: $renameText)
            Button(vm.l10n.cancel, role: .cancel) {}
            Button(vm.language == .hu ? "Mentés" : "Save") { vm.updateSheetTitle(renameText) }
        }
        .sheet(isPresented: $showVATPicker) {
            VATPickerSheet(vm: vm)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    /// Gyors lista: egy sorban név + mennyiség × ár, Enterre rögzít, alul élő végösszeg.
    private var quickListPanel: some View {
        let p = vm.palette
        let sep = vm.language == .hu ? "," : "."
        let totalText = vm.sheetRunningTotal.map {
            Formatting.formatCurrency($0, currency: vm.activeSheet.baseCurrency, decimalSeparator: sep)
        } ?? "—"

        return VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(vm.l10n.total.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(p.inkMuted)
                Spacer()
                Text(totalText)
                    .font(.system(size: 40, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(p.ink)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: totalText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(p.accent)
                TextField(vm.l10n.quickListPlaceholder, text: $quickText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .medium, design: .monospaced))
                    .foregroundStyle(p.ink)
                    .focused($quickFocused)
                    .submitLabel(.next)
                    .autocorrectionDisabled()
                    .onSubmit { submitQuick() }
                Button {
                    vm.aiPrefillInstruction = quickText
                    quickText = ""
                    vm.showAIImport = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(p.accent)
                        .frame(width: 36, height: 32)
                        .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(KeyPressStyle(pressedScale: 0.88))
                .accessibilityLabel(vm.language == .hu ? "AI-val" : "With AI")
                Button { submitQuick() } label: {
                    Image(systemName: "return")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(p.accentInk)
                        .frame(width: 36, height: 32)
                        .background(p.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(KeyPressStyle(pressedScale: 0.88))
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .frame(height: 46)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(quickFocused ? p.accent : p.border, lineWidth: 1))
            .keyframeAnimator(initialValue: 0.0, trigger: quickShake) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(-8, duration: 0.05)
                    LinearKeyframe(8, duration: 0.07)
                    LinearKeyframe(-5, duration: 0.07)
                    LinearKeyframe(0, duration: 0.06)
                }
            }

            Text(quickShake > 0 && !quickText.isEmpty ? vm.l10n.quickListInvalid : vm.l10n.quickListHint)
                .font(.system(size: 11.5))
                .foregroundStyle(quickShake > 0 && !quickText.isEmpty ? p.danger : p.inkMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
        }
        .padding(14)
        .background(p.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onAppear { quickFocused = true }
    }

    private func submitQuick() {
        if vm.quickAdd(quickText) {
            quickText = ""
            quickShake = 0
        } else if !quickText.isEmpty {
            Haptics.medium()
            quickShake += 1
        }
        quickFocused = true
    }

    /// Fizikai billentyűzet: számok, műveletek, Enter = rögzít, Backspace, Esc = törlés.
    /// Teljes billentyűzetes vezérlés (Mac, iPad/iPhone + billentyűzet).
    /// Számok és műveletek · Enter/= rögzít · ⌫ törlés · ⌘⌫ sor törlése · Del/Esc mindent töröl
    /// ↑↓ sorok léptetése · ⌘C eredmény másolása · ⌘V beillesztés · ⌘Z / ⇧⌘Z vissza/újra
    private func handleHardwareKey(_ e: KalkKeyEvent) -> Bool {
        if vm.quickListMode { return false }

        if e.command {
            switch e.key {
            case .char("z"):
                if e.shift { vm.performRedo() } else { vm.performUndo() }
                return true
            case .char("c"):
                if let item = vm.activeEvaluatedDraft ?? vm.evaluatedLines.last {
                    copyTick += 1
                    vm.copyToClipboard(Formatting.formatLineValue(item, language: vm.language))
                }
                return true
            case .char("v"): vm.pasteIntoFormula(); return true
            case .char("e"):
                vm.copyToClipboard(SheetExport.text(vm.activeSheet, evaluated: vm.evaluatedLines, language: vm.language))
                return true
            case .backspace: flash("AC"); vm.clearFormulaOnly(); return true
            default: return false
            }
        }

        switch e.key {
        case .returnKey:
            flash("=")
            commitTick += 1
            vm.commitCurrentLine()
            return true
        case .backspace:
            flash("delete.left")
            vm.backspace()
            return true
        case .forwardDelete:
            flash("AC")
            vm.clearCurrent()
            return true
        case .escape:
            flash("AC")
            if vm.editingLineID != nil { vm.editingLineID = nil } else { vm.clearCurrent() }
            return true
        case .up:
            vm.moveSelection(by: -1)
            return true
        case .down:
            vm.moveSelection(by: 1)
            return true
        case .char(let ch):
            let decimal = vm.language == .hu ? "," : "."
            switch ch {
            case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
                flash(ch); vm.appendInput(ch)
            case "+": flash("+"); vm.appendInput("+")
            case "-": flash("−"); vm.appendInput("-")
            case "*", "x": flash("×"); vm.appendInput("*")
            case "/", ":": flash("÷"); vm.appendInput("/")
            case "%": flash("%"); vm.appendInput("%")
            case "(", ")": flash("( )"); vm.appendInput(ch)
            case ",", ".": flash(decimal); vm.appendInput(decimal)
            case "=":
                flash("=")
                commitTick += 1
                vm.commitCurrentLine()
            default:
                return false
            }
            return true
        }
    }

    /// A gépelt billentyűnek megfelelő képernyő-gomb röviden benyomódik.
    private func flash(_ id: String) {
        flashKey = id
        Task {
            try? await Task.sleep(for: .milliseconds(130))
            if flashKey == id { flashKey = nil }
        }
    }

    /// Szalagsor: név + képlet halkan balra, érték jobbra. Kiemelt eredmény = akcentus szín.
    private func tapeRowView(index: Int, item: EvaluatedLine) -> some View {
        let p = vm.palette
        let isEditing = vm.editingLineID == item.id
        let isHighlight = item.line.isHighlightedResult
        let displayExpr = DecimalEngine.displayFormula(item.line.formula, lines: vm.activeSheet.lines)
        let formattedVal = Formatting.formatLineValue(item, language: vm.language)
        let hasLabel = !item.line.label.isEmpty
        let isPlainNumber = displayExpr.allSatisfy { "0123456789., ".contains($0) }

        return HStack(alignment: .center, spacing: 10) {
            // szerkesztés-jelző sáv
            Capsule()
                .fill(isEditing ? p.accent : Color.clear)
                .frame(width: 3, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(hasLabel ? item.line.label : displayExpr)
                        .font(.system(size: 14, weight: hasLabel ? .semibold : .regular, design: hasLabel ? .default : .monospaced))
                        .foregroundStyle(hasLabel ? p.ink : p.inkSecondary)
                        .lineLimit(1)
                    if let stamp = item.line.fxStamp {
                        Text(stamp.source == .ecbReference ? "EKB" : stamp.source == .revolutLive ? "REV" : "FX")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.inkMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(p.surfaceElevated, in: Capsule())
                    }
                }
                if hasLabel && !isPlainNumber {
                    Text(displayExpr)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(p.inkMuted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            Text(formattedVal)
                .font(.system(size: isHighlight ? 20 : 16, weight: isHighlight ? .bold : .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(isHighlight ? p.accent : p.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(.snappy, value: formattedVal)

            if isEditing {
                Button {
                    vm.deleteLine(item.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(p.danger)
                        .frame(width: 26, height: 26)
                        .background(p.danger.opacity(0.12), in: Circle())
                }
                .buttonStyle(PressStyle(scale: 0.85))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.trailing, 12)
        .padding(.vertical, isHighlight ? 10 : 8)
        .background(isEditing ? p.surface : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .opacity((vm.editingLineID != nil && !isEditing && !isHighlight) ? 0.42 : 1.0)
        .animation(.easeOut(duration: 0.2), value: vm.editingLineID)
        .overlay(alignment: .top) {
            // az összesítő sor fölött vékony elválasztó, mint egy blokkon
            if isHighlight && index > 0 && !(vm.activeSheet.lines[safe: index - 1]?.isHighlightedResult ?? false) {
                Rectangle().fill(p.border).frame(height: 1).padding(.leading, 13)
            }
        }
        .contentShape(Rectangle())
        .animation(.snappy(duration: 0.22), value: isEditing)
        .onTapGesture {
            Haptics.light()
            vm.selectLineForEditing(item.id)
        }
    }

    /// Aktív sor: opcionális név, a képlet halkan, az eredmény NAGYBAN.
    private func activeStageView(evaluated: [EvaluatedLine]) -> some View {
        let p = vm.palette
        // gépelés/szerkesztés közben az aktuális sor; egyébként a lap fő (kiemelt) eredménye
        let mainResult = evaluated.last(where: { $0.line.isHighlightedResult && $0.roundedValue != nil }) ?? evaluated.last
        let activeItem = vm.activeEvaluatedDraft ?? mainResult
        let heroText = activeItem.map { Formatting.formatLineValue($0, language: vm.language) }
            ?? Formatting.formatCurrency(0, currency: vm.activeSheet.baseCurrency, decimalSeparator: vm.language == .hu ? "," : ".")
        let editing = vm.editingLineID != nil

        return VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 8) {
                if editing {
                    Text(vm.language == .hu ? "SZERKESZTÉS" : "EDITING")
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(p.accentInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(p.accent, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
                TextField(
                    vm.language == .hu ? "Sor neve (nem kötelező)" : "Row name (optional)",
                    text: Binding(
                        get: { vm.currentLabelBinding },
                        set: { vm.currentLabelBinding = $0 }
                    )
                )
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(p.ink)
                .textFieldStyle(.plain)

                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) { vm.quickListMode.toggle() }
                    quickFocused = vm.quickListMode
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: vm.quickListMode ? "keyboard" : "list.bullet.rectangle")
                            .font(.system(size: 11, weight: .semibold))
                        Text(vm.quickListMode ? (vm.language == .hu ? "Számok" : "Keypad") : (vm.language == .hu ? "Lista" : "List"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(vm.quickListMode ? p.accentInk : p.inkSecondary)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(vm.quickListMode ? p.accent : p.surfaceElevated, in: Capsule())
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel(vm.l10n.quickList)

                Button {
                    copyTick += 1
                    vm.copyToClipboard(heroText)
                } label: {
                    Image(systemName: copyTick > 0 ? "checkmark" : "square.on.square")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(copyTick > 0 ? p.positive : p.inkMuted)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: copyTick)
                        .frame(width: 26, height: 24)
                }
                .buttonStyle(PressStyle(scale: 0.85))
                .accessibilityLabel(vm.l10n.copy)
                .task(id: copyTick) {
                    guard copyTick > 0 else { return }
                    try? await Task.sleep(for: .seconds(1.4))
                    withAnimation { copyTick = 0 }
                }
            }

            Text(vm.currentDisplayFormula.isEmpty ? " " : vm.currentDisplayFormula)
                .font(.system(size: 16, design: .monospaced))
                .foregroundStyle(p.inkSecondary)
                .lineLimit(1)
                .truncationMode(.head)
                .contentTransition(.interpolate)
                .animation(.snappy(duration: 0.18), value: vm.currentDisplayFormula)

            Button {
                copyTick += 1
                vm.copyToClipboard(heroText)
            } label: {
                Text(heroText)
                    .font(.system(size: 46, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(p.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3, dampingFraction: 0.82), value: heroText)
                    .keyframeAnimator(initialValue: 1.0, trigger: commitTick) { view, scale in
                        view.scaleEffect(scale, anchor: .trailing)
                    } keyframes: { _ in
                        SpringKeyframe(1.07, duration: 0.12)
                        SpringKeyframe(1.0, duration: 0.35, spring: .bouncy)
                    }
            }
            .buttonStyle(PressStyle(scale: 0.98))
        }
        .padding(.horizontal, 6)
        .padding(.top, 10)
        .overlay(alignment: .top) {
            Rectangle().fill(p.border).frame(height: 1)
        }
        .animation(.snappy, value: editing)
    }

    /// Gyorssáv: +ÁFA, Nettó, aztán a sorokra hivatkozás; minden más a ⋯ alatt.
    private func quickBarView(evaluated: [EvaluatedLine]) -> some View {
        let p = vm.palette
        let refCandidates: [TapeLine] = {
            if let editID = vm.editingLineID, let idx = vm.activeSheet.lines.firstIndex(where: { $0.id == editID }) {
                return Array(vm.activeSheet.lines.prefix(idx))
            }
            return vm.activeSheet.lines
        }()

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                quickChip(vm.l10n.vatAdd, accent: true) { vm.applyVATAdd() }
                quickChip(vm.language == .hu ? "Nettó" : "Net", accent: true) { vm.applyVATNet() }
                Menu {
                    Button(vm.l10n.vatAmount) { vm.applyVATAmountOnly() }
                    Divider()
                    Button("÷ 2") { vm.applyQuickDivide(2) }
                    Button("÷ 3") { vm.applyQuickDivide(3) }
                    Button("÷ 4") { vm.applyQuickDivide(4) }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.inkSecondary)
                        .frame(width: 30, height: 30)
                        .background(p.surface, in: Circle())
                }
                .menuIndicator(.hidden)

                let named = refCandidates.filter { !$0.label.isEmpty }
                if !named.isEmpty {
                    Rectangle().fill(p.border).frame(width: 1, height: 18).padding(.horizontal, 2)
                    ForEach(named) { line in
                        quickChip(line.label, accent: false) {
                            vm.insertLineReference(line.id)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func quickChip(_ title: String, accent: Bool, action: @escaping () -> Void) -> some View {
        let p = vm.palette
        return Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(accent ? p.accent : p.inkSecondary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(accent ? p.accentSoft : p.surface, in: Capsule())
        }
        .buttonStyle(PressStyle(scale: 0.92))
    }

    private var keypadView: some View {
        let rows: [[KeySpec]] = [
            [.fn(vm.currentFormula.isEmpty ? "AC" : "C", { vm.clearCurrent() }),
             .icon("delete.left", { vm.backspace() }),
             .fn("%", { vm.appendInput("%") }),
             .op("÷", { vm.appendInput("/") })],

            [.num("7"), .num("8"), .num("9"), .op("×", { vm.appendInput("*") })],
            [.num("4"), .num("5"), .num("6"), .op("−", { vm.appendInput("-") })],
            [.num("1"), .num("2"), .num("3"), .op("+", { vm.appendInput("+") })],

            [.fn("( )", { vm.appendInput("(") }),
             .num("0"),
             .num(vm.language == .hu ? "," : "."),
             .eq("=", { commitTick += 1; Haptics.medium(); vm.commitCurrentLine() })],
        ]

        return VStack(spacing: 9) {
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(spacing: 9) {
                    ForEach(0..<rows[r].count, id: \.self) { c in
                        keyButton(rows[r][c])
                    }
                }
            }
        }
    }

    private enum KeySpec {
        case num(String)
        case fn(String, () -> Void)
        case icon(String, () -> Void)
        case op(String, () -> Void)
        case eq(String, () -> Void)
    }

    private func keyButton(_ spec: KeySpec) -> some View {
        let id: String = {
            switch spec {
            case .num(let s): return s
            case .fn(let s, _): return s == "C" ? "AC" : s
            case .icon(let n, _): return n
            case .op(let s, _): return s
            case .eq: return "="
            }
        }()
        let lit = flashKey == id
        return keyButtonContent(spec)
            .buttonStyle(KeyPressStyle())
            .scaleEffect(lit ? 0.92 : 1)
            .brightness(lit ? 0.08 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.5), value: lit)
    }

    @ViewBuilder
    private func keyButtonContent(_ spec: KeySpec) -> some View {
        let p = vm.palette
        let h: CGFloat = 50
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        switch spec {
        case .num(let s):
            Button { vm.appendInput(s) } label: {
                Text(s)
                    .font(.system(size: 26, weight: .medium, design: .rounded))
                    .foregroundStyle(p.ink)
                    .frame(maxWidth: .infinity).frame(height: h)
                    .background(p.key, in: shape)
            }
        case .fn(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 21, weight: .medium, design: .rounded))
                    .foregroundStyle(p.ink.opacity(0.75))
                    .frame(maxWidth: .infinity).frame(height: h)
                    .background(p.keyFn, in: shape)
            }
        case .icon(let name, let act):
            Button(action: act) {
                Image(systemName: name)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(p.inkSecondary)
                    .frame(maxWidth: .infinity).frame(height: h)
                    .background(p.keyFn, in: shape)
            }
        case .op(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(p.accent)
                    .frame(maxWidth: .infinity).frame(height: h)
                    .background(p.accentSoft, in: shape)
            }
        case .eq(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(p.accentInk)
                    .frame(maxWidth: .infinity).frame(height: h)
                    .background(p.accent, in: shape)
                    .shadow(color: p.accent.opacity(0.35), radius: 10, y: 4)
            }
        }
    }
}

/// Quick sheet to pick an EU country VAT preset or enter any manual VAT rate.
private struct VATPickerSheet: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var manualText: String = ""

    var body: some View {
        let p = vm.palette
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Manual VAT override
                    HStack {
                        TextField("pl. 27", text: $manualText)
                            .decimalKeyboard()
                            .font(.system(size: 16, weight: .semibold, design: .monospaced))
                            .padding(10)
                            .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
                        Button(vm.l10n.done) {
                            if let val = Decimal(string: manualText.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX")) {
                                vm.updateSheetVAT(val)
                                dismiss()
                            }
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(p.accentInk)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(p.accent, in: RoundedRectangle(cornerRadius: 10))
                    }

                    ForEach(VATCountryPreset.europePresets) { preset in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(vm.language == .hu ? preset.countryNameHU : preset.countryNameEN)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.inkSecondary)

                            HStack(spacing: 8) {
                                ForEach(preset.rates, id: \.self) { rate in
                                    let isSelected = vm.activeSheet.vatRate == rate
                                    Button {
                                        vm.updateSheetVAT(rate)
                                        dismiss()
                                    } label: {
                                        Text("\(Formatting.formatDecimal(rate, scale: 1, decimalSeparator: vm.language == .hu ? "," : "."))%")
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(isSelected ? p.accentInk : p.ink)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(isSelected ? p.accent : p.surfaceElevated, in: Capsule())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(p.background)
            .navigationTitle(vm.l10n.vatSection)
            .inlineNavigationTitle()
            .onAppear {
                manualText = Formatting.formatDecimal(vm.activeSheet.vatRate, scale: 1, decimalSeparator: vm.language == .hu ? "," : ".")
            }
        }
    }
}
