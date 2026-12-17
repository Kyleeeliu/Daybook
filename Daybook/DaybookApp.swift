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
                .frame(minWidth: 640, minHeight: 480)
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
            CommandGroup(after: .appSettings) {
                Button("Sign Out") { model.signOut() }
            }
            CommandMenu("Go") {
                Button("Dashboard") { model.page = .dashboard }
                    .keyboardShortcut("0", modifiers: .command)
                Button("Homework") { model.page = .homework }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Grades") { model.page = .grades }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Modules") { model.page = .lessons }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Schedule") { model.page = .schedule }
                    .keyboardShortcut("4", modifiers: .command)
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
