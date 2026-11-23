import SwiftUI
import KalkCore

/// Lebegő, elrejthető (oldalra tolható) AI üveg-gömb minden nézet felett.
struct FloatingAIOrb: View {
    @Bindable var vm: AppViewModel
    @State private var tucked = false
    @State private var dragX: CGFloat = 0

    var body: some View {
        let p = vm.palette
        HStack {
            Spacer()
            if tucked {
                // Diszkrét, élre simított fül — egy koppintásra visszaugrik
                Button {
                    Haptics.light()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) { tucked = false }
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.accent)
                        .frame(width: 24, height: 42)
                        .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12, bottomTrailingRadius: 0, topTrailingRadius: 0))
                        .overlay(
                            UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 12, bottomTrailingRadius: 0, topTrailingRadius: 0)
                                .stroke(p.borderStrong, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                Button {
                    Haptics.medium()
                    vm.showAIAssistant = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(p.accentInk)
                        .frame(width: 44, height: 44)
                        .background(p.accent, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                        .shadow(color: p.accent.opacity(0.38), radius: 12, y: 5)
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .offset(x: max(0, dragX))
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { v in
                            if v.translation.width > 0 { dragX = v.translation.width }
                        }
                        .onEnded { v in
                            if v.translation.width > 36 {
                                Haptics.light()
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                    tucked = true
                                    dragX = 0
                                }
                            } else {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                    dragX = 0
                                }
                            }
                        }
                )
                .contextMenu {
                    Button {
                        withAnimation(.spring()) { tucked = true }
                    } label: {
                        Label(vm.language == .hu ? "Elrejtés oldalra" : "Tuck to edge", systemImage: "arrow.right.to.line")
                    }
                    Button {
                        vm.showFloatingAI = false
                    } label: {
                        Label(vm.language == .hu ? "Kikapcsolás (Beállításokban visszakapcsolható)" : "Hide floating AI", systemImage: "eye.slash")
                    }
                }
                .padding(.trailing, 14)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.bottom, 76)
        .accessibilityLabel(vm.language == .hu ? "KALK AI asszisztens" : "KALK AI assistant")
    }
}

/// Kontextus-érzékeny AI asszisztens: látja az aktív lapodat, tanácsot ad és közvetlenül módosíthat sorokat.
struct AIAssistantSheet: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var question = ""

    private var hu: Bool { vm.language == .hu }

    var body: some View {
        let p = vm.palette
        let sheet = vm.activeSheet

        NavigationStack {
            VStack(spacing: 14) {
                // Aktív kontextus kártya (amit az AI most lát)
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(p.accent)
                        .frame(width: 32, height: 32)
                        .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(sheet.title.isEmpty ? (hu ? "Aktív lap" : "Active sheet") : sheet.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(p.ink)
                        Text("\(sheet.lines.count) \(vm.l10n.rowsUnit) · \(vm.l10n.vatLabel) \(Formatting.formatDecimal(sheet.vatRate, scale: 0))%")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(p.inkMuted)
                    }
                    Spacer()

                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            vm.showAIImport = true
                        }
                    } label: {
                        Label(hu ? "Fotó" : "Photo", systemImage: "camera")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.ink)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(p.surfaceElevated, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
                .padding(12)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(p.border, lineWidth: 1))

                // Gyors kérdés-chipek
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        quickPrompt(hu ? "Belefér 15% akció?" : "Can we afford 15% off?")
                        quickPrompt(hu ? "Elemezd a fedezetet" : "Analyze the margin")
                        quickPrompt(hu ? "Hol tudok spórolni?" : "Where can I cut costs?")
                        quickPrompt(hu ? "Mennyi legyen az ár 40% fedezethez?" : "Price for 40% margin?")
                    }
                }

                // Válasz / Betöltés / Hiba
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if vm.aiAdviceBusy {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text(hu ? "Az AI átnézi a lapodat…" : "AI is reviewing your sheet…")
                                    .font(.system(size: 13))
                                    .foregroundStyle(p.inkSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else if let err = vm.aiAdviceError {
                            Text(err)
                                .font(.system(size: 13))
                                .foregroundStyle(p.danger)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(p.danger.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else if let advice = vm.aiAdvice {
                            Text(advice.reply)
                                .font(.system(size: 14.5))
                                .foregroundStyle(p.ink)
                                .lineSpacing(4)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(p.border, lineWidth: 1))

                            if !advice.suggestedLines.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(hu ? "JAVASOLT SOROK A SZALAGRA" : "SUGGESTED ROWS")
                                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(p.inkMuted)

                                    ForEach(advice.suggestedLines) { line in
                                        HStack {
                                            Text(line.label)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(p.ink)
                                            Spacer()
                                            Text(line.formula)
                                                .font(.system(size: 12.5, design: .monospaced))
                                                .foregroundStyle(p.accent)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }

                                    Button {
                                        vm.applyAIAdviceLines(advice.suggestedLines)
                                        dismiss()
                                    } label: {
                                        Text(hu ? "Sorok hozzáadása a laphoz →" : "Add rows to sheet →")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(p.accentInk)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 44)
                                            .background(p.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                        } else if !vm.hasAIKey {
                            Text(hu
                                 ? "Állíts be saját Anthropic API-kulcsot a Beállításokban, és az AI közvetlenül látja a lapodat, tanácsot ad és sorokat is ír bele."
                                 : "Add your Anthropic API key in Settings so the AI can see your sheet, advise you, and add rows directly.")
                                .font(.system(size: 13))
                                .foregroundStyle(p.inkMuted)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }

                // Kérdés beviteli sáv
                HStack(spacing: 8) {
                    TextField(hu ? "Kérdezz a lapodról vagy kérj módosítást…" : "Ask about your sheet or request edits…", text: $question)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(p.border, lineWidth: 1))
                        .onSubmit { send() }

                    Button { send() } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(p.accentInk)
                            .frame(width: 42, height: 42)
                            .background(p.accent, in: Circle())
                    }
                    .buttonStyle(PressStyle(scale: 0.9))
                    .disabled(question.trimmingCharacters(in: .whitespaces).isEmpty || vm.aiAdviceBusy)
                }
            }
            .padding(16)
            .background(p.background.ignoresSafeArea())
            .navigationTitle("KALK AI")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(vm.l10n.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func quickPrompt(_ text: String) -> some View {
        let p = vm.palette
        return Button {
            question = text
            send()
        } label: {
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(p.inkSecondary)
                .padding(.horizontal, 11)
                .frame(height: 30)
                .background(p.surface, in: Capsule())
                .overlay(Capsule().stroke(p.border, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    private func send() {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Haptics.light()
        question = ""
        Task { await vm.askAIAdvice(q) }
    }
}
