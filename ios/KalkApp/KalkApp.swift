import SwiftUI

@main
struct KalkApp: App {
    @State private var vm = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(vm: vm)
                .preferredColorScheme(vm.theme.colorScheme)
                .task { await vm.refreshECBRates(silent: true) }
                .onOpenURL { url in
                    vm.handleDeepLink(url)
                }
                #if os(macOS)
                .frame(minWidth: 380, idealWidth: 440, minHeight: 700, idealHeight: 820)
                #endif
        }
        .commands { KalkCommands(vm: vm) }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 440, height: 820)
        #endif
    }
}

/// Menüsor-parancsok és gyorsbillentyűk (Mac, iPad billentyűzet).
struct KalkCommands: Commands {
    let vm: AppViewModel

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button(vm.language == .hu ? "Új üres lap" : "New blank sheet") { vm.createSheet(from: .blank) }
                .keyboardShortcut("n")
        }
        CommandGroup(replacing: .appSettings) {
            Button(vm.language == .hu ? "Beállítások…" : "Settings…") { vm.showSettings = true }
                .keyboardShortcut(",")
        }
        CommandMenu(vm.language == .hu ? "Nézet" : "Mode") {
            Button(vm.l10n.tabSimple) { vm.mode = .simple }.keyboardShortcut("1")
            Button(vm.l10n.tabCalculator) { vm.mode = .calculator }.keyboardShortcut("2")
            Button(vm.l10n.tabFX) { vm.mode = .fx }.keyboardShortcut("3")
            Button(vm.l10n.tabSheets) { vm.mode = .sheets }.keyboardShortcut("4")
            Divider()
            Button(vm.l10n.quickList) {
                vm.mode = .calculator
                vm.quickListMode.toggle()
            }
            .keyboardShortcut("l")
        }
    }
}
