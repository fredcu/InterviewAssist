import SwiftUI

/// Right pane of the Interview Profiles window: edit one profile's name/company/role,
/// its stored JD, the locally-derived (and user-editable) compact role context, and which
/// Matrix items this interview should emphasize.
struct InterviewProfileEditorView: View {
    @Binding var draft: InterviewProfile
    let knowledgeItems: [KnowledgeItem]
    let isActiveProfile: Bool
    var matchedScores: [String: Int] = [:]

    let onAnalyze: () -> Void
    let onSave: () -> Void
    let onSaveAndActivate: () -> Void

    /// TextEditor needs a single string; role context is stored as discrete lines.
    private var roleContextText: Binding<String> {
        Binding(
            get: { draft.roleContextLines.joined(separator: "\n") },
            set: { newValue in
                draft.roleContextLines = newValue
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isActiveProfile {
                    Label("Active Interview", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.callout)
                }

                Group {
                    Text("Profile Name").font(.caption.bold())
                    TextField("e.g. Monday - Warehouse Manager", text: $draft.name)
                        .textFieldStyle(.roundedBorder)
                }

                HStack(alignment: .top, spacing: 12) {
                    Group {
                        Text("Company").font(.caption.bold())
                        TextField("Company", text: $draft.company)
                            .textFieldStyle(.roundedBorder)
                    }
                    .frame(maxWidth: .infinity)
                    Group {
                        Text("Role Title").font(.caption.bold())
                        TextField("Role Title", text: $draft.roleTitle)
                            .textFieldStyle(.roundedBorder)
                    }
                    .frame(maxWidth: .infinity)
                }

                Group {
                    Text("Full Job Description").font(.caption.bold())
                    Text("Stored locally as source material only — never sent to the model wholesale.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $draft.fullJobDescription)
                        .font(.system(.callout, design: .monospaced))
                        .frame(minHeight: 140)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                }

                Button("Analyse JD Locally", action: onAnalyze)
                    .disabled(draft.fullJobDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Group {
                    Text("Role Context").font(.caption.bold())
                    Text("Extractive lines from the JD — job-side information, editable before saving.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    TextEditor(text: roleContextText)
                        .font(.callout)
                        .frame(minHeight: 90)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                }

                Group {
                    Text("Interview Notes").font(.caption.bold())
                    TextEditor(text: $draft.interviewNotes)
                        .font(.callout)
                        .frame(minHeight: 60)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                }

                Group {
                    Text("Matrix Item Emphasis").font(.caption.bold())
                    Text("Relevance only — never personal evidence. Boundary items are excluded here.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    ProfileItemSelectorView(
                        items: knowledgeItems,
                        focusItemIDs: $draft.focusItemIDs,
                        supportingItemIDs: $draft.supportingItemIDs,
                        matchedScores: matchedScores
                    )
                    .frame(minHeight: 220)
                }

                HStack {
                    Button("Save", action: onSave)
                    Button("Save & Activate", action: onSaveAndActivate)
                        .buttonStyle(.borderedProminent)
                    Spacer()
                }
            }
            .padding(16)
        }
    }
}
