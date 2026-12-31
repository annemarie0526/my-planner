import SwiftUI

@main
struct MyPlannerApp: App {
    @State private var store = PlannerStore()

    var body: some Scene {
        #if os(macOS)
        Window("My Planner", id: "planner") {
            ContentView(store: store).frame(minWidth: 380, minHeight: 600)
        }
        .defaultSize(width: 1200, height: 820)
        .commands {
            CommandGroup(replacing: .importExport) {
                Button("Bring In My Data…") { store.isImporting = true }
            }
        }
        #else
        WindowGroup { ContentView(store: store) }
        #endif
    }
}

struct ContentView: View {
    @Bindable var store: PlannerStore
    @Environment(\.scenePhase) private var phase

    var body: some View {
        PlannerWebView(store: store)
            .ignoresSafeArea()
            .preferredColorScheme(.dark)
            .fileImporter(isPresented: $store.isImporting, allowedContentTypes: [.json]) { store.bringIn($0) }
            .alert(store.message ?? "", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
                Button("OK") {}
            }
            .onChange(of: phase) { if phase != .active { store.flush() } }
    }
}
