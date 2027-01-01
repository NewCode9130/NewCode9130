import SwiftUI

struct RoutesView: View {
    @Environment(AppModel.self) private var app
    @Environment(RouteStore.self) private var store

    @State private var toDelete: RouteSummary?
    @State private var errorMessage: String?

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.openRoutes) {
            List(store.routes) { route in
                NavigationLink(value: route.id) { RouteRow(route: route) }
                    .swipeActions {
                        Button("Elimina", systemImage: "trash") { toDelete = route }.tint(.red)
                    }
            }
            .overlay {
                if store.routes.isEmpty {
                    ContentUnavailableView {
                        Label("Nessun percorso", systemImage: "map")
                    } description: {
                        Text("Registra una strada e salvala: la ritroverai qui, pronta da ripercorrere.")
                    } actions: {
                        Button("Registra percorso") { app.tab = .record }
                    }
                }
            }
            .navigationTitle("Percorsi")
            .navigationDestination(for: UUID.self) { RouteDetailView(id: $0) }
            .deleteRouteDialog($toDelete) { route in
                do { try store.delete(route.id) } catch { errorMessage = error.localizedDescription }
            }
            .errorAlert("Percorso non eliminato", message: $errorMessage)
        }
    }
}

extension View {
    func deleteRouteDialog(_ route: Binding<RouteSummary?>, delete: @escaping (RouteSummary) -> Void) -> some View {
        alert("Eliminare “\(route.wrappedValue?.name ?? "")”?",
              isPresented: Binding(get: { route.wrappedValue != nil },
                                   set: { if !$0 { route.wrappedValue = nil } }),
              presenting: route.wrappedValue) { route in
            Button("Elimina", role: .destructive) { delete(route) }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("Il percorso non potrà essere recuperato.")
        }
    }
}

private struct RouteRow: View {
    let route: RouteSummary

    var body: some View {
        HStack(spacing: 14) {
            RouteShape(path: route.preview)
                .stroke(Color.segnavia, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .padding(9)
                .frame(width: 56, height: 56)
                .background(.fill.tertiary, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(route.name).font(.headline).lineLimit(2)
                Text("\(Format.distance(route.distance)), \(route.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}
