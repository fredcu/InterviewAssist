import SwiftUI

/// Native sheet presented from Reference Manager for user-guided verification and promotion into Matrix knowledge.
public struct ReferenceVerificationView: View {
    public let reference: UnverifiedReference
    public let knowledgeStore: KnowledgeStore?
    public let promotionService: ReferencePromotionService
    public let onDismiss: () -> Void

    @State private var draft: ReferenceVerificationDraft
    @State private var isSubmitting: Bool = false
    @State private var errorMessage: String?
    @State private var isCleanupNeeded: Bool = false

    static func editingLocked(isSubmitting: Bool, isCleanupNeeded: Bool) -> Bool {
        isSubmitting || isCleanupNeeded
    }

    private var isEditingLocked: Bool {
        Self.editingLocked(isSubmitting: isSubmitting, isCleanupNeeded: isCleanupNeeded)
    }

    public init(
        reference: UnverifiedReference,
        knowledgeStore: KnowledgeStore?,
        promotionService: ReferencePromotionService,
        onDismiss: @escaping () -> Void
    ) {
        self.reference = reference
        self.knowledgeStore = knowledgeStore
        self.promotionService = promotionService
        self.onDismiss = onDismiss
        _draft = State(initialValue: ReferenceVerificationDraft.initial(from: reference))
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Verify Reference")
                        .font(.headline)
                    Text("Confirm and edit real experience before promoting to verified Knowledge")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel") {
                    onDismiss()
                }
                .keyboardShortcut(.cancelAction)
                .disabled(isSubmitting || isCleanupNeeded)
            }
            .padding()
            .background(.bar)

            Divider()

            // Scrollable Content
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Error / Status Banner
                    if let errorMessage {
                        HStack(spacing: 8) {
                            Image(systemName: isCleanupNeeded ? "exclamationmark.triangle.fill" : "xmark.circle.fill")
                                .foregroundStyle(isCleanupNeeded ? .yellow : .red)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill((isCleanupNeeded ? Color.yellow : Color.red).opacity(0.12))
                        )
                    }

                    // Read-only context
                    readOnlyContextSection

                    Divider()

                    // Editable content
                    Group {
                        switch draft {
                        case .star:
                            starEditorSection
                        case .answer:
                            answerEditorSection
                        }
                    }
                    .disabled(isEditingLocked)

                    Divider()

                    // Confirmation Checkbox
                    confirmationSection
                        .disabled(isEditingLocked)
                }
                .padding()
            }

            Divider()

            // Bottom Action Bar
            HStack {
                if isCleanupNeeded {
                    Text("Verified in Matrix; Reference status needs repair")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if !draft.isConfirmed {
                    Text("Check confirmation to enable verification")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Cancel") {
                    onDismiss()
                }
                .disabled(isSubmitting || isCleanupNeeded)

                if isCleanupNeeded {
                    Button("Retry status update") {
                        retryStatus()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isSubmitting)
                } else {
                    Button("Verify & Promote") {
                        submitPromotion()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.isConfirmed || isSubmitting)
                }
            }
            .padding()
            .background(.bar)
        }
        .frame(minWidth: 720, idealWidth: 780, minHeight: 620, idealHeight: 720)
    }

    // MARK: - Read-Only Context Section

    private var readOnlyContextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("READ-ONLY CONTEXT")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)

            // Original Question
            VStack(alignment: .leading, spacing: 2) {
                Text("Original Question:")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Text(reference.originalQuestion)
                    .font(.callout)
                    .textSelection(.enabled)
            }

            // Reference Status & Profile Metadata
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Status:")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Text(reference.status.rawValue.capitalized)
                        .font(.caption)
                }

                if let name = reference.profileName, !name.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Profile:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(name)
                            .font(.caption)
                    }
                }

                if let company = reference.company, !company.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Company:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(company)
                            .font(.caption)
                    }
                }

                if let role = reference.roleTitle, !role.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Role:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text(role)
                            .font(.caption)
                    }
                }
            }

            // Sources and Boundaries Context (Clearly labeled as current KnowledgeStore truth)
            VStack(alignment: .leading, spacing: 6) {
                Text("CURRENT KNOWLEDGE & BOUNDARIES (AUTHORITATIVE):")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)

                if reference.sourceKnowledgeItemIDs.isEmpty && reference.sourceBoundaryItemIDs.isEmpty {
                    Text("None recorded.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(reference.sourceKnowledgeItemIDs, id: \.self) { sourceID in
                        let isBoundary = reference.sourceBoundaryItemIDs.contains(sourceID)
                        sourceItemRow(sourceID: sourceID, isBoundary: isBoundary)
                    }
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.06)))
        }
    }

    private func sourceItemRow(sourceID: String, isBoundary: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: isBoundary ? "shield.fill" : "bookmark.fill")
                    .font(.caption2)
                    .foregroundStyle(isBoundary ? .orange : .blue)

                if let item = knowledgeStore?.index.byID[sourceID] {
                    Text("\(item.title) (\(sourceID))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                } else {
                    Text("Source no longer available (\(sourceID))")
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                }
            }

            // Show current boundary text if this source has boundaries in current KnowledgeStore
            if let item = knowledgeStore?.index.byID[sourceID], !item.boundaries.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current Boundaries:")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.orange)
                    ForEach(item.boundaries, id: \.self) { b in
                        Text("• \(b)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, 18)
            }
        }
    }

    // MARK: - STAR Editor Section

    private var starEditorSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("EDITABLE STAR EXPERIENCE")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)

            // Title
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Title")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(starTitle.count)/\(ReferenceValidator.maxTitleChars)")
                        .font(.caption2)
                        .foregroundStyle(starTitle.count > ReferenceValidator.maxTitleChars ? .red : .secondary)
                }
                TextField("Title", text: Binding(
                    get: { starTitle },
                    set: { updateStarField(\.title, value: $0) }
                ))
                .textFieldStyle(.roundedBorder)
            }

            // Situation
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Situation (Evidence Fact)")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(starSituation.count)/\(ReferenceValidator.maxSTARFieldChars)")
                        .font(.caption2)
                        .foregroundStyle(starSituation.count > ReferenceValidator.maxSTARFieldChars ? .red : .secondary)
                }
                TextEditor(text: Binding(
                    get: { starSituation },
                    set: { updateStarField(\.situation, value: $0) }
                ))
                .font(.callout)
                .frame(minHeight: 65, maxHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            }

            // Task
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Task (Evidence Fact)")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(starTask.count)/\(ReferenceValidator.maxSTARFieldChars)")
                        .font(.caption2)
                        .foregroundStyle(starTask.count > ReferenceValidator.maxSTARFieldChars ? .red : .secondary)
                }
                TextEditor(text: Binding(
                    get: { starTask },
                    set: { updateStarField(\.task, value: $0) }
                ))
                .font(.callout)
                .frame(minHeight: 65, maxHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            }

            // Action
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Action (Evidence Fact)")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(starAction.count)/\(ReferenceValidator.maxSTARFieldChars)")
                        .font(.caption2)
                        .foregroundStyle(starAction.count > ReferenceValidator.maxSTARFieldChars ? .red : .secondary)
                }
                TextEditor(text: Binding(
                    get: { starAction },
                    set: { updateStarField(\.action, value: $0) }
                ))
                .font(.callout)
                .frame(minHeight: 80, maxHeight: 150)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            }

            // Result
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Result (Outcome Fact)")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(starResult.count)/\(ReferenceValidator.maxSTARFieldChars)")
                        .font(.caption2)
                        .foregroundStyle(starResult.count > ReferenceValidator.maxSTARFieldChars ? .red : .secondary)
                }
                TextEditor(text: Binding(
                    get: { starResult },
                    set: { updateStarField(\.result, value: $0) }
                ))
                .font(.callout)
                .frame(minHeight: 65, maxHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            }
        }
    }

    // MARK: - Answer Editor Section

    private var answerEditorSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("EDITABLE ANSWER WORDING")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)

            // Title
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Title")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(answerTitle.count)/\(ReferenceValidator.maxTitleChars)")
                        .font(.caption2)
                        .foregroundStyle(answerTitle.count > ReferenceValidator.maxTitleChars ? .red : .secondary)
                }
                TextField("Title", text: Binding(
                    get: { answerTitle },
                    set: { updateAnswerField(\.title, value: $0) }
                ))
                .textFieldStyle(.roundedBorder)
            }

            // Verified Wording
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Verified Wording (Evidence Fact)")
                        .font(.caption.bold())
                    Spacer()
                    Text("\(answerWording.count)/\(ReferenceValidator.maxAnswerChars)")
                        .font(.caption2)
                        .foregroundStyle(answerWording.count > ReferenceValidator.maxAnswerChars ? .red : .secondary)
                }
                TextEditor(text: Binding(
                    get: { answerWording },
                    set: { updateAnswerField(\.verifiedWording, value: $0) }
                ))
                .font(.callout)
                .frame(minHeight: 140, maxHeight: 260)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
            }
        }
    }

    // MARK: - Confirmation Section

    private var confirmationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CONFIRMATION")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)

            switch draft {
            case .star(let star):
                Toggle(isOn: Binding(
                    get: { star.isConfirmed },
                    set: { newValue in
                        guard !isEditingLocked else { return }
                        if case .star(var s) = draft {
                            s.isConfirmed = newValue
                            draft = .star(s)
                        }
                    }
                )) {
                    Text("I confirm that the edited version describes an experience that actually happened.")
                        .font(.callout.weight(.medium))
                }
                .toggleStyle(.checkbox)

            case .answer(let answer):
                Toggle(isOn: Binding(
                    get: { answer.isConfirmed },
                    set: { newValue in
                        guard !isEditingLocked else { return }
                        if case .answer(var a) = draft {
                            a.isConfirmed = newValue
                            draft = .answer(a)
                        }
                    }
                )) {
                    Text("I confirm that the edited wording reflects my real working method or experience.")
                        .font(.callout.weight(.medium))
                }
                .toggleStyle(.checkbox)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(draft.isConfirmed ? Color.green.opacity(0.08) : Color.orange.opacity(0.08))
        )
    }

    // MARK: - Field Accessors & Mutation Helpers

    private var starTitle: String {
        if case .star(let s) = draft { return s.title }
        return ""
    }

    private var starSituation: String {
        if case .star(let s) = draft { return s.situation }
        return ""
    }

    private var starTask: String {
        if case .star(let s) = draft { return s.task }
        return ""
    }

    private var starAction: String {
        if case .star(let s) = draft { return s.action }
        return ""
    }

    private var starResult: String {
        if case .star(let s) = draft { return s.result }
        return ""
    }

    private var answerTitle: String {
        if case .answer(let a) = draft { return a.title }
        return ""
    }

    private var answerWording: String {
        if case .answer(let a) = draft { return a.verifiedWording }
        return ""
    }

    private func updateStarField(_ keyPath: WritableKeyPath<VerifiedSTARDraft, String>, value: String) {
        guard !isEditingLocked else { return }
        if case .star(var s) = draft {
            if s[keyPath: keyPath] != value {
                s[keyPath: keyPath] = value
                s.isConfirmed = false
                draft = .star(s)
            }
        }
    }

    private func updateAnswerField(_ keyPath: WritableKeyPath<VerifiedAnswerDraft, String>, value: String) {
        guard !isEditingLocked else { return }
        if case .answer(var a) = draft {
            if a[keyPath: keyPath] != value {
                a[keyPath: keyPath] = value
                a.isConfirmed = false
                draft = .answer(a)
            }
        }
    }

    // MARK: - Actions

    private func submitPromotion() {
        guard !isEditingLocked else { return }
        guard draft.isConfirmed else {
            errorMessage = "Please confirm the draft before verifying."
            return
        }
        let submittedDraft = draft
        isSubmitting = true
        errorMessage = nil

        Task {
            let result = await promotionService.promote(referenceID: reference.id, draft: submittedDraft)
            switch result {
            case .success, .alreadyPromoted:
                onDismiss()
            case .statusCleanupNeeded(_, _, let error):
                draft = submittedDraft
                isCleanupNeeded = true
                errorMessage = "Verified in Matrix; Reference status needs repair: \(error)"
            case .failed(let error):
                errorMessage = error
            }
            isSubmitting = false
        }
    }

    private func retryStatus() {
        isSubmitting = true
        errorMessage = nil

        Task {
            let result = await promotionService.retryStatusUpdate(referenceID: reference.id)
            switch result {
            case .success, .alreadyPromoted:
                onDismiss()
            case .statusCleanupNeeded(_, _, let error):
                isCleanupNeeded = true
                errorMessage = "Verified in Matrix; Reference status needs repair: \(error)"
            case .failed(let error):
                errorMessage = error
            }
            isSubmitting = false
        }
    }
}
