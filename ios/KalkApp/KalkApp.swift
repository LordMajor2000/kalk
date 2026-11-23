import SwiftUI

@main
struct KalkApp: App {
    @State private var vm = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(vm: vm)
                .preferredColorScheme(vm.theme.colorScheme)
                .task { await vm.refreshECBRates(silent: true) }
        }
    }
}
