import SwiftUI

struct ContentView: View {
    @Bindable var vm: AppViewModel

    var body: some View {
        let p = vm.palette

        ZStack(alignment: .bottom) {
            p.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Mode Switcher Bar: Számológép · Árfolyam · Lapok + Settings
                HStack(spacing: 8) {
                    HStack(spacing: 2) {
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
                        vm.showSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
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
                    case .calculator:
                        CalculatorView(vm: vm)
                    case .fx:
                        FXView(vm: vm)
                    case .sheets:
                        SheetsView(vm: vm)
                    }
                }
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
        .sheet(isPresented: $vm.showSettings) {
            SettingsSheetView(vm: vm)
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
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(p.accentSoft, in: Capsule())
                }
            }
            .foregroundStyle(isActive ? p.ink : p.inkSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background(
                isActive ? p.surfaceElevated : Color.clear,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
        }
    }
}
