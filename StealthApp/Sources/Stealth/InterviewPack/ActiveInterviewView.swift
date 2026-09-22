import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ActiveInterviewSummary: Equatable {
    enum Status: String {
        case none = "No Active Interview"
        case ready = "Ready"
    }

    /// With no Active Interview Pack, Reply falls back to plain global VERIFIED Matrix
    /// retrieval (Phase 6A retired the legacy Interview Profile relevance layer entirely).
    static let noPackHelperText = "Replies will use global verified Matrix fallback."

    let company: String
    let roleTitle: String
    let sourceFileName: String
    let status: Status
    let questionCount: Int
    let broadQuestionCount: Int
    let followUpCount: Int
    let warningCount: Int

    init(pack: InterviewPack) {
        company = pack.company ?? "Company not specified"
        roleTitle = pack.roleTitle ?? pack.title
        sourceFileName = pack.sourceFileName
        status = .ready
        questionCount = pack.questions.count
        broadQuestionCount = pack.broadQuestions.count
        followUpCount = (pack.questions + pack.broadQuestions).reduce(0) { $0 + $1.followUps.count }
        warningCount = pack.importWarnings.count
    }

    static func menuTitle(for pack: InterviewPack?) -> String {
        guard let pack else { return "Active Interview: None" }
        let identity = [pack.company, pack.roleTitle]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " — ")
        return "Active Interview: \(identity.isEmpty ? pack.title : identity)"
    }
}

@MainActor
final class ActiveInterviewViewModel: ObservableObject {
    @Published private(set) var importErrors: [String] = []
    @Published private(set) var actionError: String?

    let store: InterviewPackStore
    private let isRunning: () -> Bool

    init(store: InterviewPackStore, isRunning: @escaping () -> Bool) {
        self.store = store
        self.isRunning = isRunning
    }

    var activeSummary: ActiveInterviewSummary? {
        store.activePack().map(ActiveInterviewSummary.init)
    }

    @discardableResult
    func importMarkdown(_ url: URL) -> Bool {
        guard allowPackChange() else { return false }
        do {
            let result = try store.importMarkdown(url: url)
            guard let pack = result.pack else { return failImport(["The selected Markdown is not a valid interview pack."]) }
            try store.activate(packID: pack.id)
            importErrors = []
            actionError = nil
            return true
        } catch InterviewPackStoreError.parseFailed(let diagnostics) {
            return failImport(diagnostics.filter { $0.severity == .error }.map(\.message))
        } catch {
            return failImport(["The selected Markdown could not be read or saved."])
        }
    }

    @discardableResult
    func activate(_ id: UUID) -> Bool {
        guard allowPackChange() else { return false }
        do {
            try store.activate(packID: id)
            // A previous failed import must not stay attached once an unrelated valid
            // pack is activated — store load warnings are a separate concern and untouched.
            importErrors = []
            actionError = nil
            return true
        } catch {
            actionError = "The interview pack could not be activated."
            return false
        }
    }

    @discardableResult
    func deactivate() -> Bool {
        guard allowPackChange() else { return false }
        do {
            try store.deactivate()
            importErrors = []
            actionError = nil
            return true
        } catch {
            actionError = "The Active Interview could not be deactivated."
            return false
        }
    }

    @discardableResult
    func delete(_ id: UUID) -> Bool {
        if isRunning(), store.activePackID == id {
            actionError = Self.lockedMessage
            return false
        }
        do {
            try store.delete(packID: id)
            actionError = nil
            return true
        } catch {
            actionError = "The interview pack could not be deleted."
            return false
        }
    }

    static let lockedMessage = "Stop the interview before changing the Active Interview."

    private func allowPackChange() -> Bool {
        guard !isRunning() else {
            actionError = Self.lockedMessage
            return false
        }
        return true
    }

    private func failImport(_ messages: [String]) -> Bool {
        importErrors = messages.isEmpty ? ["The selected Markdown is not a valid interview pack."] : messages
        actionError = nil
        return false
    }
}

struct ActiveInterviewView: View {
    @ObservedObject private var coordinator: AppCoordinator
    @ObservedObject private var store: InterviewPackStore
    @StateObject private var model: ActiveInterviewViewModel
    @State private var pendingDelete: InterviewPack?

