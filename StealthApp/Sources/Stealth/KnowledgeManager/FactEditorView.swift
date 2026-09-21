import SwiftUI

/// Right-hand editor pane: fact text, payload type, runtime item selection, and actions.
struct FactEditorView: View {
    @ObservedObject var store: MatrixStore
    let onDeleteRequested: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Fact")
                        .font(.headline)
                    TextEditor(text: $store.draftText)
                        .font(.body)
                        .frame(minHeight: 100)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))

                    Text("Type")
                        .font(.headline)
                    Picker("Type", selection: $store.draftKind) {
                        Text("Evidence").tag(KnowledgePayloadKind.evidence)
                        Text("Boundary").tag(KnowledgePayloadKind.boundary)
                        Text("Outcome").tag(KnowledgePayloadKind.outcome)
                        Text("Bridge").tag(KnowledgePayloadKind.bridge)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Text("Runtime Items")
                        .font(.headline)
                    RuntimeItemSelectorView(items: store.runtimeItems, selectedIDs: $store.draftItemIDs)

                    if let lastError = store.lastError {
                        Text(lastError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }

            if let blocker = store.factGenerationBlockerMessage {
                Text(blocker)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Divider()
            HStack {
                Button("Delete", role: .destructive, action: onDeleteRequested)
                    .disabled(store.selectedFactID == nil)
                Spacer()
                Button("Generate JSON") { store.generate() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!store.canGenerate)
            }
        }
        .padding()
    }
}
