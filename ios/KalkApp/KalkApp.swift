import SwiftUI

@main
struct KalkApp: App {
    @State private var vm = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(vm: vm)
                .preferredColorScheme(vm.theme.colorScheme)
                .task { await vm.refreshECBRates(silent: true) }
                #if os(macOS)
                .frame(minWidth: 380, idealWidth: 440, minHeight: 700, idealHeight: 820)
                #endif
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 440, height: 820)
        #endif
    }
}
