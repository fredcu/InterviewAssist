import SwiftUI

/// Display mode for ReferenceDetailView: compact overlay or full knowledge manager.
public enum ReferenceDetailMode: Sendable {
    case overlay
    case manager
}

/// Read-only detail view for an unverified or promoted reference, reusable in Overlay and Knowledge Manager.
public struct ReferenceDetailView: View {
    public let reference: UnverifiedReference
    public let mode: ReferenceDetailMode
    public let knowledgeStore: KnowledgeStore?
    public let matrixStore: MatrixStore?
    public let isLiveRunning: Bool
    public let isBusy: Bool
    public let isWritable: Bool
    public let onVerify: (() -> Void)?
    public let onDelete: (() -> Void)?

    private static let detailedDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    public init(
        reference: UnverifiedReference,
        mode: ReferenceDetailMode = .overlay,
        knowledgeStore: KnowledgeStore? = nil,
        matrixStore: MatrixStore? = nil,
        isLiveRunning: Bool = false,
        isBusy: Bool = false,
        isWritable: Bool = true,
        onVerify: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil
    ) {
        self.reference = reference
        self.mode = mode
        self.knowledgeStore = knowledgeStore
        self.matrixStore = matrixStore
        self.isLiveRunning = isLiveRunning
        self.isBusy = isBusy
        self.isWritable = isWritable
        self.onVerify = onVerify
        self.onDelete = onDelete
    }

    public static func bannerText(for status: ReferenceStatus) -> String {
        switch status {
        case .unverified:
            return "UNVERIFIED — AI-generated from verified background — for preparation only"
        case .promoted:
            return "A verified edited version exists in Knowledge.\nThis view shows the original AI-generated reference draft."
        }
    }

    public var body: some View {
        switch mode {
        case .overlay:
            overlayContent
        case .manager:
            managerContent
        }
    }

    // MARK: - Overlay Compact Presentation

