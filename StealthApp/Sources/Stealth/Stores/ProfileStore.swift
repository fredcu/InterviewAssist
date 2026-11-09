import Foundation
import Combine

/// Fred's profile (Markdown), edited in the app and sent with every reply request.
/// Lives in the app's own data folder; edits are saved ~0.5 s after typing stops.
@MainActor
final class ProfileStore: ObservableObject {
    @Published var text: String {
        didSet { scheduleSave() }
    }

    private let url: URL
    private var saveTask: Task<Void, Never>?

    nonisolated static var defaultURL: URL {
        AppFolder.root.appendingPathComponent("profile.md")
    }

    /// First run (no file yet) starts from the template, so the answer rules apply by default.
    init(url: URL = ProfileStore.defaultURL) {
        self.url = url
        text = (try? String(contentsOf: url, encoding: .utf8)) ?? Self.template
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            saveNow()
        }
    }

    /// Writes immediately; also called at quit so a last edit is never lost.
    func saveNow() {
        saveTask?.cancel()
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            DebugLog.log("PROFILE save failed: \(error.localizedDescription)")
        }
    }

    static let template = """
    # Fred Cao — Profile for Live Answers

    Source of truth for spoken answer suggestions. Never invent employers, systems, metrics, titles or authority.

    ## Answer preferences
    - Speak as Fred, first person, plain spoken English. Fred is a non-native speaker on calls with Australian / US speakers: short sentences, common words, easy to say.
    - Behavioural questions ("tell me about a time…") and hypothetical questions ("what would you do if…"): organise the answer in STAR order (situation, task, action, result) as natural spoken sentences, about 4 to 6 short ones. Never print "Situation / Task / Action / Result" labels or headings.
      - Use ONE story from "Stories" below. Never merge two events into one.
      - Hypothetical with a matching story: start with "I had something similar when…".
      - Hypothetical with no matching story: say how Fred WOULD handle it ("I'd start by…"). Do not present it as something that happened.
    - Simple factual or yes/no questions: one or two sentences, no STAR.
    - Gap question (something Fred has not done): say so plainly, then bridge to the closest real experience.

    ## Target role (edit before each interview)
    - Company:
    - Role:
    - What they care about most:
    - Stories to lead with:

    ## Candidate
    - Name, location, languages, work rights:

    ### Employment
    -

    ## Canned answers
    - Tell me about yourself:
    - Why this role:
    - Strengths / weakness:
    - Availability / rate:

    ## Stories (verified real events; use one at a time)
    ### Story 1 — title
    tags:
    - Situation, task, action, result:
    - Limit: what Fred did NOT do
    """
}
