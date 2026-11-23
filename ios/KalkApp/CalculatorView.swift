import SwiftUI
import KalkCore

struct CalculatorView: View {
    @Bindable var vm: AppViewModel
    @State private var showVATPicker = false
    @State private var copyTick = 0
    @State private var commitTick = 0
    @State private var quickText = ""
    @State private var flashKey: String?
    @State private var quickShake = 0
    @FocusState private var quickFocused: Bool
    @FocusState private var padFocused: Bool

    var body: some View {
        let p = vm.palette
        let evaluated = vm.evaluatedLines

        VStack(spacing: 0) {
            // Sheet Title + Undo/Redo + Always-Visible Active VAT Pill
            HStack(spacing: 8) {
                TextField(
                    vm.l10n.tplBlank,
                    text: Binding(
                        get: { vm.activeSheet.title },
                        set: { vm.updateSheetTitle($0) }
                    )
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.ink)

                Spacer(minLength: 4)

                // Undo / Redo
                HStack(spacing: 4) {
                    Button { vm.performUndo() } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 28, height: 26)
                    }
                    .disabled(!vm.undoStack.canUndo)
                    .opacity(vm.undoStack.canUndo ? 1 : 0.3)

                    Button { vm.performRedo() } label: {
                        Image(systemName: "arrow.uturn.forward")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 28, height: 26)
                    }
                    .disabled(!vm.undoStack.canRedo)
                    .opacity(vm.undoStack.canRedo ? 1 : 0.3)
                }
                .foregroundStyle(p.inkSecondary)

                ExportMenu(vm: vm)

