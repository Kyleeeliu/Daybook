import SwiftUI

@main
struct DaybookApp: App {
    @State private var model = AppModel()
    @State private var showOwnership = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(DaybookColor.clay)
                #if os(macOS)
                .frame(minWidth: 940, minHeight: 620)
                #endif
                .sheet(isPresented: $showOwnership) {
                    OwnershipNotice()
                }
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1220, height: 800)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Daybook") { showOwnership = true }
            }
            CommandGroup(after: .sidebar) {
                Button("Refresh") {
                    Task { await model.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }
        #endif
    }
}
