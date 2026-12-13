import SwiftUI
import KalkCore

struct SettingsSheetView: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @Namespace private var ns
    @State private var refreshSpin = 0.0
    @State private var apiKeyDraft = ""
    @State private var customVATDraft = ""

    var body: some View {
        let p = vm.palette

        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header(p)

                section(vm.l10n.themeSection) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(Array(AppTheme.allCases.enumerated()), id: \.element.id) { idx, theme in
                            ThemeCard(theme: theme, lang: vm.language, isSelected: vm.theme == theme, ns: ns, index: idx) {
                                Haptics.medium()
                                withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                                    vm.theme = theme
                                }
                            }
                        }
                    }
                }

                section(vm.l10n.languageSection) {
                    SlidingSegment(
                        items: AppLanguage.allCases.map { ($0, $0.displayName) },
                        selection: $vm.language,
                        palette: p
                    )
                }

                section(vm.l10n.defaultVATLabel) {
                    VStack(spacing: 8) {
                        SlidingSegment(
                            items: [Decimal(27), 18, 5, 0].map { ($0, Formatting.formatDecimal($0, scale: 0) + "%") },
                            selection: $vm.defaultVAT,
                            palette: p
                        )
                        HStack(spacing: 8) {
                            Text(vm.language == .hu ? "Egyedi kulcs" : "Custom rate")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(p.inkSecondary)
                            Spacer()
                            TextField("pl. 19", text: $customVATDraft)
                                .textFieldStyle(.plain)
                                .multilineTextAlignment(.trailing)
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                #if os(iOS)
                                .keyboardType(.decimalPad)
                                #endif
                                .frame(width: 68)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(p.background, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .onSubmit { applyCustomDefaultVAT() }
                            Text("%")
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(p.inkMuted)
                            Button {
                                applyCustomDefaultVAT()
                            } label: {
                                Text(vm.language == .hu ? "Beállít" : "Set")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(p.accentInk)
                                    .padding(.horizontal, 12)
                                    .frame(height: 30)
                                    .background(p.accent, in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(p.border, lineWidth: 1))
                    }
                    .onAppear {
                        let sep = vm.language == .hu ? "," : "."
                        customVATDraft = Formatting.formatDecimal(vm.defaultVAT, scale: vm.defaultVAT == vm.defaultVAT.rounded0 ? 0 : 1, decimalSeparator: sep)
                    }
                    .onChange(of: vm.defaultVAT) { _, newVal in
                        let sep = vm.language == .hu ? "," : "."
                        customVATDraft = Formatting.formatDecimal(newVal, scale: newVal == newVal.rounded0 ? 0 : 1, decimalSeparator: sep)
                    }
                }

                section(vm.l10n.currencySection) {
                    Menu {
                        ForEach(CurrencyCode.allCases) { code in
                            Button("\(code.rawValue)  ·  \(code.symbol)") { vm.updateSheetBaseCurrency(code) }
                        }
                    } label: {
                        HStack {
                            CurrencyMonogram(code: vm.activeSheet.baseCurrency, palette: p, size: 30)
                            Text(vm.activeSheet.baseCurrency.rawValue)
                                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                .foregroundStyle(p.ink)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(p.inkMuted)
                        }
                        .padding(12)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                }

                section(vm.language == .hu ? "Revolut élő árfolyam" : "Revolut live rate") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $vm.revolutLiveEnabled) {
                            Text(vm.language == .hu ? "Élő árfolyam lekérése a revolut.com-ról" : "Fetch live rate from revolut.com")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink)
                        }
                        .tint(p.accent)
                        Text(vm.language == .hu
                             ? "Nem hivatalos végpont: bármikor megszűnhet vagy változhat. Kikapcsolva az EKB-árfolyammal és a Revolut nyilvános díjtáblázatával számol."
                             : "Unofficial endpoint: it may change or stop working at any time. When off, KALK uses the ECB rate and Revolut's published fee table.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.inkMuted)
                    }
                    .padding(12)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                }

                section(vm.language == .hu ? "AI (saját Anthropic-kulcs)" : "AI (your Anthropic key)") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Circle().fill(vm.hasAIKey ? p.positive : p.inkMuted).frame(width: 8, height: 8)
                            Text(vm.hasAIKey
                                 ? (vm.language == .hu ? "Kulcs elmentve ezen az eszközön" : "Key saved on this device")
                                 : (vm.language == .hu ? "Nincs kulcs" : "No key"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(p.ink)
                            Spacer()
                            if vm.hasAIKey {
                                Button(vm.language == .hu ? "Törlés" : "Remove") { vm.saveAIKey("") }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(p.danger)
                            }
                        }
                        HStack(spacing: 8) {
                            SecureField("sk-ant-…", text: $apiKeyDraft)
                                .textFieldStyle(.plain)
                                .font(.system(size: 14, design: .monospaced))
                                .autocorrectionDisabled()
                                .padding(10)
                                .background(p.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Button {
                                vm.saveAIKey(apiKeyDraft)
                                apiKeyDraft = ""
                            } label: {
                                Text(vm.language == .hu ? "Mentés" : "Save")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(p.accentInk)
                                    .padding(.horizontal, 14).frame(height: 38)
                                    .background(p.accent, in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                            .disabled(apiKeyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        SlidingSegment(items: AIModel.allCases.map { ($0, $0 == .opus ? "Opus 5.5" : "Haiku 5.5") },
                                       selection: $vm.aiModel, palette: p)
                        Toggle(isOn: $vm.showFloatingAI) {
                            Text(vm.language == .hu ? "AI gomb a felső sorban" : "AI button in the top bar")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(p.ink)
                        }
                        .tint(p.accent)
                        Text(vm.aiModel.title(vm.language) + (vm.language == .hu
                             ? ". Kulcsot a console.anthropic.com oldalon kérhetsz; a költség a kulcs gazdájánál jelentkezik. A kulcs nem szinkronizálódik iCloudba."
                             : ". Get a key at console.anthropic.com; usage is billed to the key owner. The key is never synced."))
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.inkMuted)
                    }
                    .padding(12)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                }

                section(vm.language == .hu ? "iCloud-szinkron" : "iCloud Sync") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $vm.iCloudEnabled) {
                            Text(vm.language == .hu ? "Lapok szinkronizálása (iPhone ↔ Mac)" : "Sync sheets (iPhone ↔ Mac)")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink)
                        }
                        .tint(p.accent)

                        HStack {
                            if let synced = vm.lastSyncedAt {
                                Text((vm.language == .hu ? "Utolsó szinkron: " : "Last sync: ") + synced.formatted(date: .omitted, time: .shortened))
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(p.inkMuted)
                            } else {
                                Text(vm.language == .hu ? "Automatikus mentés iCloudba (API-kulcs nélkül)" : "Automatic iCloud sync (API key stays local)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(p.inkMuted)
                            }
                            Spacer()
                            Button(vm.language == .hu ? "Szinkron" : "Sync now") {
                                vm.syncWithICloud(manual: true)
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.accent)
                            .disabled(!vm.iCloudEnabled)
                        }
                    }
                    .padding(12)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                }

                #if os(macOS)
                section(vm.language == .hu ? "Billentyűparancsok" : "Keyboard shortcuts") {
                    VStack(spacing: 0) {
                        ForEach(Array(shortcuts.enumerated()), id: \.offset) { idx, row in
                            HStack {
                                Text(row.1)
                                    .font(.system(size: 13))
                                    .foregroundStyle(p.inkSecondary)
                                Spacer()
                                Text(row.0)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(p.ink)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                            .padding(.vertical, 7)
                            if idx < shortcuts.count - 1 { Divider().overlay(p.border) }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                }

                #endif

                section(vm.l10n.fxECBRef) {
                    VStack(alignment: .leading, spacing: 10) {
                        Button {
                            withAnimation(.linear(duration: 0.8)) { refreshSpin += 360 }
                            Task { await vm.refreshECBRates() }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 13, weight: .bold))
                                    .rotationEffect(.degrees(refreshSpin))
                                    .foregroundStyle(p.accent)
                                Text(vm.l10n.fxRefreshECB)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(p.ink)
                                Spacer()
                                Text(vm.rateTable.publicationDate)
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(p.inkMuted)
                                    .contentTransition(.numericText())
                            }
                            .padding(12)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                        .animation(.snappy, value: vm.rateTable.publicationDate)

                        Text(vm.l10n.fxECBDisclaimer)
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.inkMuted)
                    }
                }
            }
            .padding(20)
        }
        .background(p.background.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.35), value: vm.theme)
        #if os(macOS)
        .frame(minWidth: 320, idealWidth: 360, maxWidth: 380, minHeight: 600)
        #endif
    }

    private func applyCustomDefaultVAT() {
        let normalized = customVATDraft
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let val = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")),
              val >= 0, val <= 100 else { return }
        Haptics.success()
        vm.defaultVAT = val
        vm.showToast("\(vm.l10n.vatLabel) \(Formatting.formatDecimal(val, scale: val == val.rounded0 ? 0 : 1, decimalSeparator: vm.language == .hu ? "," : "."))%")
    }

    private var shortcuts: [(String, String)] {
        let hu = vm.language == .hu
        return [
            ("0–9  + − × ÷ %", hu ? "Számok, műveletek (x és : is jó)" : "Digits, operators (x and : work too)"),
            ("↩  =", hu ? "Sor rögzítése" : "Commit row"),
            ("⌫", hu ? "Utolsó karakter törlése" : "Delete last character"),
            ("⌘⌫", hu ? "Aktuális sor törlése" : "Clear current row"),
            ("⌦  esc", hu ? "Minden törlése / szerkesztés vége" : "Clear all / stop editing"),
            ("↑ ↓", hu ? "Sorok léptetése, szerkesztése" : "Step through rows"),
            ("⌘C  ⌘V", hu ? "Eredmény másolása / szám beillesztése" : "Copy result / paste number"),
            ("⌘Z  ⇧⌘Z", hu ? "Vissza / újra" : "Undo / redo"),
            ("⌘1 ⌘2 ⌘3 ⌘4", hu ? "Számol / Szalag / Árfolyam / Lapok" : "Calc / Tape / FX / Sheets"),
            ("⌘L", hu ? "Gyors lista be/ki" : "Toggle quick list"),
            ("⌘N", hu ? "Új üres lap" : "New blank sheet"),
            ("⌘E", hu ? "Lap másolása szövegként" : "Copy sheet as text"),
        ]
    }

    private func header(_ p: ThemePalette) -> some View {
        HStack(spacing: 12) {
            KalkMark(top: p.ink, bottom: p.accent)
                .frame(width: 34, height: 34)
                .padding(4)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            Text(vm.l10n.settingsTitle)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(p.ink)
            Spacer()
            Button { dismiss() } label: {
                Text(vm.l10n.done)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(p.accentInk)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(p.accent, in: Capsule())
            }
            .buttonStyle(PressStyle())
            .keyboardShortcut(.cancelAction)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(vm.palette.inkMuted)
            content()
        }
    }
}

