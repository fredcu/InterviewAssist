import SwiftUI

/// Pure filtering, sorting, and display helpers for Reference Manager.
public enum ReferenceManagerFilter {
    /// Pure function to filter and sort references deterministically.
    public static func filterAndSort(
        references: [UnverifiedReference],
        query: String,
        showPromoted: Bool
    ) -> [UnverifiedReference] {
        let normalizedQuery = TextNormalizer.normalize(query)

        let filtered = references.filter { reference in
            // 1. Status filter: by default hide promoted
            if !showPromoted && reference.status != .unverified {
                return false
            }

            // 2. Query filter
            if normalizedQuery.isEmpty {
                return true
            }

            return matches(reference: reference, normalizedQuery: normalizedQuery)
        }

        return sort(references: filtered)
    }

    /// Pure function to match a reference against a query string across all required fields.
    public static func matches(reference: UnverifiedReference, normalizedQuery: String) -> Bool {
        let query = TextNormalizer.normalize(normalizedQuery)
        if query.isEmpty { return true }

        if TextNormalizer.normalize(reference.title).contains(query) { return true }
        if TextNormalizer.normalize(reference.originalQuestion).contains(query) { return true }
        for q in reference.associatedQuestions {
            if TextNormalizer.normalize(q).contains(query) { return true }
        }
        if TextNormalizer.normalize(reference.referenceAnswer).contains(query) { return true }
        if let star = reference.star {
            if TextNormalizer.normalize(star.situation).contains(query) { return true }
            if TextNormalizer.normalize(star.task).contains(query) { return true }
            if TextNormalizer.normalize(star.action).contains(query) { return true }
            if TextNormalizer.normalize(star.result).contains(query) { return true }
        }
        if let name = reference.profileName, TextNormalizer.normalize(name).contains(query) { return true }
        if let company = reference.company, TextNormalizer.normalize(company).contains(query) { return true }
        if let roleTitle = reference.roleTitle, TextNormalizer.normalize(roleTitle).contains(query) { return true }

        return false
    }

    /// Deterministic sort order:
    /// 1. lastSeenAt descending
    /// 2. createdAt descending
    /// 3. lowercase UUID string ascending
    public static func sort(references: [UnverifiedReference]) -> [UnverifiedReference] {
        references.sorted { a, b in
            if a.lastSeenAt != b.lastSeenAt {
                return a.lastSeenAt > b.lastSeenAt
            }
            if a.createdAt != b.createdAt {
                return a.createdAt > b.createdAt
            }
            return a.id.uuidString.lowercased() < b.id.uuidString.lowercased()
        }
    }

    /// Pure helper for delete confirmation message copy.
    public static func deleteConfirmationMessage(for reference: UnverifiedReference) -> String {
        switch reference.status {
        case .unverified:
            return "This removes only the saved preparation Reference."
        case .promoted:
            return "Deleting this Reference does not delete its verified Matrix/Knowledge item."
        }
    }

    /// Pure helper to resolve a current knowledge source item title or report missing source.
    public static func resolveSourceTitle(for id: String, in knowledgeStore: KnowledgeStore?) -> String {
        if let item = knowledgeStore?.index.byID[id] {
            return "\(item.title) (\(id))"
        } else {
            return "Source no longer available (\(id))"
        }
    }

    /// Textual badge string for reference status.
    public static func statusBadge(for status: ReferenceStatus) -> String {
        switch status {
        case .unverified:
            return "UNVERIFIED"
        case .promoted:
            return "PROMOTED"
        }
    }

    /// Pure helper to synchronize selection: retains selectedID only if contained in filteredReferences.
    public static func synchronizedSelectedID(
        selectedID: UUID?,
        filteredReferences: [UnverifiedReference]
    ) -> UUID? {
        guard let selectedID else { return nil }
        return filteredReferences.contains(where: { $0.id == selectedID }) ? selectedID : nil
    }

    /// Pure helper to synchronize selection from raw references, query, and showPromoted filter.
    public static func synchronizedSelectedID(
        selectedID: UUID?,
        references: [UnverifiedReference],
        query: String,
        showPromoted: Bool
    ) -> UUID? {
        let filtered = filterAndSort(references: references, query: query, showPromoted: showPromoted)
        return synchronizedSelectedID(selectedID: selectedID, filteredReferences: filtered)
    }

    /// Pure state helper for warning and error banners.
    public struct BannerState: Equatable {
        public let readOnlyWarning: String?
        public let localMutationError: String?

        public init(isWritable: Bool, storeLastError: String?, localError: String?) {
            if !isWritable {
                self.readOnlyWarning = storeLastError ?? "Reference storage is read-only"
            } else {
                self.readOnlyWarning = nil
            }
            self.localMutationError = localError
        }
    }

    public static func bannerState(
        isWritable: Bool,
        storeLastError: String?,
        localError: String?
    ) -> BannerState {
        BannerState(
            isWritable: isWritable,
            storeLastError: storeLastError,
            localError: localError
        )
    }

    /// Pure helper for mutation outcome on local error state.
    public static func updatedLocalError(
        success: Bool,
        storeLastError: String?,
        fallbackMessage: String = "Failed to delete reference"
    ) -> String? {
        if success {
            return nil
        } else {
            return storeLastError ?? fallbackMessage
        }
    }
}

/// Native SwiftUI Reference Manager view for browsing, inspecting, and deleting references.
public struct ReferenceManagerView: View {
    @ObservedObject public var referenceStore: ReferenceStore
    public var knowledgeStore: KnowledgeStore?
    public var matrixStore: MatrixStore?
    public var isLiveRunning: () -> Bool

