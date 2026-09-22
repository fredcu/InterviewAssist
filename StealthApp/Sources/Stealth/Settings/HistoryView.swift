import SwiftUI
import AppKit

/// Browse past sessions saved when you stop listening: a master list of sessions
/// on the left, the full speaker-labelled transcript on the right.
struct HistoryView: View {
    @ObservedObject var sessions: SessionStore
    @State private var selectedID: SessionRecord.ID?
    @State private var detailTab: DetailTab = .transcript

    private enum DetailTab: String, CaseIterable, Identifiable {
        case transcript = "Transcript"
        case replies = "Replies"
        var id: String { rawValue }
    }

    init(store: SessionStore) {
        self.sessions = store
    }

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private var selected: SessionRecord? {
        sessions.sessions.first { $0.id == selectedID }
    }

    /// "Sydney Trains — Warehouse Manager TFLE", or just the role/company alone if only one is set.
    private func identityLine(_ snapshot: SessionInterviewSnapshot) -> String {
        [snapshot.company, snapshot.roleTitle]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " — ")
    }

    var body: some View {
        HStack(spacing: 0) {
            sessionList
            Divider()
            detail
        }
        .frame(minWidth: 620, minHeight: 420)
        .onAppear {
            if selectedID == nil { selectedID = sessions.sessions.first?.id }
        }
    }

    private var sessionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Sessions")
                .font(.headline)
                .padding(12)
            if sessions.sessions.isEmpty {
                Text("No saved sessions yet.\nStop a listening session to save it here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(12)
                Spacer()
            } else {
                List(selection: $selectedID) {
                    ForEach(sessions.sessions) { session in
                        VStack(alignment: .leading, spacing: 2) {
                            if let snapshot = session.interviewSnapshot, !identityLine(snapshot).isEmpty {
                                Text(identityLine(snapshot))
                                    .font(.system(size: 13, weight: .medium))
                                    .lineLimit(1)
                                Text("\(session.title) · \(session.lineCount) lines · \(session.durationLabel)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(session.title)
                                    .font(.system(size: 13, weight: .medium))
                                Text("\(session.lineCount) lines · \(session.durationLabel)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tag(session.id)
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(width: 220)
    }

    @ViewBuilder
    private var detail: some View {
        if let session = selected {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let snapshot = session.interviewSnapshot, !identityLine(snapshot).isEmpty {
                            Text(identityLine(snapshot)).font(.headline)
                            Text(snapshot.sourceFileName).font(.caption2).foregroundStyle(.tertiary)
                        }
                        Text(session.title).font(session.interviewSnapshot == nil ? .headline : .subheadline)
                        Text("\(session.lineCount) lines · \(session.durationLabel)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(session.plainText, forType: .string)
                    } label: { Label("Copy", systemImage: "doc.on.doc") }
                    Button(role: .destructive) {
                        let toDelete = session
                        selectedID = nil
                        sessions.delete(toDelete)
                        selectedID = sessions.sessions.first?.id
                    } label: { Label("Delete", systemImage: "trash") }
                }
                .padding(12)

                if !session.suggestions.isEmpty {
                    Picker("", selection: $detailTab) {
                        ForEach(DetailTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }

                Divider()

                if detailTab == .replies && !session.suggestions.isEmpty {
                    repliesList(session)
                } else {
                    transcriptList(session)
                }
            }
            .onChange(of: selectedID) { _ in detailTab = .transcript }
        } else {
            VStack {
                Spacer()
                Text("Select a session").foregroundStyle(.secondary)
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func transcriptList(_ session: SessionRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(session.lines) { line in
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(line.speaker.rawValue)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(line.speaker == .you ? .blue : .green)
                            Text(line.clock)
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                        Text(line.content)
                            .font(.system(size: 13))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(12)
        }
    }

    /// `AI REFERENCE — UNVERIFIED` stays visibly distinct here too — archiving it must never
    /// make it look like verified personal history (see `docs/INTERVIEW_PACK_DESIGN.md` §13).
    private func repliesList(_ session: SessionRecord) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(session.suggestions) { reply in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(reply.source.label)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(reply.source == .aiReferenceUnverified ? .white : .primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    reply.source == .aiReferenceUnverified ? Color.red : Color.secondary.opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 4)
                                )
                            Text(reply.mode.label)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(Self.clockFormatter.string(from: reply.at))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                        if let question = reply.interviewerQuestion, !question.isEmpty {
                            Text(question)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        Text(reply.answer)
                            .font(.system(size: 13))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                    .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(12)
        }
    }
}