// MARK: - Témakártya élő mini-előnézettel

private struct ThemeCard: View {
    let theme: AppTheme
    let lang: AppLanguage
    let isSelected: Bool
    let ns: Namespace.ID
    let index: Int
    let action: () -> Void

    @State private var hovering = false
    @State private var appeared = false

    var body: some View {
        let t = theme.palette
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                MiniCalculator(palette: t, selected: isSelected)
                    .frame(height: 118)

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.displayName(lang))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(t.ink)
                        Text(theme.tagline(lang))
                            .font(.system(size: 10.5))
                            .foregroundStyle(t.inkSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    ZStack {
                        Circle().stroke(t.borderStrong, lineWidth: 1.5)
                        if isSelected {
                            Circle().fill(t.accent)
                                .matchedGeometryEffect(id: "check", in: ns)
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(t.accentInk)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .frame(width: 18, height: 18)
                }
            }
            .padding(10)
            .background(t.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(t.accent, lineWidth: 2)
                        .matchedGeometryEffect(id: "ring", in: ns)
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(t.border, lineWidth: 1)
                }
            }
            .shadow(color: isSelected ? t.accent.opacity(0.25) : .black.opacity(hovering ? 0.18 : 0), radius: isSelected ? 14 : 10, y: 6)
            .scaleEffect(hovering && !isSelected ? 1.02 : 1)
        }
        .buttonStyle(PressStyle(scale: 0.95))
        .onHover { h in withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { hovering = h } }
        // belépő kaszkád
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 14)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(Double(index) * 0.045)) { appeared = true }
        }
    }
}