    @State private var searchText: String = ""
    @State private var showPromoted: Bool = false
    @State private var pendingDeleteReference: UnverifiedReference?
    @State private var verifyingReference: UnverifiedReference?
    @State private var localError: String?

    private static let compactDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    public init(
        referenceStore: ReferenceStore,
        knowledgeStore: KnowledgeStore? = nil,
        matrixStore: MatrixStore? = nil,
        isLiveRunning: @escaping () -> Bool = { false }
    ) {
        self.referenceStore = referenceStore
        self.knowledgeStore = knowledgeStore
        self.matrixStore = matrixStore
        self.isLiveRunning = isLiveRunning
    }

    private var filteredReferences: [UnverifiedReference] {
        ReferenceManagerFilter.filterAndSort(
            references: referenceStore.references,
            query: searchText,
            showPromoted: showPromoted
        )
    }

    public var body: some View {
        HSplitView {
            // Left list pane
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Search references…", text: $searchText)
                        .textFieldStyle(.roundedBorder)

                    Toggle("Show promoted", isOn: $showPromoted)
                        .toggleStyle(.checkbox)
                        .font(.caption)
                }

                // Status / warning banners
                if !referenceStore.isWritable {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                        Text(referenceStore.lastError ?? "Reference storage is read-only")
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.yellow.opacity(0.12)))
                }

                if let error = localError {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.red)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.primary)
                        Spacer()
                        Button {
                            localError = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(0.12)))
                }

                if referenceStore.isBusy {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Updating references…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }

                // Reference rows list
                if filteredReferences.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Text("No references found")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    List(filteredReferences, selection: $referenceStore.selectedReferenceID) { ref in
                        referenceRow(ref)
                            .tag(ref.id)
                    }
                    .listStyle(.inset)
                }
            }
            .padding(8)
            .frame(minWidth: 280, idealWidth: 320)

            // Right detail pane
            Group {
                if let id = referenceStore.selectedReferenceID,
                   filteredReferences.contains(where: { $0.id == id }),
                   let ref = referenceStore.reference(for: id) {
                    ReferenceDetailView(
                        reference: ref,
                        mode: .manager,
                        knowledgeStore: knowledgeStore,
                        matrixStore: matrixStore,
                        isLiveRunning: isLiveRunning(),
                        isBusy: referenceStore.isBusy,
                        isWritable: referenceStore.isWritable,
                        onVerify: {
                            verifyingReference = ref
                        },
                        onDelete: {
                            pendingDeleteReference = ref
                        }
                    )
                    .padding(12)
                    .frame(minWidth: 480)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 36))
                            .foregroundStyle(.tertiary)
                        Text("Select a Reference")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        Text("Choose a preparation reference from the list to view full details.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(minWidth: 480)
                }
            }
        }
        .sheet(item: $verifyingReference) { ref in
            Group {
                if let matrixStore, let knowledgeStore {
                    let service = ReferencePromotionService(
                        referenceStore: referenceStore,
                        matrixStore: matrixStore,
                        knowledgeStore: knowledgeStore,
                        isLiveRunning: isLiveRunning
                    )
                    ReferenceVerificationView(
                        reference: ref,
                        knowledgeStore: knowledgeStore,
                        promotionService: service,
                        onDismiss: {
                            verifyingReference = nil
                        }
                    )
                } else {
                    VStack(spacing: 12) {
                        Text("Verification unavailable")
                            .font(.headline)
                        Text("Matrix or Knowledge Store is not available.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Close") { verifyingReference = nil }
                    }
                    .padding()
                    .frame(minWidth: 400, minHeight: 200)
                }
            }
        }
        .onAppear {
            synchronizeSelection()
        }
        .onChange(of: showPromoted) { _ in
            synchronizeSelection()
        }
        .onChange(of: searchText) { _ in
            synchronizeSelection()
        }
        .onChange(of: referenceStore.references) { _ in
            synchronizeSelection()
        }
        .alert(
            "Delete this Reference?",
            isPresented: Binding(
                get: { pendingDeleteReference != nil },
                set: { if !$0 { pendingDeleteReference = nil } }
            ),
            presenting: pendingDeleteReference
        ) { ref in
            Button("Delete", role: .destructive) {
                Task {
                    let success = await referenceStore.delete(id: ref.id)
                    localError = ReferenceManagerFilter.updatedLocalError(
                        success: success,
                        storeLastError: referenceStore.lastError
                    )
                    pendingDeleteReference = nil
                }
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteReference = nil
            }
        } message: { ref in
            Text(ReferenceManagerFilter.deleteConfirmationMessage(for: ref))
        }
    }

    private func synchronizeSelection() {
        let validID = ReferenceManagerFilter.synchronizedSelectedID(
            selectedID: referenceStore.selectedReferenceID,
            filteredReferences: filteredReferences
        )
        if referenceStore.selectedReferenceID != validID {
            referenceStore.selectedReferenceID = validID
        }
    }

    private func referenceRow(_ ref: UnverifiedReference) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                let badgeText = ReferenceManagerFilter.statusBadge(for: ref.status)
                let isPromoted = ref.status == .promoted
                Text(badgeText)
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(isPromoted ? Color.blue.opacity(0.15) : Color.orange.opacity(0.15))
                    )
                    .foregroundStyle(isPromoted ? Color.blue : Color.orange)

                Text(ref.title)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
            }

            Text(ref.originalQuestion)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 6) {
                Text(ref.kind.rawValue.uppercased())
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)

                Text("•")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Text(ref.route.primary.rawValue)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                if let profileName = ref.profileName, !profileName.isEmpty {
                    Text("•")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    Text(profileName)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }

                Spacer()

                Text(Self.compactDateFormatter.string(from: ref.lastSeenAt))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Text("(\(ref.occurrenceCount)x)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
