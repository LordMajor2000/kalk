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
                // Top Mode Switcher Bar: Számológép · Árfolyam · Lapok + Settings
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
                        modeButton(.simple, title: vm.l10n.tabSimple)
                        modeButton(.calculator, title: vm.l10n.tabCalculator)
                        modeButton(.fx, title: vm.l10n.tabFX)
                        modeButton(.sheets, title: vm.l10n.tabSheets, badge: vm.sheets.count)
                    }
                    .padding(3)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(p.border, lineWidth: 1)
                    )

                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { gearTurn += 90 }
                        vm.showSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .rotationEffect(.degrees(gearTurn))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(p.inkSecondary)
                            .frame(width: 38, height: 38)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(p.border, lineWidth: 1)
                            )
                    }
                    .accessibilityLabel(vm.l10n.settingsTitle)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 10)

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
        .sheet(isPresented: $vm.showSettings) {
            SettingsSheetView(vm: vm)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private func modeButton(_ target: AppMode, title: String, badge: Int? = nil) -> some View {
        let p = vm.palette
        let isActive = vm.mode == target

        return Button {
            Haptics.light()
            vm.mode = target
        } label: {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                if let badge {
                    Text("\(badge)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(isActive ? p.accentInk : p.accent)
                        .contentTransition(.numericText(value: Double(badge)))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(isActive ? p.accent : p.accentSoft, in: Capsule())
                        .animation(.snappy, value: badge)
                }
            }
            .foregroundStyle(isActive ? p.ink : p.inkSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(p.surfaceElevated)
                        .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
                        .matchedGeometryEffect(id: "tab", in: tabNS)
                }
            }
            .overlay(alignment: .bottom) {
                // a logó narancs sávja — fülről fülre csúszik
                if isActive {
                    Capsule()
                        .fill(p.accent)
                        .frame(width: 16, height: 3)
                        .shadow(color: p.accent.opacity(0.6), radius: 4)
                        .matchedGeometryEffect(id: "bar", in: tabNS)
                        .offset(y: -2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(scale: 0.96))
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
