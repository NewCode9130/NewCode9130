import SwiftUI

@main
struct SegnaviaApp: App {
    @State private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(app.location)
                .environment(app.recorder)
                .environment(app.store)
                .tint(.segnavia)
        }
    }
}

@MainActor @Observable
final class AppModel {
    enum Tab { case record, routes }

    let location: LocationService
    let recorder: RecorderModel
    let store: RouteStore
    var tab = Tab.record
    /// Percorso aperto nella scheda "Percorsi".
    var openRoutes: [UUID] = []

    init() {
        let location = LocationService()
        self.location = location
        recorder = RecorderModel(
            location: location,
            journal: RecordingJournal(url: .applicationSupportDirectory.appending(path: "in-corso.jsonl")))
        store = RouteStore(directory: .documentsDirectory.appending(path: "Percorsi"))
    }

    func show(_ route: RouteSummary) {
        openRoutes = [route.id]
        tab = .routes
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            RecordView()
                .tabItem { Label("Registra", systemImage: "record.circle") }
                .tag(AppModel.Tab.record)
            RoutesView()
                .tabItem { Label("Percorsi", systemImage: "map") }
                .tag(AppModel.Tab.routes)
        }
    }
}
