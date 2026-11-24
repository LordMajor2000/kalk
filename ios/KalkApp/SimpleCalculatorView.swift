import SwiftUI
import KalkCore

/// A „kurva egyszerű” oldal: óriási szám, nagy gombok, semmi más.
struct SimpleCalculatorView: View {
    @Bindable var vm: AppViewModel
    @State private var flashKey: String?
    @State private var popTick = 0
    @State private var copyTick = 0
    @State private var editingVAT = false
    @State private var vatDraft = ""
    @FocusState private var vatFocused: Bool
    @State private var historyOpen = false
    @State private var pullOffset: CGFloat = 0

    /// 0.0 = párás / rejtett, 1.0 = kristálytiszta nyitott előzmény
    private var revealProgress: CGFloat {
        if historyOpen {
            return min(1, max(0, 1 + pullOffset / 95))
        } else {
            return min(1, max(0, pullOffset / 95))
        }
    }

    private var decimalSymbol: String { vm.language == .hu ? "," : "." }

    /// Szám formázása: ezres tagolás, max. 10 tizedes, levágott nullák.
    private func pretty(_ d: Decimal) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "\u{202F}"
        f.decimalSeparator = decimalSymbol
        f.maximumFractionDigits = 10
        f.minimumFractionDigits = 0
        return f.string(from: NSDecimalNumber(decimal: d)) ?? "0"
    }

    private var bigText: String {
        if let r = vm.simpleResult { return pretty(r) }
        return vm.simpleExpr.isEmpty ? "0" : "…"
    }

    private var exprText: String {
        if vm.simpleJustEvaluated { return "" }
        let e = DecimalEngine.prettifyOperators(vm.simpleExpr).replacingOccurrences(of: ".", with: decimalSymbol)
        return e
    }

    var body: some View {
        let p = vm.palette
        GeometryReader { geo in
            let spacing: CGFloat = 12
            let keyW = min((geo.size.width - 32 - spacing * 3) / 4, 96)
            let keyH = min(keyW * 0.86, (geo.size.height * 0.62 - spacing * 4) / 5)

            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    // Párás előzmény-ablak: nyugalmi állapotban lágy köd mögött, húzásra/koppintásra kitisztul
                    mistyHistoryPeek(p)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Kijelző
                VStack(alignment: .trailing, spacing: 6) {
                    Text(exprText.isEmpty ? " " : exprText)
                        .font(.system(size: 24, weight: .medium, design: .monospaced))
                        .foregroundStyle(p.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .multilineTextAlignment(.trailing)
                        .animation(.snappy(duration: 0.15), value: exprText)
                    Button {
                        copyTick += 1
                        vm.copyToClipboard(bigText)
                    } label: {
                        Text(bigText)
                            .font(.system(size: 96, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(p.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.28)
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.3, dampingFraction: 0.82), value: bigText)
                            .keyframeAnimator(initialValue: 1.0, trigger: popTick) { v, s in
                                v.scaleEffect(s, anchor: .trailing)
                            } keyframes: { _ in
                                SpringKeyframe(1.08, duration: 0.12)
                                SpringKeyframe(1.0, duration: 0.4, spring: .bouncy)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(bigText)

                    HStack(spacing: 8) {
                        // ÁFA: előre megadott kulccsal, irányonként egyszer nyomható
                        if !editingVAT {
                            smallAction("plus", vm.language == .hu ? "ÁFA" : "VAT", active: vm.simpleVATState == .added) {
                                vm.simpleApplyVAT(add: true)
                            }
                            .disabled(vm.simpleResult == nil || vm.simpleVATState == .added)
                            .opacity(vm.simpleResult == nil ? 0.35 : 1)

                            smallAction("minus", vm.language == .hu ? "ÁFA" : "VAT", active: vm.simpleVATState == .stripped) {
                                vm.simpleApplyVAT(add: false)
                            }
                            .disabled(vm.simpleResult == nil || vm.simpleVATState == .stripped)
                            .opacity(vm.simpleResult == nil ? 0.35 : 1)
                        }
                        vatChip
                        Spacer()
                        if !editingVAT {
                        smallAction(copyTick > 0 ? "checkmark" : "square.on.square", "") {
                            copyTick += 1
                            vm.copyToClipboard(bigText)
                        }
                        .symbolEffect(.bounce, value: copyTick)
                        .accessibilityLabel(vm.l10n.copy)
                        smallAction("text.append", "") {
                            vm.sendSimpleToTape()
                        }
                        .disabled(vm.simpleResult == nil)
                        .opacity(vm.simpleResult == nil ? 0.35 : 1)
                        .accessibilityLabel(vm.language == .hu ? "Szalagra" : "To tape")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 22)
                .padding(.bottom, 18)

                // Billentyűzet
                let rows: [[String]] = [
                    ["AC", "⌫", "%", "/"],
                    ["7", "8", "9", "*"],
                    ["4", "5", "6", "-"],
                    ["1", "2", "3", "+"],
                    ["±", "0", ".", "="],
                ]
                VStack(spacing: spacing) {
                    ForEach(rows, id: \.self) { row in
                        HStack(spacing: spacing) {
                            ForEach(row, id: \.self) { k in
                                key(k, width: keyW, height: keyH)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
                }

                // Kitisztult, párás üveg előzmény-fiók (húzásra / koppintásra nyílik le)
                if historyOpen && !vm.simpleLog.isEmpty {
                    Color.black.opacity(0.28 * revealProgress)
                        .ignoresSafeArea()
                        .onTapGesture { closeHistory() }
                        .transition(.opacity)

                    expandedHistoryDrawer(p, maxHeight: geo.size.height * 0.62)
                        .padding(.horizontal, 12)
                        .padding(.top, 4)
                        .offset(y: min(0, pullOffset * 0.45))
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(2)
                }
            }
        }
        .kalkKeyboard { handleKey($0) }
    }

    private func openHistory() {
        guard !vm.simpleLog.isEmpty else { return }
        Haptics.light()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
            historyOpen = true
            pullOffset = 0
        }
    }

    private func closeHistory() {
        Haptics.light()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            historyOpen = false
            pullOffset = 0
        }
    }

    /// Nyugalmi állapot: a legutóbbi tételek finom párás elmosás mögött lebegnek,
    /// ujjal lehúzva a pára valós időben felszáll és kinyílik a teljes lista.
    @ViewBuilder
    private func mistyHistoryPeek(_ p: ThemePalette) -> some View {
        let items = Array(vm.simpleLog.suffix(4))
        if items.isEmpty {
            Spacer(minLength: 8)
        } else {
            let blurRadius = max(0, 7.5 * (1 - revealProgress))
            let mistOpacity = 0.28 + 0.72 * revealProgress

            ZStack(alignment: .bottom) {
                // Elmosott, lebegő háttér-előzmény (sejtelmes mélység, nulla zaj)
                VStack(alignment: .trailing, spacing: 3) {
                    Spacer(minLength: 0)
                    ForEach(items) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Spacer(minLength: 0)
                            Text(item.expression.replacingOccurrences(of: ".", with: decimalSymbol) + " =")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(p.inkMuted)
                                .lineLimit(1)
                            Text(pretty(Decimal(string: item.result) ?? 0))
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(p.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 26)
                .blur(radius: blurRadius)
                .opacity(mistOpacity)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black.opacity(0.65), location: 0.45),
                            .init(color: .black, location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                // Diszkrét, tapintható üveg-fül (koppintásra vagy lehúzásra felszáll a pára)
                Button { openHistory() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("\(vm.simpleLog.count)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        Capsule()
                            .fill(p.inkMuted.opacity(0.45))
                            .frame(width: 22, height: 3)
                    }
                    .foregroundStyle(p.inkMuted)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(p.border, lineWidth: 1))
                }
                .buttonStyle(PressStyle(scale: 0.94))
                .padding(.bottom, 4)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        if value.translation.height > 0 {
                            pullOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 48 {
                            openHistory()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                pullOffset = 0
                            }
                        }
                    }
            )
        }
    }

    /// Kitisztult, párás üveg (frosted glass) előzmény-fiók.
    private func expandedHistoryDrawer(_ p: ThemePalette, maxHeight: CGFloat) -> some View {
        let items = Array(vm.simpleLog.suffix(60))
        return VStack(spacing: 0) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(p.accent)
                    Text(vm.language == .hu ? "ELŐZMÉNY" : "HISTORY")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(p.inkSecondary)
                }
                Spacer()
                Menu {
                    Button(role: .destructive) {
                        withAnimation {
                            vm.clearSimpleLog()
                            historyOpen = false
                        }
                    } label: {
                        Label(vm.language == .hu ? "Előzmény törlése" : "Clear history", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.inkMuted)
                        .frame(width: 28, height: 24)
                }
                .menuIndicator(.hidden)

                Button { closeHistory() } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(p.inkSecondary)
                        .frame(width: 28, height: 24)
                        .background(p.surfaceElevated, in: Circle())
                }
                .buttonStyle(PressStyle(scale: 0.9))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            ScrollView {
                LazyVStack(alignment: .trailing, spacing: 2) {
                    ForEach(items) { item in
                        Button {
                            vm.reuseSimple(item)
                            closeHistory()
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Spacer(minLength: 0)
                                Text(item.expression.replacingOccurrences(of: ".", with: decimalSymbol) + " =")
                                    .font(.system(size: 14, design: .monospaced))
                                    .foregroundStyle(p.inkMuted)
                                    .lineLimit(1)
                                    .truncationMode(.head)
                                Text(pretty(Decimal(string: item.result) ?? 0))
                                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(p.ink)
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 7)
                            .padding(.horizontal, 16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle(scale: 0.98))
                        .contextMenu {
                            Button { vm.copyToClipboard(pretty(Decimal(string: item.result) ?? 0)) } label: {
                                Label(vm.l10n.copy, systemImage: "doc.on.doc")
                            }
                        }
                    }
                }
            }
            .defaultScrollAnchor(.bottom)
            .scrollIndicators(.hidden)

            // Alsó húzóka (felfelé húzva bezár)
            Capsule()
                .fill(p.inkMuted.opacity(0.4))
                .frame(width: 36, height: 4)
                .padding(.vertical, 9)
        }
        .frame(maxHeight: maxHeight)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(p.borderStrong, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.28), radius: 22, y: 12)
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    if value.translation.height < 0 {
                        pullOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height < -44 {
                        closeHistory()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            pullOffset = 0
                        }
                    }
                }
        )
    }

    private func pctText(_ d: Decimal) -> String {
        Formatting.formatDecimal(d, scale: d == d.rounded0 ? 0 : 1, decimalSeparator: decimalSymbol) + "%"
    }

    /// ÁFA-kulcs: koppintásra beíró mező (egyéni érték), mellette gyorsgombok.
    @ViewBuilder
    private var vatChip: some View {
        let p = vm.palette
        if editingVAT {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    TextField("27", text: $vatDraft)
                        .textFieldStyle(.plain)
                        .decimalKeyboard()
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.accent)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 44)
                        .focused($vatFocused)
                        .onSubmit { commitVAT() }
                    Text("%")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(p.accent)
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(p.accentSoft, in: Capsule())
                .overlay(Capsule().stroke(p.accent, lineWidth: 1.5))

                ForEach([Decimal(27), 18, 5, 0], id: \.self) { r in
                    Button {
                        Haptics.light()
                        vatDraft = NSDecimalNumber(decimal: r).stringValue
                        commitVAT()
                    } label: {
                        Text(pctText(r))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(r == vm.defaultVAT ? p.accentInk : p.inkSecondary)
                            .padding(.horizontal, 7)
                            .frame(height: 26)
                            .background(r == vm.defaultVAT ? p.accent : p.surface, in: Capsule())
                    }
                    .buttonStyle(PressStyle(scale: 0.9))
                }
                Button { commitVAT() } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(p.accentInk)
                        .frame(width: 26, height: 26)
                        .background(p.accent, in: Circle())
                }
                .buttonStyle(PressStyle(scale: 0.88))
                .accessibilityLabel(vm.language == .hu ? "ÁFA mentése" : "Save VAT")
            }
            .transition(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity))
        } else {
            Button {
                Haptics.light()
                vatDraft = Formatting.formatDecimal(vm.defaultVAT, scale: vm.defaultVAT == vm.defaultVAT.rounded0 ? 0 : 1, decimalSeparator: decimalSymbol)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { editingVAT = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { vatFocused = true }
            } label: {
                HStack(spacing: 4) {
                    Text(pctText(vm.defaultVAT))
                        .contentTransition(.numericText())
                    Image(systemName: "pencil")
                        .font(.system(size: 9, weight: .bold))
                        .opacity(0.7)
                }
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(p.accent)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(p.accentSoft, in: Capsule())
                .animation(.snappy, value: vm.defaultVAT)
            }
            .buttonStyle(PressStyle(scale: 0.92))
            .accessibilityLabel(vm.language == .hu ? "ÁFA-kulcs: \(pctText(vm.defaultVAT)), koppints a módosításhoz" : "VAT rate, tap to edit")
            .transition(.opacity)
        }
    }

    private func commitVAT() {
        let normalized = vatDraft.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespaces)
        if let val = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")), val >= 0, val <= 100 {
            vm.defaultVAT = val
            Haptics.success()
        }
        vatFocused = false
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { editingVAT = false }
    }

    private func smallAction(_ icon: String, _ label: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        let p = vm.palette
        return Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: active ? "checkmark" : icon).font(.system(size: 11, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                if !label.isEmpty { Text(label).font(.system(size: 12, weight: .semibold)) }
            }
            .foregroundStyle(active ? p.accent : p.inkSecondary)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(active ? p.accentSoft : p.surface, in: Capsule())
            .overlay(Capsule().stroke(active ? p.accent.opacity(0.45) : p.border, lineWidth: 1))
        }
        .buttonStyle(PressStyle(scale: 0.92))
    }

    private func label(for k: String) -> String {
        switch k {
        case "/": return "÷"
        case "*": return "×"
        case "-": return "−"
        case ".": return decimalSymbol
        case "AC": return vm.simpleExpr.isEmpty ? "AC" : "C"
        default: return k
        }
    }

    @ViewBuilder
    private func key(_ k: String, width: CGFloat, height: CGFloat) -> some View {
        let p = vm.palette
        let isOp = ["/", "*", "-", "+"].contains(k)
        let isEq = k == "="
        let isFn = ["AC", "±", "%", "⌫"].contains(k)
        let lit = flashKey == k
        let bg: Color = isEq ? p.accent : (isOp ? p.accentSoft : (isFn ? p.keyFn : p.key))
        let fg: Color = isEq ? p.accentInk : (isOp ? p.accent : (isFn ? p.inkSecondary : p.ink))

        Button {
            tap(k)
        } label: {
            Group {
                if k == "⌫" {
                    Image(systemName: "delete.left")
                        .font(.system(size: 24, weight: .medium))
                } else {
                    Text(label(for: k))
                        .font(.system(size: isFn ? 26 : 34, weight: isEq || isOp ? .semibold : .medium, design: .rounded))
                }
            }
                .foregroundStyle(fg)
                .frame(width: width, height: height)
                .background(bg, in: RoundedRectangle(cornerRadius: height * 0.32, style: .continuous))
                .shadow(color: isEq ? p.accent.opacity(0.35) : .clear, radius: 12, y: 5)
        }
        .buttonStyle(KeyPressStyle())
        .accessibilityLabel(k == "⌫" ? (vm.language == .hu ? "Törlés" : "Delete") : label(for: k))
        .scaleEffect(lit ? 0.92 : 1)
        .brightness(lit ? 0.08 : 0)
        .animation(.spring(response: 0.2, dampingFraction: 0.5), value: lit)
    }

    private func tap(_ k: String) {
        if k == "=" { popTick += 1 }
        vm.simpleTap(k)
    }

    private func flash(_ k: String) {
        flashKey = k
        Task {
            try? await Task.sleep(for: .milliseconds(130))
            if flashKey == k { flashKey = nil }
        }
    }

    /// Billentyűzet: számok, + − × ÷ (x és : is), % , . Enter/=, ⌫, Esc/Del, ⌘⌫, ⌘C, ⌘V.
    private func handleKey(_ e: KalkKeyEvent) -> Bool {
        if e.command {
            switch e.key {
            case .char("c"): copyTick += 1; vm.copyToClipboard(bigText); return true
            case .char("v"):
                guard let raw = Pasteboard.read() else { return true }
                let cleaned = raw.replacingOccurrences(of: "\u{202F}", with: "").replacingOccurrences(of: " ", with: "")
                    .replacingOccurrences(of: ",", with: ".").filter { "0123456789.".contains($0) }
                cleaned.forEach { vm.simpleTap(String($0)) }
                return true
            case .backspace: flash("AC"); vm.simpleTap("AC"); return true
            default: return false
            }
        }
        switch e.key {
        case .returnKey: flash("="); tap("="); return true
        case .backspace: flash("⌫"); vm.simpleTap("⌫"); return true
        case .escape, .forwardDelete: flash("AC"); vm.simpleTap("AC"); return true
        case .up, .down: return false
        case .char(let ch):
            let map: [String: String] = ["x": "*", "*": "*", ":": "/", "/": "/", "+": "+", "-": "-", "%": "%",
                                         ",": ".", ".": ".", "=": "=", "(": "(", ")": ")"]
            if let k = map[ch] { flash(k); tap(k); return true }
            if ch.count == 1, ch.first!.isNumber { flash(ch); tap(ch); return true }
            return false
        }
    }
}
