import SwiftUI
import KalkCore

/// A „kurva egyszerű” oldal: óriási szám, nagy gombok, semmi más.
struct SimpleCalculatorView: View {
    @Bindable var vm: AppViewModel
    @State private var flashKey: String?
    @State private var popTick = 0
    @State private var copyTick = 0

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

            VStack(spacing: 0) {
                // Előzmény: az eddigi számítások, koppintásra újra a kijelzőn
                historyList(p)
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
                        // ÁFA: előre megadott kulccsal, egy koppintás
                        smallAction("plus", vm.language == .hu ? "ÁFA" : "VAT") { vm.simpleApplyVAT(add: true) }
                            .disabled(vm.simpleResult == nil)
                        smallAction("minus", vm.language == .hu ? "ÁFA" : "VAT") { vm.simpleApplyVAT(add: false) }
                            .disabled(vm.simpleResult == nil)
                        VATQuickMenu(vm: vm, current: vm.defaultVAT, onPick: { vm.defaultVAT = $0 }) {
                            Text(Formatting.formatDecimal(vm.defaultVAT, scale: vm.defaultVAT == vm.defaultVAT.rounded0 ? 0 : 1, decimalSeparator: decimalSymbol) + "%")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(vm.palette.accent)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(vm.palette.accentSoft, in: Capsule())
                                .contentTransition(.numericText())
                                .animation(.snappy, value: vm.defaultVAT)
                        }
                        Spacer()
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
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 22)
                .padding(.bottom, 18)

                // Billentyűzet
                let rows: [[String]] = [
                    ["AC", "±", "%", "/"],
                    ["7", "8", "9", "*"],
                    ["4", "5", "6", "-"],
                    ["1", "2", "3", "+"],
                    ["0", ".", "="],
                ]
                VStack(spacing: spacing) {
                    ForEach(rows, id: \.self) { row in
                        HStack(spacing: spacing) {
                            ForEach(row, id: \.self) { k in
                                key(k, width: k == "0" ? keyW * 2 + spacing : keyW, height: keyH)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
            }
        }
        .kalkKeyboard { handleKey($0) }
    }

    @ViewBuilder
    private func historyList(_ p: ThemePalette) -> some View {
        let items = Array(vm.simpleLog.suffix(60))
        if items.isEmpty {
            Spacer(minLength: 8)
        } else {
            VStack(spacing: 0) {
                HStack {
                    Text(vm.language == .hu ? "ELŐZMÉNY" : "HISTORY")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(p.inkMuted)
                    Spacer()
                    Menu {
                        Button(role: .destructive) { withAnimation { vm.clearSimpleLog() } } label: {
                            Label(vm.language == .hu ? "Előzmény törlése" : "Clear history", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(p.inkMuted)
                            .frame(width: 26, height: 20)
                    }
                    .menuIndicator(.hidden)
                }
                .padding(.horizontal, 22)
                .padding(.top, 6)

                ScrollView {
                    LazyVStack(alignment: .trailing, spacing: 2) {
                        ForEach(items) { item in
                            Button { vm.reuseSimple(item) } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Spacer(minLength: 0)
                                    Text(item.expression.replacingOccurrences(of: ".", with: decimalSymbol) + " =")
                                        .font(.system(size: 14, design: .monospaced))
                                        .foregroundStyle(p.inkMuted)
                                        .lineLimit(1)
                                        .truncationMode(.head)
                                    Text(pretty(Decimal(string: item.result) ?? 0))
                                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(p.inkSecondary)
                                        .lineLimit(1)
                                }
                                .padding(.vertical, 5)
                                .padding(.horizontal, 22)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle(scale: 0.98))
                            .contextMenu {
                                Button { vm.copyToClipboard(pretty(Decimal(string: item.result) ?? 0)) } label: {
                                    Label(vm.l10n.copy, systemImage: "doc.on.doc")
                                }
                            }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: items.map(\.id))
                }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.hidden)
                .mask(
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.25), .init(color: .black, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                )
            }
        }
    }

    private func smallAction(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        let p = vm.palette
        return Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                if !label.isEmpty { Text(label).font(.system(size: 12, weight: .semibold)) }
            }
            .foregroundStyle(p.inkSecondary)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(p.surface, in: Capsule())
            .overlay(Capsule().stroke(p.border, lineWidth: 1))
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
        let isFn = ["AC", "±", "%"].contains(k)
        let lit = flashKey == k
        let bg: Color = isEq ? p.accent : (isOp ? p.accentSoft : (isFn ? p.keyFn : p.key))
        let fg: Color = isEq ? p.accentInk : (isOp ? p.accent : (isFn ? p.inkSecondary : p.ink))

        Button {
            tap(k)
        } label: {
            Text(label(for: k))
                .font(.system(size: isFn ? 26 : 34, weight: isEq || isOp ? .semibold : .medium, design: .rounded))
                .foregroundStyle(fg)
                .frame(width: width, height: height)
                .background(bg, in: RoundedRectangle(cornerRadius: height * 0.32, style: .continuous))
                .shadow(color: isEq ? p.accent.opacity(0.35) : .clear, radius: 12, y: 5)
        }
        .buttonStyle(KeyPressStyle())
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
        case .backspace: vm.simpleTap("⌫"); return true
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
