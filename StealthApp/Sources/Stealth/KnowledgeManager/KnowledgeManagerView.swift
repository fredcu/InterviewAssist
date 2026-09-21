import SwiftUI

/// Logical sections within Knowledge Manager.
public enum KnowledgeManagerSection: String, CaseIterable, Identifiable {
    case verifiedFacts = "Verified Facts"
    case runtimeItems = "Runtime Items"
    case references = "References"

    public var id: String { rawValue }
}

/// Knowledge Manager: maintain verified interview facts and browse/manage preparation references.
struct KnowledgeManagerView: View {
    enum RuntimeItemNavigation: Equatable {
        case add
        case select(String)
    }

    @ObservedObject var store: MatrixStore
    @ObservedObject var referenceStore: ReferenceStore
    var knowledgeStore: KnowledgeStore?
    var isLiveRunning: () -> Bool

    @State private var selectedSection: KnowledgeManagerSection = .verifiedFacts
    @State private var factSearchText: String = ""
    @State private var runtimeItemSearchText: String = ""
    @State private var factPendingDelete: MatrixFact?
    @State private var pendingRuntimeItemNavigation: RuntimeItemNavigation?

    static func requiresRuntimeItemDiscardConfirmation(isDraftClean: Bool) -> Bool {
        !isDraftClean
    }

    @MainActor
    init(
        store: MatrixStore,
        referenceStore: ReferenceStore,
        knowledgeStore: KnowledgeStore? = nil,
        isLiveRunning: @escaping () -> Bool = { false }
    ) {
        self.store = store
        self.referenceStore = referenceStore
        self.knowledgeStore = knowledgeStore
        self.isLiveRunning = isLiveRunning
    }

    private var filteredFacts: [MatrixFact] {
        let query = TextNormalizer.normalize(factSearchText)
        guard !query.isEmpty else { return store.facts }
        return store.facts.filter { TextNormalizer.normalize($0.text).contains(query) }
    }

    private var filteredRuntimeItems: [MatrixRuntimeItem] {
        let query = TextNormalizer.normalize(runtimeItemSearchText)
        guard !query.isEmpty else { return store.runtimeItems }
        return store.runtimeItems.filter { RuntimeItemSelectorView.matches($0, query: query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $selectedSection) {
                Text("Verified Facts").tag(KnowledgeManagerSection.verifiedFacts)
                Text("Runtime Items").tag(KnowledgeManagerSection.runtimeItems)
                Text("References (\(referenceStore.unverifiedCount))").tag(KnowledgeManagerSection.references)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            Divider()

            Group {
                switch selectedSection {
                case .verifiedFacts:
                    VStack(spacing: 0) {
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

                        FactEditorView(store: store) {
                            factPendingDelete = store.facts.first { $0.id == store.selectedFactID }
                        }
                        .frame(minWidth: 480)
                        }
                        .frame(maxHeight: .infinity)
                        Divider()
                        Text(store.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(.bar)
                    }
                case .runtimeItems:
                    VStack(spacing: 0) {
                        HSplitView {
                            VStack(alignment: .leading, spacing: 8) {
                                TextField("Search runtime items…", text: $runtimeItemSearchText)
                                    .textFieldStyle(.roundedBorder)
                                Button("+ Add Runtime Item") { requestRuntimeItemNavigation(.add) }
                                List(filteredRuntimeItems, selection: Binding(
                                    get: { store.selectedRuntimeItemID },
                                    set: { if let id = $0 { requestRuntimeItemNavigation(.select(id)) } }
                                )) { item in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.id).font(.system(.caption, design: .monospaced))
                                        Text(item.title).font(.callout)
                                        Text(item.category).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    .tag(item.id)
                                }
                                .listStyle(.inset)
                            }
                            .padding(8)
                            .frame(minWidth: 280, idealWidth: 320)

                            RuntimeItemEditorView(store: store)
                                .frame(minWidth: 480)
                        }
                        .frame(maxHeight: .infinity)
                        Divider()
                        Text(store.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(.bar)
                    }
                case .references:
                    ReferenceManagerView(
                        referenceStore: referenceStore,
                        knowledgeStore: knowledgeStore,
                        matrixStore: store,
                        isLiveRunning: isLiveRunning
                    )
                }
            }
        }
        .frame(minWidth: 860, minHeight: 600)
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
        .alert(
            "Discard unsaved Runtime Item changes?",
            isPresented: Binding(
                get: { pendingRuntimeItemNavigation != nil },
                set: { if !$0 { pendingRuntimeItemNavigation = nil } }
            )
        ) {
            Button("Discard", role: .destructive) {
                if let navigation = pendingRuntimeItemNavigation { performRuntimeItemNavigation(navigation) }
                pendingRuntimeItemNavigation = nil
            }
            Button("Cancel", role: .cancel) { pendingRuntimeItemNavigation = nil }
        }
    }

    private func requestRuntimeItemNavigation(_ navigation: RuntimeItemNavigation) {
        if case .select(let id) = navigation, id == store.selectedRuntimeItemID { return }
        if Self.requiresRuntimeItemDiscardConfirmation(isDraftClean: store.isRuntimeItemDraftClean) {
            pendingRuntimeItemNavigation = navigation
        } else {
            performRuntimeItemNavigation(navigation)
        }
    }

    private func performRuntimeItemNavigation(_ navigation: RuntimeItemNavigation) {
        switch navigation {
        case .add: store.addRuntimeItem()
        case .select(let id): store.selectRuntimeItem(id)
        }
    }
}
