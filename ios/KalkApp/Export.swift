import SwiftUI
import UniformTypeIdentifiers
import KalkCore

/// Megosztható CSV-fájl (Excel/Numbers/Google Sheets) — a megosztás pillanatában íródik ki.
struct CSVExportFile: Transferable {
    let fileName: String
    let content: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { item in
            let safe = item.fileName
                .components(separatedBy: CharacterSet(charactersIn: #"/\:?%*|"<>"#))
                .joined(separator: "-")
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).csv")
            try item.content.data(using: .utf8)?.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

/// Fejléc-gomb: export CSV-be, szövegként megosztás, vágólapra másolás.
struct ExportMenu: View {
    @Bindable var vm: AppViewModel
    @State private var tick = 0

    var body: some View {
        let p = vm.palette
        let sheet = vm.activeSheet
        let evaluated = vm.evaluatedLines
        let csv = CSVExportFile(fileName: sheet.title.isEmpty ? "KALK" : sheet.title,
                                content: SheetExport.csv(sheet, evaluated: evaluated, language: vm.language))
        let text = SheetExport.text(sheet, evaluated: evaluated, language: vm.language)

        Menu {
            ShareLink(item: csv, preview: SharePreview("\(sheet.title).csv")) {
                Label(vm.l10n.exportCSV, systemImage: "tablecells")
            }
            ShareLink(item: text) {
                Label(vm.language == .hu ? "Megosztás szövegként" : "Share as text", systemImage: "square.and.arrow.up")
            }
            Button {
                tick += 1
                vm.copyToClipboard(text)
            } label: {
                Label(vm.l10n.exportText, systemImage: "doc.on.doc")
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(p.inkSecondary)
                .symbolEffect(.bounce, value: tick)
                .frame(width: 30, height: 26)
                .background(p.surfaceElevated, in: Capsule())
        }
        .menuIndicator(.hidden)
        .disabled(evaluated.isEmpty)
        .opacity(evaluated.isEmpty ? 0.4 : 1)
        .accessibilityLabel(vm.l10n.exportTitle)
    }
}