/// Apró, a témában rajzolt számológép — kijelző + billentyűrács.
private struct MiniCalculator: View {
    let palette: ThemePalette
    let selected: Bool
    @State private var pulse = false

    var body: some View {
        let t = palette
        VStack(alignment: .trailing, spacing: 6) {
            HStack {
                KalkMark(top: t.inkSecondary, bottom: t.accent)
                    .frame(width: 16, height: 16)
                Spacer()
                Text("1 240 Ft")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(t.ink)
                    .scaleEffect(selected && pulse ? 1.06 : 1, anchor: .trailing)
            }
            Grid(horizontalSpacing: 3, verticalSpacing: 3) {
                ForEach(0..<4, id: \.self) { r in
                    GridRow {
                        ForEach(0..<4, id: \.self) { c in
                            let isOp = c == 3
                            let isEq = r == 3 && c == 3
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(isEq ? t.accent : (isOp ? t.accentSoft : (r == 0 ? t.keyFn : t.key)))
                                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(t.border, lineWidth: 0.5))
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(t.background, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .onChange(of: selected) { _, sel in
            guard sel else { return }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.4)) { pulse = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { pulse = false }
            }
        }
    }
}

// MARK: - Újrahasznosítható elemek

/// Csúszó kijelölőpillés szegmensválasztó (matchedGeometryEffect).
struct SlidingSegment<T: Hashable>: View {
    let items: [(T, String)]
    @Binding var selection: T
    let palette: ThemePalette
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { item in
                let active = item.0 == selection
                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selection = item.0 }
                } label: {
                    Text(item.1)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(active ? palette.ink : palette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(palette.surfaceElevated)
                                    .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                                    .matchedGeometryEffect(id: "pill", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(scale: 0.97))
            }
        }
        .padding(3)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(palette.border, lineWidth: 1))
    }
}

/// Emoji-zászló helyett tipográfiai deviza-monogram.
struct CurrencyMonogram: View {
    let code: CurrencyCode
    let palette: ThemePalette
    var size: CGFloat = 34
    var accent: Bool = false

    var body: some View {
        Text(code.symbol)
            .font(.system(size: size * (code.symbol.count > 2 ? 0.32 : 0.42), weight: .bold, design: .monospaced))
            .minimumScaleFactor(0.5)
            .foregroundStyle(accent ? palette.accent : palette.ink)
            .frame(width: size, height: size)
            .background(accent ? palette.accentSoft : palette.surfaceElevated,
                        in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .contentTransition(.interpolate)
    }
}
