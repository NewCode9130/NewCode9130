import MapKit
import SwiftUI

struct RecordView: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationService.self) private var location
    @Environment(RecorderModel.self) private var recorder

    @State private var camera = MapCameraPosition.userLocation(fallback: .automatic)
    @State private var isSaving = false
    @State private var isTooShort = false

    var body: some View {
        @Bindable var recorder = recorder
        Map(position: $camera) {
            if let recording = recorder.recording {
                ForEach(Array(recording.segments.enumerated()), id: \.offset) { _, segment in
                    TrailLine(path: segment.points.map(\.coordinate))
                }
            }
            UserAnnotation()
        }
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { panel }
        .sensoryFeedback(.impact, trigger: recorder.phase)
        .sheet(isPresented: $isSaving) { SaveRouteView() }
        .alert("Serve la tua posizione", isPresented: $recorder.needsPermission) {
            SettingsButton(title: "Apri Impostazioni")
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Per disegnare il percorso, consenti a Segnavia di usare la posizione mentre usi l'app.")
        }
        .alert("Percorso troppo corto", isPresented: $isTooShort) {
            Button("Continua a registrare") { recorder.start() }
            Button("Elimina", role: .destructive) { recorder.discard() }
        } message: {
            Text("Non ci sono ancora abbastanza punti da salvare.")
        }
    }

    private var panel: some View {
        VStack(spacing: 16) {
            notices
            if let recording = recorder.recording {
                HStack {
                    Stat(title: "Distanza", value: Format.distance(recording.distance))
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Stat(title: recorder.phase == .paused ? "In pausa" : "Tempo",
                             value: Format.duration(recording.duration(at: context.date)))
                    }
                }
            }
            buttons
        }
        .padding()
        .background(.regularMaterial)
    }

    @ViewBuilder private var notices: some View {
        if recorder.wasRecovered {
            Notice("L'app si era chiusa durante la registrazione. Il percorso fatto fin lì è salvo.",
                   icon: "arrow.counterclockwise")
        }
        if location.isAuthorized && !location.isPrecise {
            Notice("La posizione esatta è disattivata: il percorso non verrebbe registrato.",
                   icon: "location.slash", showsSettings: true)
        } else if recorder.hasWeakSignal {
            Notice("Segnale GPS debole: cerca un punto più aperto.", icon: "antenna.radiowaves.left.and.right.slash")
        }
        if recorder.isUnprotected {
            Notice("Memoria del telefono piena: non chiudere l'app prima di aver salvato.",
                   icon: "externaldrive.badge.exclamationmark")
        }
    }

    @ViewBuilder private var buttons: some View {
        switch recorder.phase {
        case .idle:
            Button("Registra percorso", systemImage: "record.circle") {
                camera = .userLocation(fallback: .automatic)
                recorder.start()
            }
            .buttonStyle(BigButtonStyle())
        case .recording:
            HStack {
                Button("Pausa", systemImage: "pause.fill") { recorder.pause() }
                    .buttonStyle(BigButtonStyle(isProminent: false))
                finishButton
            }
        case .paused:
            HStack {
                Button("Continua", systemImage: "record.circle") { recorder.start() }
                    .buttonStyle(BigButtonStyle(isProminent: false))
                finishButton
            }
        }
    }

    private var finishButton: some View {
        Button("Fine", systemImage: "stop.fill") {
            recorder.pause()
            if (recorder.recording?.distance ?? 0) > 0 { isSaving = true } else { isTooShort = true }
        }
        .buttonStyle(BigButtonStyle())
    }
}

struct SaveRouteView: View {
    @Environment(AppModel.self) private var app
    @Environment(RecorderModel.self) private var recorder
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    private var defaultName: String { Format.defaultName(for: recorder.recording?.startDate ?? .now) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nome") {
                    TextField(defaultName, text: $name)
                        .submitLabel(.done)
                        .accessibilityIdentifier("nome")
                }
                if let recording = recorder.recording {
                    Section {
                        LabeledContent("Distanza", value: Format.distance(recording.distance))
                        LabeledContent("Tempo", value: Format.duration(recording.duration(at: .now)))
                    }
                }
                Section {
                    Button("Elimina registrazione", role: .destructive) { isConfirmingDelete = true }
                        .foregroundStyle(.red)
                        .confirmationDialog("Eliminare questa registrazione?", isPresented: $isConfirmingDelete,
                                            titleVisibility: .visible) {
                            Button("Elimina", role: .destructive) {
                                recorder.discard()
                                dismiss()
                            }
                        } message: {
                            Text("Il percorso non potrà essere recuperato.")
                        }
                }
            }
            .navigationTitle("Salva percorso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Indietro") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Salva", action: save) }
            }
            .errorAlert("Percorso non salvato", message: $errorMessage)
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let route = try recorder.save(as: typed.isEmpty ? defaultName : typed, in: app.store)
            dismiss()
            if let route { app.show(route) }
        } catch {
            errorMessage = "La registrazione è ancora qui: libera un po' di memoria e riprova. (\(error.localizedDescription))"
        }
    }
}

extension View {
    func errorAlert(_ title: String, message: Binding<String?>) -> some View {
        alert(title, isPresented: Binding(get: { message.wrappedValue != nil },
                                          set: { if !$0 { message.wrappedValue = nil } })) {
            Button("OK") {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
