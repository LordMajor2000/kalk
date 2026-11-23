import SwiftUI
import KalkCore

struct SheetsView: View {
    @Bindable var vm: AppViewModel
    @State private var searchQuery: String = ""
    @State private var sheetToDuplicate: CalcSheet?
    @State private var duplicateName: String = ""
    @State private var sheetToDelete: CalcSheet?
    @State private var showGallery = false
    @FocusState private var searchFocused: Bool

    private var hu: Bool { vm.language == .hu }

    /// Kiemelt sablonok az „Új lap” sorban (a többi az „Összes” alatt).
    private let featured: [SheetTemplate] = [.menuPricing, .dailyClose, .inventory, .invoice]

    var filteredSheets: [CalcSheet] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let sorted = vm.sheets.sorted { $0.updatedAt > $1.updatedAt }
        guard !q.isEmpty else { return sorted }
        return sorted.filter { sheet in
            sheet.title.lowercased().contains(q) || sheet.lines.contains {
                $0.label.lowercased().contains(q) || $0.formula.lowercased().contains(q)
            }
        }
    }

    /// Csoportok: Kitűzve · Ma · Ezen a héten · Korábban
    private var groups: [(String, [CalcSheet])] {
        let cal = Calendar.current
        let now = Date()
        var pinned: [CalcSheet] = [], today: [CalcSheet] = [], week: [CalcSheet] = [], older: [CalcSheet] = []
        for s in filteredSheets {
            if s.isPinned { pinned.append(s) }
            else if cal.isDateInToday(s.updatedAt) { today.append(s) }
            else if let d = cal.dateComponents([.day], from: s.updatedAt, to: now).day, d < 7 { week.append(s) }
            else { older.append(s) }
        }
        return [
            (hu ? "Kitűzve" : "Pinned", pinned),
            (hu ? "Ma" : "Today", today),
            (hu ? "Ezen a héten" : "This week", week),
            (hu ? "Korábban" : "Earlier", older),
        ].filter { !$0.1.isEmpty }
    }

    var body: some View {
        let p = vm.palette

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                searchBar(p)

                if searchQuery.isEmpty {
                    newSheetRow(p)
                }

                if filteredSheets.isEmpty {
                    emptyState(p)
                } else {
                    ForEach(groups, id: \.0) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            sectionTitle(group.0, count: group.1.count)
                            VStack(spacing: 8) {
                                ForEach(Array(group.1.enumerated()), id: \.element.id) { idx, sheet in
                                    sheetRow(sheet)
                                        .modifier(StaggeredAppear(index: idx))
                                        .transition(.asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity),
                                                                removal: .opacity.combined(with: .scale(scale: 0.92))))
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
            .animation(.spring(response: 0.4, dampingFraction: 0.84), value: filteredSheets.map(\.id))
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showGallery) {
            TemplateGallery(vm: vm) { tpl in
                showGallery = false
                vm.createSheet(from: tpl)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .alert(vm.l10n.duplicatePromptTitle, isPresented: Binding(
            get: { sheetToDuplicate != nil },
            set: { if !$0 { sheetToDuplicate = nil } }
        )) {
            TextField(vm.l10n.duplicateDefaultSuffix, text: $duplicateName)
            Button(vm.l10n.cancel, role: .cancel) { sheetToDuplicate = nil }
            Button(vm.l10n.create) {
                if let target = sheetToDuplicate { vm.duplicateSheet(target, newTitle: duplicateName) }
                sheetToDuplicate = nil
            }
        }
        .confirmationDialog(
            hu ? "Törlöd a(z) „\(sheetToDelete?.title ?? "")” lapot?" : "Delete “\(sheetToDelete?.title ?? "")”?",
            isPresented: Binding(get: { sheetToDelete != nil }, set: { if !$0 { sheetToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button(vm.l10n.delete, role: .destructive) {
                if let s = sheetToDelete { withAnimation { vm.deleteSheet(s.id) } }
                sheetToDelete = nil
            }
            Button(vm.l10n.cancel, role: .cancel) { sheetToDelete = nil }
        }
    }

    // MARK: - Részek

    private func searchBar(_ p: ThemePalette) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(searchFocused ? p.accent : p.inkMuted)
            TextField(hu ? "Keresés lapok, sorok, számok között" : "Search sheets, rows, numbers", text: $searchQuery)
                .font(.system(size: 14))
                .foregroundStyle(p.ink)
                .focused($searchFocused)
                .autocorrectionDisabled()
            if !searchQuery.isEmpty {
                Button { withAnimation(.snappy) { searchQuery = "" } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(p.inkMuted)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(p.surface, in: Capsule())
        .overlay(Capsule().stroke(searchFocused ? p.accent.opacity(0.6) : p.border, lineWidth: 1))
        .animation(.snappy(duration: 0.2), value: searchFocused)
    }

    private func sectionTitle(_ text: String, count: Int? = nil, trailing: AnyView? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(text)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(vm.palette.inkSecondary)
            if let count {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(vm.palette.inkMuted)
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, 4)
    }

    private func newSheetRow(_ p: ThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(hu ? "Új lap" : "New sheet", trailing: AnyView(
                Button { Haptics.light(); showGallery = true } label: {
                    HStack(spacing: 4) {
                        Text(hu ? "Összes sablon" : "All templates")
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(p.accent)
                }
                .buttonStyle(PressStyle(scale: 0.94))
            ))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    // Üres lap — kiemelt
                    Button { vm.createSheet(from: .blank) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(p.accentInk)
                            Spacer()
                            Text(hu ? "Üres lap" : "Blank")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(p.accentInk)
                        }
                        .padding(14)
                        .frame(width: 104, height: 104, alignment: .leading)
                        .background(p.accent, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: p.accent.opacity(0.3), radius: 12, y: 5)
                    }
                    .buttonStyle(PressStyle(scale: 0.94))

                    Button { Haptics.light(); vm.showAIImport = true } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(p.accent)
                            Spacer()
                            Text(hu ? "Fotóból / AI" : "From photo / AI")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(p.ink)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(14)
                        .frame(width: 118, height: 104, alignment: .leading)
                        .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(PressStyle(scale: 0.94))

                    ForEach(featured) { tpl in
                        Button { vm.createSheet(from: tpl) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Image(systemName: tpl.symbol)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(p.accent)
                                Spacer()
                                Text(tpl.title(vm.language))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(p.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(width: 118, height: 104, alignment: .leading)
                            .background(p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(p.border, lineWidth: 1))
                        }
                        .buttonStyle(PressStyle(scale: 0.94))
                    }
                }
                .padding(.horizontal, 1)
            }
        }
    }

    private func emptyState(_ p: ThemePalette) -> some View {
        VStack(spacing: 12) {
            KalkMark(top: p.inkMuted.opacity(0.5), bottom: p.accent, animated: true)
                .frame(width: 56, height: 56)
            Text(hu ? "Nincs találat" : "No matches")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: hu ? "hu_HU" : "en_US")
        f.unitsStyle = .short
        return f.localizedString(for: date, relativeTo: Date())
    }

    private func sheetRow(_ sheet: CalcSheet) -> some View {
        let p = vm.palette
        let isActive = sheet.id == vm.activeSheetID
        let evaluated = DecimalEngine.evaluate(sheet: sheet, rates: vm.rateTable)
        let key = evaluated.last(where: { $0.line.isHighlightedResult && $0.roundedValue != nil })
            ?? evaluated.last(where: { $0.roundedValue != nil })
        let keyText = key.map { Formatting.formatLineValue($0, language: vm.language) } ?? "—"
        let keyLabel = key?.line.label ?? ""
        let initial = String(sheet.title.trimmingCharacters(in: .whitespaces).first ?? "K").uppercased()
        let text = SheetExport.text(sheet, evaluated: evaluated, language: vm.language)
        let csv = CSVExportFile(fileName: sheet.title, content: SheetExport.csv(sheet, evaluated: evaluated, language: vm.language))

        return HStack(spacing: 12) {
            Text(initial)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(isActive ? p.accentInk : p.accent)
                .frame(width: 40, height: 40)
                .background(isActive ? p.accent : p.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if sheet.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(p.accent)
                    }
                    Text(sheet.title.isEmpty ? (hu ? "Névtelen lap" : "Untitled") : sheet.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(p.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("\(sheet.lines.count) \(vm.l10n.rowsUnit) · \(relative(sheet.updatedAt))")
                    .font(.system(size: 11.5))
                    .foregroundStyle(p.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 2) {
                Text(keyText)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(p.ink)
                    .lineLimit(1)
                    .fixedSize()
                if !keyLabel.isEmpty {
                    Text(keyLabel)
                        .font(.system(size: 10.5))
                        .foregroundStyle(p.inkMuted)
                        .lineLimit(1)
                }
            }

            Menu {
                rowActions(sheet, text: text, csv: csv)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(p.inkMuted)
                    .frame(width: 26, height: 32)
                    .contentShape(Rectangle())
            }
            .menuIndicator(.hidden)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 12)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isActive ? p.accent.opacity(0.7) : p.border, lineWidth: isActive ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            Haptics.light()
            vm.openSheet(sheet.id)
        }
        .contextMenu { rowActions(sheet, text: text, csv: csv) }
        .animation(.snappy, value: isActive)
    }

    @ViewBuilder
    private func rowActions(_ sheet: CalcSheet, text: String, csv: CSVExportFile) -> some View {
        Button {
            vm.openSheet(sheet.id)
        } label: { Label(hu ? "Megnyitás" : "Open", systemImage: "arrow.up.right.square") }
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                vm.togglePin(sheet.id)
            }
        } label: {
            Label(
                sheet.isPinned ? (hu ? "Kitűzés levétele" : "Unpin") : (hu ? "Kitűzés" : "Pin"),
                systemImage: sheet.isPinned ? "pin.slash" : "pin"
            )
        }
        Button {
            duplicateName = "\(sheet.title) — \(vm.l10n.duplicateDefaultSuffix)"
            sheetToDuplicate = sheet
        } label: { Label(vm.l10n.duplicate, systemImage: "plus.square.on.square") }
        Divider()
        ShareLink(item: csv, preview: SharePreview("\(sheet.title).csv")) {
            Label(vm.l10n.exportCSV, systemImage: "tablecells")
        }
        ShareLink(item: text) {
            Label(hu ? "Megosztás szövegként" : "Share as text", systemImage: "square.and.arrow.up")
        }
        if vm.sheets.count > 1 {
            Divider()
            Button(role: .destructive) {
                sheetToDelete = sheet
            } label: { Label(vm.l10n.delete, systemImage: "trash") }
        }
    }
}

/// Teljes sablontár kategóriánként, rácsban.
struct TemplateGallery: View {
    @Bindable var vm: AppViewModel
    let onPick: (SheetTemplate) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = vm.palette
        let hu = vm.language == .hu
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text(hu ? "Sablontár" : "Templates")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(p.ink)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(p.inkSecondary)
                            .frame(width: 30, height: 30)
                            .background(p.surface, in: Circle())
                    }
                    .buttonStyle(PressStyle(scale: 0.9))
                    .keyboardShortcut(.cancelAction)
                }

                ForEach(TemplateCategory.allCases) { cat in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(cat.title(vm.language))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(p.inkSecondary)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(Array(SheetTemplate.templates(in: cat).enumerated()), id: \.element.id) { idx, tpl in
                                Button { onPick(tpl) } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Image(systemName: tpl.symbol)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(p.accent)
                                            .frame(width: 34, height: 34)
                                            .background(p.accentSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        Text(tpl.title(vm.language))
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(p.ink)
                                            .lineLimit(1)
                                        Text(tpl.subtitle(vm.language))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(p.inkSecondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                                    .padding(12)
                                    .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(p.border, lineWidth: 1))
                                }
                                .buttonStyle(PressStyle(scale: 0.95))
                                .modifier(StaggeredAppear(index: idx))
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(p.background.ignoresSafeArea())
        #if os(macOS)
        .frame(minWidth: 320, idealWidth: 360, maxWidth: 380, minHeight: 560)
        #endif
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