                // Gyors lista mód kapcsoló
                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) { vm.quickListMode.toggle() }
                    quickFocused = vm.quickListMode
                } label: {
                    Image(systemName: vm.quickListMode ? "keyboard" : "list.bullet.rectangle")
                        .font(.system(size: 12, weight: .semibold))
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(vm.quickListMode ? p.accentInk : p.inkSecondary)
                        .frame(width: 30, height: 26)
                        .background(vm.quickListMode ? p.accent : p.surfaceElevated, in: Capsule())
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel(vm.l10n.quickList)

                // Always-visible active VAT rate pill
                Button {
                    Haptics.light()
                    showVATPicker = true
                } label: {
                    let vatStr = Formatting.formatDecimal(
                        vm.activeSheet.vatRate,
                        scale: 1,
                        decimalSeparator: vm.language == .hu ? "," : "."
                    )
                    Text("\(vm.l10n.vatLabel) \(vatStr)%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(p.accentSoft, in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            // Live Editable Tape
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 4) {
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
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)

                    // Business-first Quick Bar (VAT + Row References + Secondary ÷2/÷3 Menu)
                    quickBarView(evaluated: evaluated)
                        .padding(.bottom, 8)

                    // Modern Floating Keypad
                    keypadView
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .focusable()
        .focused($padFocused)
        .focusEffectDisabled()
        .onAppear { if !vm.quickListMode { padFocused = true } }
        .onChange(of: vm.quickListMode) { _, on in
            if on { quickFocused = true } else { padFocused = true }
        }
        .onKeyPress(phases: .down) { press in
            handleHardwareKey(press)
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
                    .font(.system(size: 16, weight: .medium, design: .monospaced))
                    .foregroundStyle(p.ink)
                    .focused($quickFocused)
                    .submitLabel(.next)
                    .autocorrectionDisabled()
                    .onSubmit { submitQuick() }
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
    private func handleHardwareKey(_ press: KeyPress) -> KeyPress.Result {
        if vm.quickListMode { return .ignored }
        let mods = press.modifiers
        let ch = press.characters.lowercased()

        if mods.contains(.command) {
            switch (ch, mods.contains(.shift)) {
            case ("z", false): vm.performUndo(); return .handled
            case ("z", true): vm.performRedo(); return .handled
            case ("c", _):
                let evaluated = vm.evaluatedLines
                if let item = vm.activeEvaluatedDraft ?? evaluated.last {
                    copyTick += 1
                    vm.copyToClipboard(Formatting.formatLineValue(item, language: vm.language))
                }
                return .handled
            case ("v", _): vm.pasteIntoFormula(); return .handled
            default: break
            }
            if press.key == .delete { flash("AC"); vm.clearFormulaOnly(); return .handled }
            if ch == "e" {
                vm.copyToClipboard(SheetExport.text(vm.activeSheet, evaluated: vm.evaluatedLines, language: vm.language))
                return .handled
            }
            return .ignored
        }

        switch press.key {
        case .return:
            flash("=")
            commitTick += 1
            vm.commitCurrentLine()
            return .handled
        case .delete:
            flash("delete.left")
            vm.backspace()
            return .handled
        case .deleteForward, .escape:
            flash("AC")
            if press.key == .escape, vm.editingLineID != nil {
                vm.editingLineID = nil
            } else {
                vm.clearCurrent()
            }
            return .handled
        case .upArrow:
            vm.moveSelection(by: -1)
            return .handled
        case .downArrow:
            vm.moveSelection(by: 1)
            return .handled
        default:
            break
        }
        guard mods.subtracting([.shift, .numericPad]).isEmpty else { return .ignored }
        let decimal = vm.language == .hu ? "," : "."
        switch ch {
        case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
            flash(ch); vm.appendInput(ch)
        case "+": flash("+"); vm.appendInput("+")
        case "-": flash("−"); vm.appendInput("-")
        case "*", "x": flash("×"); vm.appendInput("*")
        case "/", ":": flash("÷"); vm.appendInput("/")
        case "%": flash("%"); vm.appendInput("%")
        case "(", ")": flash("()"); vm.appendInput(ch)
        case ",", ".": flash(decimal); vm.appendInput(decimal)
        case "=":
            flash("=")
            commitTick += 1
            vm.commitCurrentLine()
        default:
            return .ignored
        }
        return .handled
    }

    /// A gépelt billentyűnek megfelelő képernyő-gomb röviden benyomódik.
    private func flash(_ id: String) {
        flashKey = id
        Task {
            try? await Task.sleep(for: .milliseconds(130))
            if flashKey == id { flashKey = nil }
        }
    }

    private func tapeRowView(index: Int, item: EvaluatedLine) -> some View {
        let p = vm.palette
        let isEditing = vm.editingLineID == item.id
        let isHighlight = item.line.isHighlightedResult
        let displayExpr = DecimalEngine.displayFormula(item.line.formula, lines: vm.activeSheet.lines)
        let formattedVal = Formatting.formatLineValue(item, language: vm.language)

        return HStack(spacing: 10) {
            Text(String(format: "%02d", index + 1))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(p.inkMuted)
                .frame(width: 18, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if !item.line.label.isEmpty {
                        Text(item.line.label)
                            .font(.system(size: 12, weight: isHighlight ? .bold : .semibold))
                            .foregroundStyle(isHighlight ? p.positive : p.accent)
                            .lineLimit(1)
                    }
                    if let stamp = item.line.fxStamp {
                        Text("\(stamp.source == .ecbReference ? "EKB" : "FX") \(stamp.rateDate)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.inkMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(p.surfaceElevated, in: Capsule())
                    }
                }
                Text(displayExpr.isEmpty ? "0" : displayExpr)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(p.inkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(formattedVal)
                .font(.system(size: isHighlight ? 19 : 15, weight: isHighlight ? .bold : .semibold, design: .monospaced))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: formattedVal)
                .foregroundStyle(isHighlight ? p.positive : p.ink)
                .lineLimit(1)

            if isEditing {
                Button {
                    vm.deleteLine(item.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(p.inkSecondary)
                        .frame(width: 22, height: 22)
                        .background(p.surfaceElevated, in: Circle())
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            isEditing ? p.accentSoft : (isHighlight ? p.positiveSoft : Color.clear),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isEditing ? p.accent : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .animation(.snappy(duration: 0.22), value: isEditing)
        .onTapGesture {
            Haptics.light()
            vm.selectLineForEditing(item.id)
        }
    }

    private func activeStageView(evaluated: [EvaluatedLine]) -> some View {
        let p = vm.palette
        let activeItem = vm.activeEvaluatedDraft ?? evaluated.last
        let heroText = activeItem.map { Formatting.formatLineValue($0, language: vm.language) }
            ?? Formatting.formatCurrency(0, currency: vm.activeSheet.baseCurrency, decimalSeparator: vm.language == .hu ? "," : ".")

        let badgeText: String = {
            if let id = vm.editingLineID, let idx = vm.activeSheet.lines.firstIndex(where: { $0.id == id }) {
                return String(format: "EDIT %02d", idx + 1)
            }
            return String(format: "%02d", vm.activeSheet.lines.count + 1)
        }()

        return VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(badgeText)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                TextField(
                    vm.l10n.labelPlaceholder,
                    text: Binding(
                        get: { vm.currentLabelBinding },
                        set: { vm.currentLabelBinding = $0 }
                    )
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(p.ink)

                Button {
                    copyTick += 1
                    vm.copyToClipboard(heroText)
                } label: {
                    Image(systemName: copyTick > 0 ? "checkmark" : "square.on.square")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(copyTick > 0 ? p.positive : p.inkSecondary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: copyTick)
                        .frame(width: 28, height: 22)
                        .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel(vm.l10n.copy)
                .task(id: copyTick) {
                    guard copyTick > 0 else { return }
                    try? await Task.sleep(for: .seconds(1.4))
                    withAnimation { copyTick = 0 }
                }
            }

            HStack {
                Spacer()
                Text(vm.currentDisplayFormula.isEmpty ? "0" : vm.currentDisplayFormula)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(p.inkSecondary)
                    .lineLimit(1)
                    .contentTransition(.interpolate)
                    .animation(.snappy(duration: 0.18), value: vm.currentDisplayFormula)
            }

            HStack(alignment: .firstTextBaseline) {
                Spacer()
                Button {
                    copyTick += 1
                    vm.copyToClipboard(heroText)
                } label: {
                    Text(heroText)
                        .font(.system(size: 44, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(p.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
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
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(p.border, lineWidth: 1)
        )
    }

    private func quickBarView(evaluated: [EvaluatedLine]) -> some View {
        let p = vm.palette
        // Only show rows above the edited row as referenceable chips
        let refCandidates: [TapeLine] = {
            if let editID = vm.editingLineID, let idx = vm.activeSheet.lines.firstIndex(where: { $0.id == editID }) {
                return Array(vm.activeSheet.lines.prefix(idx))
            }
            return vm.activeSheet.lines
        }()

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                // Business VAT controls first
                quickChip(vm.l10n.vatAdd, accent: false) { vm.applyVATAdd() }
                quickChip(vm.l10n.vatNet, accent: false) { vm.applyVATNet() }
                quickChip(vm.l10n.vatAmount, accent: false) { vm.applyVATAmountOnly() }

                // Secondary split menu (÷2, ÷3)
                Menu {
                    Button("÷ 2") { vm.applyQuickDivide(2) }
                    Button("÷ 3") { vm.applyQuickDivide(3) }
                    Button("÷ 4") { vm.applyQuickDivide(4) }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.inkSecondary)
                        .frame(width: 30, height: 28)
                        .background(p.surface, in: Capsule())
                        .overlay(Capsule().stroke(p.border, lineWidth: 1))
                }

                // Tappable UUID-safe row reference chips
                ForEach(refCandidates.filter { !$0.label.isEmpty }) { line in
                    quickChip(line.label, accent: true) {
                        vm.insertLineReference(line.id)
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
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(accent ? p.accent : p.inkSecondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(accent ? p.accentSoft : p.surface, in: Capsule())
                .overlay(
                    Capsule().stroke(accent ? Color.clear : p.border, lineWidth: 1)
                )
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

            [.fn("()", { vm.appendInput("(") }),
             .num("0"),
             .num(vm.language == .hu ? "," : "."),
             .eq("=", { commitTick += 1; Haptics.medium(); vm.commitCurrentLine() })],
        ]

        return VStack(spacing: 8) {
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(spacing: 8) {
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
        switch spec {
        case .num(let s):
            Button { vm.appendInput(s) } label: {
                Text(s)
                    .font(.system(size: 21, weight: .medium, design: .monospaced))
                    .foregroundStyle(p.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(p.key, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(p.border, lineWidth: 1))
            }
        case .fn(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(p.keyFn, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(p.border, lineWidth: 1))
            }
        case .icon(let name, let act):
            Button(action: act) {
                Image(systemName: name)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(p.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(p.keyFn, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(p.border, lineWidth: 1))
            }
        case .op(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 23, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        case .eq(let s, let act):
            Button(action: act) {
                Text(s)
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.accentInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(p.accent, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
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
