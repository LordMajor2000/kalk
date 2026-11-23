import SwiftUI
import KalkCore

struct SettingsSheetView: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = vm.palette

        NavigationStack {
            Form {
                Section(vm.l10n.themeSection) {
                    Picker(vm.l10n.themeSection, selection: $vm.theme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.displayName).tag(theme)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(vm.l10n.languageSection) {
                    Picker(vm.l10n.languageSection, selection: $vm.language) {
                        ForEach(AppLanguage.allCases, id: \.self) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section(vm.l10n.currencySection) {
                    Picker(vm.l10n.currencySection, selection: Binding(
                        get: { vm.activeSheet.baseCurrency },
                        set: { vm.updateSheetBaseCurrency($0) }
                    )) {
                        ForEach(CurrencyCode.allCases) { code in
                            Text("\(code.rawValue) (\(code.symbol))").tag(code)
                        }
                    }
                }

                Section {
                    HStack {
                        Text(vm.l10n.fxECBRef)
                        Spacer()
                        Text(vm.rateTable.publicationDate)
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(p.inkMuted)
                    }
                    Button {
                        Task { await vm.refreshECBRates() }
                    } label: {
                        HStack {
                            Text(vm.l10n.fxRefreshECB)
                            Spacer()
                            if vm.isRefreshingRates {
                                ProgressView()
                            }
                        }
                    }
                } footer: {
                    Text(vm.l10n.fxECBDisclaimer)
                }
            }
            .navigationTitle(vm.l10n.settingsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(vm.l10n.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}