    init(coordinator: AppCoordinator) {
        let store = coordinator.interviewPackStore
        _coordinator = ObservedObject(wrappedValue: coordinator)
        _store = ObservedObject(wrappedValue: store)
        _model = StateObject(wrappedValue: ActiveInterviewViewModel(
            store: store,
            isRunning: { [weak coordinator] in coordinator?.isRunning ?? false }
        ))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Active Interview").font(.title2.bold())

                if let pack = store.activePack() {
                    activeCard(pack)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(ActiveInterviewSummary.Status.none.rawValue, systemImage: "circle")
                            .font(.headline)
                        Text(ActiveInterviewSummary.noPackHelperText)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                Button(store.activePack() == nil ? "Import Markdown" : "Import / Replace Markdown") {
                    chooseMarkdown()
                }
                .disabled(coordinator.isRunning)

                if coordinator.isRunning {
                    Text(ActiveInterviewViewModel.lockedMessage)
                        .font(.caption).foregroundStyle(.secondary)
                }

                messages

                Divider()
                Text("Recent Interview Packs").font(.headline)

                if store.recentPacks().isEmpty {
                    Text("No imported interview packs.").foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(store.recentPacks().prefix(8))) { pack in
                            recentRow(pack)
                            if pack.id != store.recentPacks().prefix(8).last?.id { Divider() }
                        }
                    }
                    .padding(.horizontal, 10)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
                }

                if store.activePack() != nil {
                    Button("Deactivate", role: .destructive) { _ = model.deactivate() }
                        .disabled(coordinator.isRunning)
                }
            }
            .padding(20)
        }
        .frame(minWidth: 540, minHeight: 480)
        .alert(
            "Delete this interview pack?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { pack in
            Button("Delete", role: .destructive) {
                _ = model.delete(pack.id)
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: { pack in
            Text("\"\(pack.title)\" will be permanently removed.")
        }
    }

    @ViewBuilder
    private func activeCard(_ pack: InterviewPack) -> some View {
        let summary = ActiveInterviewSummary(pack: pack)
        VStack(alignment: .leading, spacing: 8) {
            Text(summary.company).font(.headline)
            Text(summary.roleTitle).font(.title3)
            Text(summary.sourceFileName).font(.caption).foregroundStyle(.secondary)
            Label(summary.status.rawValue, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            if summary.warningCount > 0 {
                Text("\(summary.warningCount) warning\(summary.warningCount == 1 ? "" : "s")")
                    .font(.caption).foregroundStyle(.orange)
            }
            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 4) {
                countRow("Questions", summary.questionCount)
                countRow("Broad Questions", summary.broadQuestionCount)
                countRow("Follow-ups", summary.followUpCount)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
    }

    private func countRow(_ label: String, _ count: Int) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text("\(count)").monospacedDigit()
        }
    }

    private func recentRow(_ pack: InterviewPack) -> some View {
        HStack(spacing: 10) {
            Button {
                _ = model.activate(pack.id)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text([pack.company, pack.roleTitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " — "))
                        .lineLimit(1)
                    Text(pack.sourceFileName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(coordinator.isRunning || pack.id == store.activePackID)

            if pack.id == store.activePackID {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            Button(role: .destructive) { pendingDelete = pack } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .disabled(coordinator.isRunning && pack.id == store.activePackID)
            .help(coordinator.isRunning && pack.id == store.activePackID
                  ? ActiveInterviewViewModel.lockedMessage : "Delete interview pack")
        }
        .padding(.vertical, 9)
    }

    @ViewBuilder
    private var messages: some View {
        if !model.importErrors.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Import Failed").font(.headline).foregroundStyle(.red)
                ForEach(model.importErrors, id: \.self) { Text("• \($0)").font(.caption) }
            }
        }
        if let actionError = model.actionError {
            Text(actionError).font(.caption).foregroundStyle(.red)
        }
        if !store.loadWarnings.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(store.loadWarnings, id: \.self) { Text($0).font(.caption).foregroundStyle(.orange) }
            }
        }
        if let warnings = store.activePack()?.importWarnings, !warnings.isEmpty {
            DisclosureGroup("Import warnings") {
                ForEach(warnings, id: \.self) { Text("• \($0)").font(.caption) }
            }
            .font(.caption)
        }
    }

    private func chooseMarkdown() {
        let panel = NSOpenPanel()
        panel.title = "Import Interview Pack"
        panel.prompt = "Import"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "md"), UTType(filenameExtension: "markdown")].compactMap { $0 }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        _ = model.importMarkdown(url)
    }
}
