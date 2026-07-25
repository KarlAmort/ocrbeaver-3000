import SwiftUI
import UniformTypeIdentifiers

struct View: SwiftUI.View {
    @Bindable var store: Store
    @Environment(\.scenePhase) private var phase
    @State private var picker = false

    var body: some SwiftUI.View {
        NavigationStack {
            Form {
                Button(store.folder?.path ?? "/") {
                    picker = true
                }
                Button {
                    Task { await store.scan() }
                } label: {
                    Label("run", systemImage: "play.fill")
                }
                .disabled(store.folder == nil || store.running)
                ProgressView(value: Double(store.current), total: Double(max(store.total, 1))) {
                    Text(store.status)
                }
                Picker("quality", selection: $store.options.quality) {
                    ForEach(Quality.allCases, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }
                TextField(
                    "languages",
                    text: Binding(
                        get: { store.options.languages.joined(separator: ",") },
                        set: {
                            store.options.languages = $0
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        }
                    )
                )
                Toggle("automatic", isOn: $store.options.automatic)
                Toggle("correction", isOn: $store.options.correction)
                Toggle("structure", isOn: $store.options.structure)
                Toggle("barcodes", isOn: $store.options.barcodes)
                TextField(
                    "words",
                    text: Binding(
                        get: { store.options.words.joined(separator: ",") },
                        set: {
                            store.options.words = $0
                                .split(separator: ",")
                                .map { $0.trimmingCharacters(in: .whitespaces) }
                                .filter { !$0.isEmpty }
                        }
                    )
                )
                LabeledContent("minimum") {
                    TextField("minimum", value: $store.options.minimum, format: .number)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.decimalPad)
                }
                Stepper("candidates: \(store.options.candidates)", value: $store.options.candidates, in: 1...10)
                LabeledContent("dpi") {
                    TextField("dpi", value: $store.options.dpi, format: .number)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                }
                LabeledContent("interval") {
                    TextField("interval", value: $store.interval, format: .number)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                }
                Toggle("markdown", isOn: $store.markdown)
                Toggle("json", isOn: $store.json)
                Toggle("text", isOn: $store.text)
            }
            .navigationTitle(store.folder?.lastPathComponent ?? "/")
        }
        .fileImporter(
            isPresented: $picker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                store.choose(url)
            } else if case .failure(let error) = result {
                store.status = error.localizedDescription
            }
        }
        .task {
            store.start()
        }
        .onChange(of: phase) {
            if phase == .active {
                store.start()
            } else {
                store.stop()
            }
        }
    }
}
