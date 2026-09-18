import SwiftUI

/// Knowledge Manager: maintain verified interview facts entirely inside the app —
/// no Terminal, Python, Xcode, Git, rebuild, or app restart required.
struct KnowledgeManagerView: View {
    @ObservedObject var store: MatrixStore

    @State private var factSearchText: String = ""
    @State private var factPendingDelete: MatrixFact?

    private var filteredFacts: [MatrixFact] {
        let query = TextNormalizer.normalize(factSearchText)
        guard !query.isEmpty else { return store.facts }
        return store.facts.filter { TextNormalizer.normalize($0.text).contains(query) }
    }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Search facts…", text: $factSearchText)
                    .textFieldStyle(.roundedBorder)

                Button("+ Add Fact") { store.addFact() }

                List(filteredFacts, selection: Binding(
                    get: { store.selectedFactID },
                    set: { if let id = $0 { store.selectFact(id) } }
                )) { fact in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fact.kind.rawValue.uppercased())
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                        Text(fact.text)
                            .font(.callout)
                            .lineLimit(2)
                    }
                    .tag(fact.id)
                }
                .listStyle(.inset)
            }
            .padding(8)
            .frame(minWidth: 280, idealWidth: 320)

            FactEditorView(store: store) { factPendingDelete = store.facts.first { $0.id == store.selectedFactID } }
                .frame(minWidth: 480)
        }
        .frame(minWidth: 860, minHeight: 600)
        .safeAreaInset(edge: .bottom) {
            Text(store.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(.bar)
        }
        .alert(
            "Delete this fact?",
            isPresented: Binding(get: { factPendingDelete != nil }, set: { if !$0 { factPendingDelete = nil } }),
            presenting: factPendingDelete
        ) { fact in
            Button("Delete", role: .destructive) {
                store.deleteFact(fact.id)
                factPendingDelete = nil
            }
            Button("Cancel", role: .cancel) { factPendingDelete = nil }
        } message: { _ in
            Text("This will remove it from the generated runtime knowledge after generation.")
        }
    }
}