    private var overlayContent: some View {
        let isPromoted = reference.status == .promoted
        let bannerIcon = isPromoted ? "info.circle" : "exclamationmark.shield"
        let bannerColor: Color = isPromoted ? .blue : .orange
        let bannerText = Self.bannerText(for: reference.status)

        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // Persistent warning banner
                HStack(spacing: 6) {
                    Image(systemName: bannerIcon)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(bannerColor)
                    Text(bannerText)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(bannerColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(bannerColor.opacity(0.12))
                )

                // Original Question
                VStack(alignment: .leading, spacing: 3) {
                    Text("QUESTION")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(reference.originalQuestion)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                // Reference Answer
                VStack(alignment: .leading, spacing: 3) {
                    Text("REFERENCE ANSWER")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(reference.referenceAnswer)
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                }

                // STAR components if present
                if let star = reference.star {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("STAR BREAKDOWN")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.tertiary)

                        starBlock(label: "Situation", content: star.situation)
                        starBlock(label: "Task", content: star.task)
                        starBlock(label: "Action", content: star.action)
                        starBlock(label: "Result", content: star.result)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .frame(maxHeight: 220)
    }

    // MARK: - Knowledge Manager Full Presentation

    private var managerContent: some View {
        let isPromoted = reference.status == .promoted
        let bannerIcon = isPromoted ? "info.circle" : "exclamationmark.shield"
        let bannerColor: Color = isPromoted ? .blue : .orange
        let bannerText = Self.bannerText(for: reference.status)

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Persistent warning banner
                HStack(spacing: 8) {
                    Image(systemName: bannerIcon)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(bannerColor)
                    Text(bannerText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(bannerColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(bannerColor.opacity(0.12))
                )

                // Actions header: Verify / Repair and Delete Reference
                HStack(spacing: 12) {
                    let linkState = ReferencePromotionService.linkState(
                        for: reference,
                        matrix: matrixStore?.matrix,
                        knowledgeStore: knowledgeStore
                    )

                    switch linkState {
                    case .verifiedExists:
                        Label("Verified edited version exists in Knowledge", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)

                    case .verifiedMissing:
                        Label("Verified item missing", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.red)

                    case .unverified:
                        let blockedReason = ReferencePromotionService.verifyBlockedReason(
                            isLiveRunning: isLiveRunning,
                            matrixStore: matrixStore,
                            isReferenceBusy: isBusy,
                            isPromoting: false,
                            isWritable: isWritable
                        )

                        HStack(spacing: 8) {
                            Button("Verify") {
                                onVerify?()
                            }
                            .disabled(blockedReason != nil || isBusy || !isWritable)

                            if let blockedReason {
                                Text(blockedReason)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer()

                    if let onDelete {
                        Button("Delete Reference", role: .destructive) {
                            onDelete()
                        }
                        .disabled(isBusy || !isWritable)
                    }
                }
                .padding(.vertical, 2)

                Divider()

                // Title
                VStack(alignment: .leading, spacing: 4) {
                    Text("TITLE")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(reference.title)
                        .font(.title3.weight(.bold))
                        .textSelection(.enabled)
                }

                // Original Question
                VStack(alignment: .leading, spacing: 4) {
                    Text("ORIGINAL QUESTION")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(reference.originalQuestion)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                }

                // Associated Questions (if any)
                if !reference.associatedQuestions.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ASSOCIATED QUESTIONS")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.tertiary)
                        ForEach(reference.associatedQuestions, id: \.self) { q in
                            Text("• \(q)")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                }

                // Reference Answer
                VStack(alignment: .leading, spacing: 4) {
                    Text("REFERENCE ANSWER")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                    Text(reference.referenceAnswer)
                        .font(.body)
                        .textSelection(.enabled)
                }

                // STAR components if present
                if let star = reference.star {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("STAR BREAKDOWN")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.tertiary)

                        starBlock(label: "Situation", content: star.situation)
                        starBlock(label: "Task", content: star.task)
                        starBlock(label: "Action", content: star.action)
                        starBlock(label: "Result", content: star.result)
                    }
                }

                Divider()

                // Provenance and Metadata grid
                VStack(alignment: .leading, spacing: 10) {
                    Text("METADATA")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        GridRow {
                            Text("Status:").font(.caption).foregroundStyle(.secondary)
                            Text(ReferenceManagerFilter.statusBadge(for: reference.status)).font(.caption.bold())
                        }
                        GridRow {
                            Text("Kind:").font(.caption).foregroundStyle(.secondary)
                            Text(reference.kind.rawValue.uppercased()).font(.caption)
                        }
                        GridRow {
                            Text("Primary Route:").font(.caption).foregroundStyle(.secondary)
                            Text(reference.route.primary.rawValue).font(.caption)
                        }
                        GridRow {
                            Text("Secondary Routes:").font(.caption).foregroundStyle(.secondary)
                            Text(reference.route.secondary.isEmpty ? "None" : reference.route.secondary.map(\.rawValue).joined(separator: ", ")).font(.caption)
                        }
                        GridRow {
                            Text("Gap Reason:").font(.caption).foregroundStyle(.secondary)
                            Text(reference.gapReason.rawValue).font(.caption)
                        }
                        GridRow {
                            Text("Occurrences:").font(.caption).foregroundStyle(.secondary)
                            Text("\(reference.occurrenceCount)").font(.caption)
                        }
                        GridRow {
                            Text("Created:").font(.caption).foregroundStyle(.secondary)
                            Text(Self.detailedDateFormatter.string(from: reference.createdAt)).font(.caption)
                        }
                        GridRow {
                            Text("Updated:").font(.caption).foregroundStyle(.secondary)
                            Text(Self.detailedDateFormatter.string(from: reference.updatedAt)).font(.caption)
                        }
                        GridRow {
                            Text("Last Seen:").font(.caption).foregroundStyle(.secondary)
                            Text(Self.detailedDateFormatter.string(from: reference.lastSeenAt)).font(.caption)
                        }

                        if reference.profileName != nil || reference.company != nil || reference.roleTitle != nil {
                            GridRow {
                                Text("Profile Name:").font(.caption).foregroundStyle(.secondary)
                                Text(reference.profileName ?? "—").font(.caption)
                            }
                            GridRow {
                                Text("Company:").font(.caption).foregroundStyle(.secondary)
                                Text(reference.company ?? "—").font(.caption)
                            }
                            GridRow {
                                Text("Role Title:").font(.caption).foregroundStyle(.secondary)
                                Text(reference.roleTitle ?? "—").font(.caption)
                            }
                        }
                    }
                }

                Divider()

                // Source knowledge IDs
                VStack(alignment: .leading, spacing: 6) {
                    Text("SOURCE KNOWLEDGE (CURRENT SOURCE)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)

                    if reference.sourceKnowledgeItemIDs.isEmpty {
                        Text("None")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(reference.sourceKnowledgeItemIDs, id: \.self) { id in
                            Text(ReferenceManagerFilter.resolveSourceTitle(for: id, in: knowledgeStore))
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                    }
                }

                // Source boundary IDs
                VStack(alignment: .leading, spacing: 6) {
                    Text("SOURCE BOUNDARIES (CURRENT SOURCE)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)

                    if reference.sourceBoundaryItemIDs.isEmpty {
                        Text("None")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(reference.sourceBoundaryItemIDs, id: \.self) { id in
                            Text(ReferenceManagerFilter.resolveSourceTitle(for: id, in: knowledgeStore))
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func starBlock(label: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(content)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
        }
        .padding(.leading, 6)
        .overlay(
            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 2),
            alignment: .leading
        )
    }
}
