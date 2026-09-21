import SwiftUI

/// "Interview Profiles…" window: create/edit/delete Interview Profiles and pick which one
/// is active. Left pane lists profiles; right pane edits the selected/new profile. Profile
/// persistence here is independent of Matrix/Knowledge — Save/Activate never regenerates
/// matrix.json/knowledge.json.
struct InterviewProfileManagerView: View {
    @ObservedObject var profileStore: InterviewProfileStore
    @ObservedObject var matrixStore: MatrixStore

    @State private var draft: InterviewProfile = InterviewProfile(name: "")
    @State private var searchText: String = ""
    @State private var pendingDelete: InterviewProfile?
    @State private var matchedScores: [String: Int] = [:]
    @State private var staleItemWarning: String?

    /// Profiles use metadata only. Reading MatrixStore keeps this list current after a
    /// runtime-item hot reload while preserving the profile's stable ID semantics.
    private var knowledgeItems: [KnowledgeItem] {
        Self.profileItems(from: matrixStore.runtimeItems)
    }

    static func profileItems(from runtimeItems: [MatrixRuntimeItem]) -> [KnowledgeItem] {
        runtimeItems.map { item in
            KnowledgeItem(
                id: item.id,
                title: item.title,
                category: item.category,
                questionTypes: item.questionTypes,
                topics: item.topics,
                aliases: item.aliases,
                evidence: [],
                outcomes: [],
                boundaries: [],
                bridges: [],
                priority: item.priority
            )
        }
    }

    private var boundaryItemIDs: Set<String> {
        Set(knowledgeItems.filter(\.isBoundary).map(\.id))
    }

    private var filteredProfiles: [InterviewProfile] {
        let query = TextNormalizer.normalize(searchText)
        guard !query.isEmpty else { return profileStore.profiles }
        return profileStore.profiles.filter { TextNormalizer.normalize($0.name).contains(query) }
    }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Search profiles…", text: $searchText)
                    .textFieldStyle(.roundedBorder)

                Button("+ Add Profile") { selectNew() }

                List(filteredProfiles, selection: Binding(
                    get: { draft.id },
                    set: { id in
                        if let id, let profile = profileStore.profiles.first(where: { $0.id == id }) {
                            select(profile)
                        }
                    }
                )) { profile in
                    HStack {
                        if profile.id == profileStore.activeProfileID {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        VStack(alignment: .leading) {
                            Text(profile.name).font(.callout)
                            if !profile.roleTitle.isEmpty || !profile.company.isEmpty {
                                Text([profile.roleTitle, profile.company].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tag(profile.id)
                    .contextMenu {
                        Button("Delete", role: .destructive) { pendingDelete = profile }
                    }
                }
                .listStyle(.inset)
            }
            .padding(8)
            .frame(minWidth: 260, idealWidth: 300)

            VStack(alignment: .leading, spacing: 0) {
                if let lastError = profileStore.lastError {
                    Text(lastError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(8)
                }
                if let staleItemWarning {
                    Text(staleItemWarning)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(8)
                }
                InterviewProfileEditorView(
                    draft: $draft,
                    knowledgeItems: knowledgeItems,
                    isActiveProfile: draft.id == profileStore.activeProfileID,
                    matchedScores: matchedScores,
                    onAnalyze: analyze,
                    onSave: save,
                    onSaveAndActivate: saveAndActivate
                )
            }
            .frame(minWidth: 520)
        }
        .frame(minWidth: 900, minHeight: 650)
        .onAppear { validateStaleItems() }
        .onChange(of: matrixStore.runtimeItems) { _ in validateStaleItems() }
        .alert(
            "Delete this Interview Profile?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { profile in
            Button("Delete", role: .destructive) {
                let wasEditingDeletedProfile = draft.id == profile.id
                if profileStore.delete(profile.id), wasEditingDeletedProfile {
                    selectNew()
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: { profile in
            Text("\"\(profile.name)\" will be permanently removed.")
        }
    }

    private func selectNew() {
        draft = InterviewProfile(name: "")
        matchedScores = [:]
        staleItemWarning = nil
    }

    private func select(_ profile: InterviewProfile) {
        draft = profile
        matchedScores = [:]
        validateStaleItems()
    }

    private func validateStaleItems() {
        let validIDs = Set(knowledgeItems.map(\.id))
        let staleCount = (draft.focusItemIDs + draft.supportingItemIDs).filter { !validIDs.contains($0) }.count
        staleItemWarning = staleCount > 0
            ? "\(staleCount) selected item(s) no longer exist in the Matrix and will be ignored at runtime."
            : nil
    }

    private func analyze() {
        let result = JDProfileAnalyzer.analyze(
            fullJobDescription: draft.fullJobDescription,
            roleTitle: draft.roleTitle,
            items: knowledgeItems
        )
        draft.focusItemIDs = result.focusSuggestions.map(\.itemID)
        draft.supportingItemIDs = result.supportingSuggestions.map(\.itemID)
        draft.roleContextLines = result.roleContextLines
        matchedScores = Dictionary(uniqueKeysWithValues: (result.focusSuggestions + result.supportingSuggestions).map { ($0.itemID, $0.score) })
        InterviewDiagnostics.logProfileAnalysis(
            focus: result.focusSuggestions.count,
            support: result.supportingSuggestions.count,
            contextLines: result.roleContextLines.count
        )
    }

    private func save() {
        // Only refresh the draft from stored state on success — on failure the user's
        // edits (the thing they need to fix) must stay exactly as they left them.
        if profileStore.save(draft, boundaryItemIDs: boundaryItemIDs),
           let saved = profileStore.profiles.first(where: { $0.id == draft.id }) {
            draft = saved
        }
        validateStaleItems()
    }

    private func saveAndActivate() {
        if profileStore.saveAndActivate(draft, boundaryItemIDs: boundaryItemIDs),
           let saved = profileStore.profiles.first(where: { $0.id == draft.id }) {
            draft = saved
        }
        validateStaleItems()
    }
}
