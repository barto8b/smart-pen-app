import PhotosUI
import SwiftUI

@main
struct SmartPenApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @StateObject private var pen = PenLink()
    @AppStorage("prompt") private var prompt = "Odczytaj tekst ze zdjęcia i streść go w jednym zdaniu."
    @State private var apiKey = Keychain.get() ?? ""
    @State private var image: UIImage?
    @State private var answer = ""
    @State private var busy = false
    @State private var picked: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section("Długopis") { Text(pen.status) }
                Section("Polecenie dla AI") {
                    TextField("Co zrobić ze skanem?", text: $prompt, axis: .vertical)
                }
                Section("Klucz Claude API") {
                    SecureField("sk-ant-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: apiKey) { _, new in Keychain.set(new) }
                }
                Section("Ostatni skan") {
                    if let image { Image(uiImage: image).resizable().scaledToFit() }
                    if busy { ProgressView() }
                    if !answer.isEmpty { Text(answer).textSelection(.enabled) }
                }
                Section {
                    PhotosPicker("Test ze zdjęciem z galerii", selection: $picked, matching: .images)
                }
            }
            .navigationTitle("Smart długopis")
        }
        .onAppear { pen.onImage = { jpeg in Task { await process(jpeg) } } }
        .onChange(of: picked) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self),
                      let photo = UIImage(data: data) else { return }
                // Zmniejszamy zdjęcie z galerii: mniejszy obraz = tańsze zapytanie.
                let scale = min(1, 1568 / max(photo.size.width, photo.size.height))
                let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
                guard let jpeg = photo.preparingThumbnail(of: size)?.jpegData(compressionQuality: 0.8) else { return }
                await process(jpeg)
            }
        }
    }

    @MainActor
    private func process(_ jpeg: Data) async {
        image = UIImage(data: jpeg)
        busy = true
        defer { busy = false }
        do {
            answer = try await Claude.ask(jpeg: jpeg, prompt: prompt, apiKey: apiKey)
            pen.send(answer)
        } catch {
            answer = "Błąd: \(error.localizedDescription)"
        }
    }
}
