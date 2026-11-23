import SwiftUI

struct ContentView: View {
    @Bindable var vm: AppViewModel
    @Namespace private var tabNS
    @State private var gearTurn = 0.0

    var body: some View {
        let p = vm.palette

        ZStack(alignment: .bottom) {
            p.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Felső sor: logó + nézet neve nagyban · ikonos nézetváltó · beállítás
                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        KalkMark(top: p.ink, bottom: p.accent)
                            .frame(width: 26, height: 26)
                        ZStack(alignment: .leading) {
                            Text(title(for: vm.mode))
                                .font(.system(size: 21, weight: .bold))
                                .tracking(-0.4)
                                .foregroundStyle(p.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .fixedSize(horizontal: false, vertical: true)
                                .id(vm.mode)
                                .transition(.push(from: vm.modeDirection > 0 ? .trailing : .leading).combined(with: .opacity))
                        }
                        .clipped()
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 4)

                    HStack(spacing: 2) {
                        ForEach(AppMode.allCases) { m in
                            modeButton(m)
                        }
                    }
                    .padding(3)
                    .background(p.surface, in: Capsule())
                    .overlay(Capsule().stroke(p.border, lineWidth: 1))

                    // AI asszisztens a fejlécben (nem lebeg, így semmit nem takar)
                    if vm.showFloatingAI {
                        Button {
                            Haptics.medium()
                            vm.showAIAssistant = true
                        } label: {
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(p.accent)
                                .symbolEffect(.bounce, value: vm.showAIAssistant)
                                .frame(width: 30, height: 30)
                                .background(p.accentSoft, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressStyle(scale: 0.88))
                        .accessibilityLabel(vm.language == .hu ? "KALK AI asszisztens" : "KALK AI assistant")
                        .help(vm.language == .hu ? "AI asszisztens" : "AI assistant")
                        .transition(.scale.combined(with: .opacity))
                    }

                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { gearTurn += 120 }
                        vm.showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(p.inkSecondary)
                            .rotationEffect(.degrees(gearTurn))
                            .frame(width: 30, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle(scale: 0.88))
                    .accessibilityLabel(vm.l10n.settingsTitle)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)

                // Active Mode View
                Group {
                    switch vm.mode {
                    case .simple:
                        SimpleCalculatorView(vm: vm)
                    case .calculator:
                        CalculatorView(vm: vm)
                    case .fx:
                        FXView(vm: vm)
                    case .sheets:
                        SheetsView(vm: vm)
                    }
                }
                .id(vm.mode)
                .transition(.kalkTab(direction: vm.modeDirection))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Toast Notification
            if let toast = vm.toastMessage {
                Text(toast)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.background)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(p.ink, in: Capsule())
                    .padding(.bottom, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: vm.toastMessage)
        .buttonStyle(.plain)
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .animation(.spring(response: 0.42, dampingFraction: 0.84), value: vm.mode)
        .animation(.easeInOut(duration: 0.35), value: vm.theme)
        .sheet(isPresented: $vm.showAIAssistant) {
            AIAssistantSheet(vm: vm)
                .buttonStyle(.plain)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.showAIImport) {
            AIImportView(vm: vm)
                .buttonStyle(.plain)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $vm.showSettings) {
            SettingsSheetView(vm: vm)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private func title(for m: AppMode) -> String {
        switch m {
        case .simple: return vm.l10n.tabSimple
        case .calculator: return vm.l10n.tabCalculator
        case .fx: return vm.l10n.tabFX
        case .sheets: return vm.l10n.tabSheets
        }
    }

    private func symbol(for m: AppMode) -> String {
        switch m {
        case .simple: return "plus.forwardslash.minus"
        case .calculator: return "scroll"
        case .fx: return "arrow.left.arrow.right"
        case .sheets: return "square.stack"
        }
    }

    private func modeButton(_ target: AppMode) -> some View {
        let p = vm.palette
        let isActive = vm.mode == target

        return Button {
            guard vm.mode != target else { return }
            Haptics.light()
            vm.mode = target
        } label: {
            Image(systemName: symbol(for: target))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isActive ? p.accentInk : p.inkMuted)
                .symbolEffect(.bounce, value: isActive)
                .frame(width: 36, height: 30)
                .background {
                    if isActive {
                        Capsule()
                            .fill(p.accent)
                            .shadow(color: p.accent.opacity(0.45), radius: 8, y: 2)
                            .matchedGeometryEffect(id: "tab", in: tabNS)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if target == .sheets && !isActive && vm.sheets.count > 0 {
                        Text("\(vm.sheets.count)")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(p.accentInk)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 15, minHeight: 15)
                            .background(p.accent, in: Capsule())
                            .offset(x: 2, y: -2)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(title(for: target))
        .help(title(for: target))
    }
}

// MARK: - Egyedi fülváltó átmenet: irányfüggő csúszás + elmosás + enyhe mélység

private struct KalkTabModifier: ViewModifier {
    let offset: CGFloat
    let blur: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .blur(radius: blur)
            .scaleEffect(scale)
            .opacity(opacity)
    }
}

extension AnyTransition {
    static func kalkTab(direction: CGFloat) -> AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: KalkTabModifier(offset: 36 * direction, blur: 10, scale: 0.98, opacity: 0),
                identity: KalkTabModifier(offset: 0, blur: 0, scale: 1, opacity: 1)
            ),
            removal: .modifier(
                active: KalkTabModifier(offset: -24 * direction, blur: 8, scale: 0.99, opacity: 0),
                identity: KalkTabModifier(offset: 0, blur: 0, scale: 1, opacity: 1)
            )
        )
    }
}
