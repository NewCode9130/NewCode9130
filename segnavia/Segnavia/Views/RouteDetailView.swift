import MapKit
import SwiftUI
import UniformTypeIdentifiers

struct RouteDetailView: View {
    let id: UUID

    @Environment(RouteStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var segments: [TrackSegment] = []
    @State private var trip: Trip?
    @State private var newName = ""
    @State private var isRenaming = false
    @State private var toDelete: RouteSummary?
    @State private var errorMessage: String?

    private struct Trip: Identifiable {
        let id = UUID()
        let title: String
        let path: [Coordinate]
    }

    private var path: [Coordinate] { segments.flatMap { $0.points.map(\.coordinate) } }

    var body: some View {
        if let route = store.route(id) {
            content(route)
        }
    }

    private func content(_ route: RouteSummary) -> some View {
        Map {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                TrailLine(path: segment.points.map(\.coordinate))
            }
            EndpointMarkers(path: path)
            UserAnnotation()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { panel(route) }
        .navigationTitle(route.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            Menu("Altro", systemImage: "ellipsis.circle") {
                Button("Rinomina", systemImage: "pencil") {
                    newName = route.name
                    isRenaming = true
                }
                ShareLink("Esporta GPX", item: GPXFile(name: route.name, segments: segments),
                          preview: SharePreview(route.name))
                Button("Elimina", systemImage: "trash", role: .destructive) { toDelete = route }
            }
        }
        .task {
            do { segments = try store.segments(of: id) } catch {
                errorMessage = "I punti di questo percorso non si riescono a leggere."
            }
        }
        .alert("Rinomina percorso", isPresented: $isRenaming) {
            TextField("Nome", text: $newName)
            Button("Annulla", role: .cancel) {}
            Button("Salva") { rename() }
        }
        .deleteRouteDialog($toDelete) { route in
            do {
                try store.delete(route.id)
                dismiss()
            } catch { errorMessage = error.localizedDescription }
        }
        .errorAlert("Qualcosa non ha funzionato", message: $errorMessage)
        .fullScreenCover(item: $trip) { FollowView(title: $0.title, path: $0.path) }
    }

    private func panel(_ route: RouteSummary) -> some View {
        VStack(spacing: 16) {
            HStack {
                Stat(title: "Distanza", value: Format.distance(route.distance))
                Stat(title: "Tempo", value: Format.duration(route.duration))
            }
            VStack(spacing: 10) {
                Button("Ripercorri dalla partenza", systemImage: "arrow.triangle.turn.up.right.diamond.fill") {
                    trip = Trip(title: "Verso l'arrivo", path: path)
                }
                .buttonStyle(BigButtonStyle())
                Button("Torna indietro alla partenza", systemImage: "arrow.uturn.backward") {
                    trip = Trip(title: "Verso la partenza", path: path.reversed())
                }
                .buttonStyle(BigButtonStyle(isProminent: false))
            }
            .disabled(path.count < 2)
        }
        .padding()
        .background(.regularMaterial)
    }

    private func rename() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        do { try store.rename(id, to: name) } catch { errorMessage = error.localizedDescription }
    }
}

struct GPXFile: Transferable {
    let name: String
    let segments: [TrackSegment]

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: UTType(filenameExtension: "gpx", conformingTo: .xml) ?? .xml) { file in
            let safeName = file.name.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
            let url = URL.temporaryDirectory.appending(path: safeName + ".gpx")
            try Data(GPX.document(name: file.name, segments: file.segments).utf8).write(to: url)
            return SentTransferredFile(url)
        }
    }
}
