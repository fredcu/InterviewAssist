import SwiftUI
import AppKit

/// The "Edit Profile…" window: a Markdown editor with live syntax colouring.
struct ProfileEditorView: View {
    @ObservedObject var store: ProfileStore
    /// Only read for `hasAPIKey`: the Target role sheet needs a key, so the button is disabled without one.
    @ObservedObject var coordinator: AppCoordinator
    @State private var isFillingTargetRole = false

    private var isLong: Bool { store.text.count > 40_000 }

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.store = coordinator.profile
    }

    var body: some View {
        VStack(spacing: 0) {
            MarkdownTextView(text: $store.text)
            Divider()
            HStack {
                Text("\(store.text.count) characters · saved automatically")
                    .foregroundStyle(isLong ? Color.orange : Color.secondary)
                if isLong {
                    Text("Long profiles are sent with every reply — trim if replies feel slow.")
                        .foregroundStyle(.orange)
                }
                Spacer()
                // Paste a job description and let the model fill the `## Target role` block.
                Button("Target role") { isFillingTargetRole = true }
                    .disabled(!coordinator.hasAPIKey)
                    .help("Fill Target role from a pasted job description")
            }
            .font(.caption)
            .padding(8)
        }
        .frame(minWidth: 520, idealWidth: 680, minHeight: 480, idealHeight: 680)
        .sheet(isPresented: $isFillingTargetRole) {
            TargetRoleSheet(store: store)
        }
    }
}

/// The job-description box behind the **Target role** button: paste, generate, done. The profile is
/// changed only on success (one sheet-level error line otherwise), so a failed or empty reply never
/// loses what the user typed.
private struct TargetRoleSheet: View {
    @ObservedObject var store: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var jobDescription = ""
    @State private var isGenerating = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextEditor(text: $jobDescription)
                .font(.system(size: 12))
            if let failure {
                Text(failure)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isGenerating ? "Generating…" : "Generate", action: generate)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isGenerating || jobDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(minWidth: 520, idealWidth: 600, minHeight: 320, idealHeight: 380)
    }

    private func generate() {
        guard !isGenerating else { return }
        isGenerating = true
        failure = nil
        let description = jobDescription
        let profile = store.text
        Task {
            // The same key path the services use; the button is only enabled while one is stored.
            let apiKey = await Task.detached { KeychainStore.load() }.value
            guard let apiKey else {
                isGenerating = false
                failure = "No API key stored."
                return
            }
            let result = await TargetRoleFiller.fill(
                jobDescription: description,
                storyTitles: TargetRoleFiller.storyTitles(in: profile),
                apiKey: apiKey)
            isGenerating = false
            switch result {
            case .success(let raw):
                store.text = TargetRoleFiller.applying(raw, to: store.text)
                dismiss()
            case .failure:
                failure = "Couldn't generate — try again."
            }
        }
    }
}

/// Plain-text `NSTextView` (undo, find, spell check) that colours Markdown as you type.
/// The text stays raw Markdown; only attributes change.
struct MarkdownTextView: NSViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let textView = scroll.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.allowsUndo = true
        textView.isRichText = false
        // Smart quotes / dashes / replacement would rewrite Markdown characters.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.string = text
        MarkdownHighlighter.apply(to: textView)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let textView = scroll.documentView as! NSTextView
        // Typing already keeps both sides equal; this only fires for an outside change.
        if textView.string != text {
            textView.string = text
            MarkdownHighlighter.apply(to: textView)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownTextView
        init(_ parent: MarkdownTextView) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            // Restyling during IME composition (e.g. typing Chinese) would break the marked text.
            if !textView.hasMarkedText() { MarkdownHighlighter.apply(to: textView) }
        }
    }
}

/// Regex-based Markdown colouring. Later rules paint over earlier ones.
enum MarkdownHighlighter {
    private static let body = NSFont.systemFont(ofSize: 13)
    private static let bold = NSFont.boldSystemFont(ofSize: 13)
    private static let mono = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)

    private static func rule(_ pattern: String, _ attributes: [NSAttributedString.Key: Any])
        -> (regex: NSRegularExpression, attributes: [NSAttributedString.Key: Any]) {
        (try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]), attributes)
    }

    private static let rules = [
        rule(#"^\s*(?:[-*]|\d+\.)\s"#, [.foregroundColor: NSColor.systemOrange, .font: bold]),
        rule(#"\*\*[^*\n]+\*\*"#, [.font: bold]),
        rule(#"`[^`\n]+`"#, [.font: mono, .foregroundColor: NSColor.systemPink]),
        rule(#"^\s*(?:- )?(?:tags|Limits?):.*$"#, [.foregroundColor: NSColor.secondaryLabelColor]),
        rule(#"^### .*$"#, [.font: NSFont.boldSystemFont(ofSize: 14), .foregroundColor: NSColor.systemTeal]),
        rule(#"^## .*$"#, [.font: NSFont.boldSystemFont(ofSize: 16), .foregroundColor: NSColor.controlAccentColor]),
        rule(#"^# .*$"#, [.font: NSFont.boldSystemFont(ofSize: 20), .foregroundColor: NSColor.controlAccentColor]),
    ]

    static func apply(to textView: NSTextView) {
        guard let storage = textView.textStorage else { return }
        let full = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: body, .foregroundColor: NSColor.textColor], range: full)
        for rule in rules {
            rule.regex.enumerateMatches(in: storage.string, range: full) { match, _, _ in
                if let range = match?.range { storage.addAttributes(rule.attributes, range: range) }
            }
        }
        storage.endEditing()
        // New typing continues in the body style until the next pass restyles it.
        textView.typingAttributes = [.font: body, .foregroundColor: NSColor.textColor]
    }
}
