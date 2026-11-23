import SwiftUI
import KalkCore

struct SheetsView: View {
    @Bindable var vm: AppViewModel
    @State private var searchQuery: String = ""
    @State private var sheetToDuplicate: CalcSheet?
    @State private var duplicateName: String = ""

    var filteredSheets: [CalcSheet] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let sorted = vm.sheets.sorted { $0.updatedAt > $1.updatedAt }
        guard !q.isEmpty else { return sorted }
        return sorted.filter { sheet in
            if sheet.title.lowercased().contains(q) { return true }
            return sheet.lines.contains {
                $0.label.lowercased().contains(q) || $0.formula.lowercased().contains(q)
            }
        }
    }

    var body: some View {
        let p = vm.palette

        VStack(spacing: 12) {
            // 3 Quick-Start Business Templates (opens directly into editable tape)
            VStack(alignment: .leading, spacing: 8) {
                Text(vm.l10n.quickStart.uppercased())
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(p.inkMuted)

                HStack(spacing: 8) {
                    templateButton(.blank, icon: "doc", title: vm.l10n.tplBlank)
                    templateButton(.webshopPricing, icon: "bag", title: vm.l10n.tplWebshop)
                    templateButton(.restaurantFoodCost, icon: "fork.knife", title: vm.l10n.tplRestaurant)
                }
            }
            .padding(.horizontal, 14)

            // Search Bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(p.inkMuted)
                TextField(vm.l10n.searchPlaceholder, text: $searchQuery)
                    .font(.system(size: 13))
                    .foregroundStyle(p.ink)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(p.border, lineWidth: 1))
            .padding(.horizontal, 14)

            // Saved Reusable Sheets List
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(Array(filteredSheets.enumerated()), id: \.element.id) { idx, sheet in
                        sheetCard(sheet)
                            .modifier(StaggeredAppear(index: idx))
                            .transition(.asymmetric(insertion: .scale(scale: 0.95).combined(with: .opacity),
                                                    removal: .opacity.combined(with: .scale(scale: 0.9))))
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: filteredSheets.map(\.id))
                .padding(.horizontal, 14)
                .padding(.bottom, 24)
            }
        }
        .alert(vm.l10n.duplicatePromptTitle, isPresented: Binding(
            get: { sheetToDuplicate != nil },
            set: { if !$0 { sheetToDuplicate = nil } }
        )) {
            TextField(vm.l10n.duplicateDefaultSuffix, text: $duplicateName)
            Button(vm.l10n.cancel, role: .cancel) { sheetToDuplicate = nil }
            Button(vm.l10n.create) {
                if let target = sheetToDuplicate {
                    vm.duplicateSheet(target, newTitle: duplicateName)
                }
                sheetToDuplicate = nil
            }
        }
    }

    private func templateButton(_ template: SheetTemplate, icon: String, title: String) -> some View {
        let p = vm.palette
        return Button {
            vm.createSheet(from: template)
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(p.accent)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(p.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .padding(.horizontal, 6)
            .background(p.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.border, lineWidth: 1))
        }
        .buttonStyle(PressStyle(scale: 0.94))
    }

    private func sheetCard(_ sheet: CalcSheet) -> some View {
        let p = vm.palette
        let isActive = sheet.id == vm.activeSheetID
        let evaluated = DecimalEngine.evaluate(sheet: sheet, rates: vm.rateTable)
        let keyResult = evaluated.last(where: { $0.line.isHighlightedResult && $0.roundedValue != nil })
            ?? evaluated.last(where: { $0.roundedValue != nil })
        let totalText = keyResult.map { Formatting.formatLineValue($0, language: vm.language) }
            ?? Formatting.formatCurrency(0, currency: sheet.baseCurrency, decimalSeparator: vm.language == .hu ? "," : ".")
        let plainExport = Formatting.exportPlainText(sheet: sheet, evaluated: evaluated, language: vm.language)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(sheet.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(p.ink)
                Spacer()
                Text(totalText)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(p.accent)
            }

            if !evaluated.isEmpty {
                VStack(spacing: 4) {
                    ForEach(evaluated.prefix(3)) { item in
                        HStack {
                            Text(item.line.label.isEmpty ? DecimalEngine.displayFormula(item.line.formula, lines: sheet.lines) : item.line.label)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(p.inkSecondary)
                                .lineLimit(1)
                            Spacer()
                            Text(Formatting.formatLineValue(item, language: vm.language))
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(p.ink)
                        }
                    }
                }
                .padding(.vertical, 6)
                .overlay(alignment: .top) { Divider().overlay(p.border) }
                .overlay(alignment: .bottom) { Divider().overlay(p.border) }
            }

            HStack {
                Text("\(sheet.lines.count) \(vm.l10n.rowsUnit) · \(vm.l10n.vatLabel) \(Formatting.formatDecimal(sheet.vatRate, scale: 1))%")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(p.inkMuted)

                Spacer()

                HStack(spacing: 6) {
                    Button(vm.l10n.duplicate) {
                        duplicateName = "\(sheet.title) — \(vm.l10n.duplicateDefaultSuffix)"
                        sheetToDuplicate = sheet
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(p.inkSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))

                    ShareLink(item: plainExport) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.inkSecondary)
                            .frame(width: 26, height: 24)
                            .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                    }

                    if vm.sheets.count > 1 {
                        Button {
                            vm.deleteSheet(sheet.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(p.danger)
                                .frame(width: 26, height: 24)
                                .background(p.surfaceElevated, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isActive ? p.accent : p.border, lineWidth: isActive ? 1.5 : 1)
        )
        .contentShape(Rectangle())
        .animation(.snappy, value: isActive)
        .onTapGesture {
            Haptics.light()
            vm.openSheet(sheet.id)
        }
    }
}


/// Lista-elemek kaszkádolt beúszása az első megjelenéskor.
struct StaggeredAppear: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 16)
            .onAppear {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.82).delay(min(Double(index), 8) * 0.05)) {
                    shown = true
                }
            }
    }
}
