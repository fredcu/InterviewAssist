import SwiftUI

/// Read-only inline detail view for an unverified reference in the overlay.
public struct ReferenceDetailView: View {
    public let reference: UnverifiedReference

    public init(reference: UnverifiedReference) {
        self.reference = reference
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // Persistent warning banner
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.shield")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.orange)
                    Text("UNVERIFIED — AI-generated from verified background — for preparation only")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.orange.opacity(0.12))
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
