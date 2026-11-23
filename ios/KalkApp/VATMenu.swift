import SwiftUI
import KalkCore

/// ÁFA-kulcs gyorsváltó: 27 / 18 / 5 / 0 / egyéb + „legyen alapértelmezett”.
struct VATQuickMenu<Trigger: View>: View {
    @Bindable var vm: AppViewModel
    let current: Decimal
    let onPick: (Decimal) -> Void
    var onCustom: (() -> Void)? = nil
    @ViewBuilder let label: () -> Trigger

    private func pct(_ d: Decimal) -> String {
        Formatting.formatDecimal(d, scale: d == d.rounded0 ? 0 : 1, decimalSeparator: vm.language == .hu ? "," : ".") + "%"
    }

    var body: some View {
        let hu = vm.language == .hu
        Menu {
            ForEach([Decimal(27), 18, 5, 0], id: \.self) { r in
                Button {
                    Haptics.light()
                    onPick(r)
                } label: {
                    if r == current { SwiftUI.Label(pct(r), systemImage: "checkmark") } else { Text(pct(r)) }
                }
            }
            if let onCustom {
                Button(hu ? "Egyéb kulcs…" : "Other rate…", action: onCustom)
            }
            Divider()
            Button {
                vm.defaultVAT = current
                vm.showToast(hu ? "Alapértelmezett ÁFA: \(pct(current))" : "Default VAT: \(pct(current))")
            } label: {
                SwiftUI.Label(hu ? "Legyen ez az alapértelmezett" : "Make default", systemImage: "pin")
            }
            .disabled(current == vm.defaultVAT)
        } label: {
            label()
        }
        .menuIndicator(.hidden)
    }
}
