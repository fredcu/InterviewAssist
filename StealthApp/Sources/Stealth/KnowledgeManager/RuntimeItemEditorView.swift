import SwiftUI

/// Right-hand editor for Matrix runtime-item metadata. IDs are immutable after creation.
struct RuntimeItemEditorView: View {
    @ObservedObject var store: MatrixStore

    private var isExisting: Bool { store.selectedRuntimeItemID != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    field("ID") {
                        TextField("e.g. planning.forecast-core", text: $store.runtimeDraft.id)
                            .textFieldStyle(.roundedBorder)
                            .disabled(isExisting)
                    }
                    field("Title") {
                        TextField("Title", text: $store.runtimeDraft.title)
                            .textFieldStyle(.roundedBorder)
                    }
                    field("Category") {
                        TextField("Category", text: $store.runtimeDraft.category)
                            .textFieldStyle(.roundedBorder)
                    }

                    Text("Question Types").font(.headline)
                    ForEach(QuestionType.allCases, id: \.self) { type in
                        Toggle(type.rawValue, isOn: Binding(
                            get: { store.runtimeDraft.questionTypes.contains(type) },
                            set: { selected in
                                if selected { store.runtimeDraft.questionTypes.insert(type) }
                                else { store.runtimeDraft.questionTypes.remove(type) }
                            }
                        ))
                    }

                    multiline("Topics", guidance: "One topic per line", text: $store.runtimeDraft.topicsText)
                    multiline("Aliases", guidance: "One alias per line", text: $store.runtimeDraft.aliasesText)

                    HStack {
                        Text("Priority").font(.headline)
                        TextField("Priority", value: $store.runtimeDraft.priority, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 64)
                        Stepper("", value: $store.runtimeDraft.priority, in: 0...100)
                            .labelsHidden()
                    }

                    if let lastError = store.lastError {
                        Text(lastError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }

            if let blocker = store.runtimeItemGenerationBlockerMessage {
                Text(blocker)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Divider()
            HStack {
                if isExisting {
                    Text(store.selectedRuntimeItemID ?? "")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Generate JSON") { store.saveRuntimeItemAndGenerate() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!store.canGenerateRuntimeItem)
            }
        }
        .padding()
    }

    @ViewBuilder
    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        Text(title).font(.headline)
        content()
    }

    @ViewBuilder
    private func multiline(_ title: String, guidance: String, text: Binding<String>) -> some View {
        Text(title).font(.headline)
        Text(guidance).font(.caption).foregroundStyle(.secondary)
        TextEditor(text: text)
            .font(.body)
            .frame(minHeight: 80)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
    }
}
