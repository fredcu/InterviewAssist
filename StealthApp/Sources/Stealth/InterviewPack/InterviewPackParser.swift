import Foundation
import CryptoKit

/// One structural finding from `InterviewPackParser`. Severity is fixed per code (see
/// `Code.severity`) so the same source always produces the same verdict.
public struct InterviewPackDiagnostic: Sendable, Equatable {
    public enum Severity: String, Sendable {
        /// Any error means no pack is produced — nothing is stored or activated.
        case error
        /// The pack is still produced; the affected fragment is skipped or kept as noted.
        case warning
    }

    public enum Code: String, Sendable {
        // Fatal: the pack would be missing or mislabel prepared content.
        case invalidEncoding
        case noPrimaryQuestions
        case malformedQuestionHeading
        case duplicateQuestionID
        case missingSpokenAnswer
        case duplicateStoryID
        // Warnings: the rest of the pack is still trustworthy.
        case emptyFollowUpAnswer
        case emptyQuickAnswer
        case emptyStoryEvidence
        case duplicateQuickAnswerID
        case malformedMetadata
        case unresolvedEvidenceLink
        case unrecognisedContent
        case unrecognisedSection

        public var severity: Severity {
            switch self {
            case .invalidEncoding, .noPrimaryQuestions, .malformedQuestionHeading,
                 .duplicateQuestionID, .missingSpokenAnswer, .duplicateStoryID:
                return .error
            default:
                return .warning
            }
        }
    }

    public let code: Code
    /// 1-based source line, when the finding has one.
    public let line: Int?
    public let message: String

    public var severity: Severity { code.severity }
}

public struct InterviewPackParseResult: Sendable {
    /// `nil` exactly when `diagnostics` contains an error.
    public let pack: InterviewPack?
    public let diagnostics: [InterviewPackDiagnostic]

    public var errors: [InterviewPackDiagnostic] { diagnostics.filter { $0.severity == .error } }
    public var warnings: [InterviewPackDiagnostic] { diagnostics.filter { $0.severity == .warning } }
}

/// Deterministic, offline parser for the existing FINAL interview Markdown style. No YAML,
/// no LLM, no network. Recognised `##` sections: `Q<n>. <title>`, `Core STAR Library`,
/// `Technical Quick Answers`, `Do Not Overclaim`, `<n>-Minute Interview Timing`. The
/// preamble (before the first `##`) supplies the `#` title and optional `**Company:**` /
/// `**Role:**` lines; nothing else is inferred. Thematic breaks (`---`) are separators,
/// never answer text.
public enum InterviewPackParser {
    public static func fingerprint(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public static func parse(
        _ data: Data,
        sourceFileName: String,
        packID: UUID = UUID(),
        importedAt: Date = Date()
    ) -> InterviewPackParseResult {
        var parser = Run()
        let pack = parser.run(data, sourceFileName: sourceFileName, packID: packID, importedAt: importedAt)
        return InterviewPackParseResult(pack: pack, diagnostics: parser.diagnostics)
    }

    // MARK: - Implementation

    private struct Line {
        let number: Int
        let text: String
    }

    private struct Block {
        let heading: String
        let line: Int
        let body: [Line]
    }

    private static let questionLabels = ["likely variants", "panel is listening for", "primary evidence", "backup"]
    /// Valid FINAL-pack `##` sections with no runtime item in Phase 1; skipped without warning.
    private static let auxiliarySections: Set = ["focus capability coverage", "panel lens", "questions to ask the panel", "high-probability panel questions"]
    /// Preparation header, e.g. `## InterviewAssist FINAL Training Pack - 23 Sep 2026`.
    private static let trainingPackHeaderPrefix = "interviewassist final training pack"
    private static let storyReference = try! Regex(#"^(Reserve\s+STAR(?:\s+\d+)?|STAR\s+\d+)\b"#)
    private static let storyHeading = try! Regex(#"^(Reserve\s+STAR(?:\s+\d+)?|STAR\s+\d+)\s*[-–—]\s*(\S.*)$"#)

    private struct Run {
        var diagnostics: [InterviewPackDiagnostic] = []

        mutating func report(_ code: InterviewPackDiagnostic.Code, line: Int?, _ message: String) {
            diagnostics.append(InterviewPackDiagnostic(code: code, line: line, message: message))
        }

        mutating func run(_ data: Data, sourceFileName: String, packID: UUID, importedAt: Date) -> InterviewPack? {
            guard var text = String(data: data, encoding: .utf8) else {
                report(.invalidEncoding, line: nil, "File is not UTF-8 text.")
                return nil
            }
            if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
            text = text.replacingOccurrences(of: "\r\n", with: "\n")
            let lines = text.components(separatedBy: "\n").enumerated().map { Line(number: $0.offset + 1, text: $0.element) }

            let (preamble, sections) = split(lines, level: 2)

            var title: String?
            var company: String?
            var roleTitle: String?
            for line in preamble {
                if title == nil, let heading = headingText(line.text, level: 1) {
                    title = heading
                } else if let (label, value) = metadataLine(line.text), !value.isEmpty {
                    switch label.lowercased() {
                    case "company" where company == nil: company = value
                    case "role" where roleTitle == nil: roleTitle = value
                    default: break
                    }
                }
            }
            // Without explicit metadata, `# Company - Role` supplies both, but only when the
            // H1 splits on exactly one " - "; anything else (e.g. a "- FINAL" suffix) stays nil.
            // If either **Company:** or **Role:** is explicit, nothing is inferred: a partial
            // explicit value may disagree with the H1, so the missing field stays nil.
            if company == nil, roleTitle == nil, let title {
                let parts = title.components(separatedBy: " - ").map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty {
                    company = parts[0]
                    roleTitle = parts[1]
                }
            }

            var questions: [InterviewPackQuestion] = []
            var quickAnswers: [InterviewPackQuickAnswer] = []
            var usedQuickAnswerIDs = Set<String>()
            var stories: [InterviewPackStory] = []
            var boundaries: [String] = []
            var timing: [String] = []

            for section in sections {
                let key = section.heading.lowercased()
                if let (id, questionTitle) = questionHeading(section.heading) {
                    if questions.contains(where: { $0.id == id }) {
                        report(.duplicateQuestionID, line: section.line, "Duplicate question ID \(id).")
                        continue
                    }
                    if let question = parseQuestion(id: id, title: questionTitle, section) {
                        questions.append(question)
                    }
                } else if isQuestionLike(section.heading) {
                    report(.malformedQuestionHeading, line: section.line, "Question heading must look like `## Q01. Title`: \(section.heading)")
                } else if key == "core star library" {
                    parseStories(section, into: &stories)
                } else if key == "technical quick answers" {
                    parseQuickAnswers(section, into: &quickAnswers, used: &usedQuickAnswerIDs)
                } else if key == "do not overclaim" {
                    boundaries += bullets(section)
                } else if key.hasSuffix("interview timing") {
                    timing += bullets(section)
                } else if InterviewPackParser.auxiliarySections.contains(key) || key.hasPrefix(InterviewPackParser.trainingPackHeaderPrefix) {
                    continue // Valid FINAL-pack section with no runtime role yet.
                } else {
                    report(.unrecognisedSection, line: section.line, "Section `## \(section.heading)` is not part of the pack format and was ignored.")
                }
            }

            if questions.isEmpty, !diagnostics.contains(where: { $0.severity == .error }) {
                report(.noPrimaryQuestions, line: nil, "No `## Q01. ...` questions found.")
            }

            let storyIDs = Set(stories.map(\.id))
            for question in questions {
                for (label, value) in [("Primary evidence", question.primaryEvidence), ("Backup", question.backupEvidence)] {
                    guard let value, let match = try? InterviewPackParser.storyReference.prefixMatch(in: value),
                          let reference = match.output[1].substring.map({ collapseWhitespace(String($0)) }),
                          !storyIDs.contains(reference) else { continue }
                    report(.unresolvedEvidenceLink, line: nil, "\(question.id) \(label) links \(reference), which is not in the Core STAR Library.")
                }
            }

            guard !diagnostics.contains(where: { $0.severity == .error }) else { return nil }

            return InterviewPack(
                id: packID,
                title: title ?? (sourceFileName as NSString).deletingPathExtension,
                company: company,
                roleTitle: roleTitle,
                primaryQuestions: questions,
                quickAnswers: quickAnswers,
                starStories: stories,
                globalBoundaries: boundaries,
                timingGuidance: timing,
                sourceFileName: sourceFileName,
                sourceFingerprint: InterviewPackParser.fingerprint(of: data),
                importedAt: importedAt
            )
        }

        // MARK: Sections

        mutating func parseQuestion(id: String, title: String, _ section: Block) -> InterviewPackQuestion? {
            let (header, subsections) = split(section.body, level: 3)

            var fields: [String: String] = [:]
            for line in header {
                let text = line.text.trimmingCharacters(in: .whitespaces)
                if isBlank(text) { continue }
                if let (label, value) = metadataLine(text), InterviewPackParser.questionLabels.contains(label.lowercased()) {
                    let key = label.lowercased()
                    if fields[key] != nil {
                        report(.malformedMetadata, line: line.number, "\(id): duplicate **\(label):** line ignored; the first one is kept.")
                    } else if value.isEmpty {
                        report(.malformedMetadata, line: line.number, "\(id): **\(label):** has no value.")
                    } else {
                        fields[key] = value
                    }
                } else if InterviewPackParser.questionLabels.contains(where: { text.lowercased().hasPrefix("**" + $0) }) {
                    report(.malformedMetadata, line: line.number, "\(id): metadata line must look like `**Label:** value`: \(text)")
                } else {
                    report(.unrecognisedContent, line: line.number, "\(id): text before `### Spoken answer` is not a known metadata line and was ignored.")
                }
            }

            var spokenAnswer: String?
            var followUps: [InterviewPackFollowUp]?
            for subsection in subsections {
                switch subsection.heading.lowercased() {
                case "spoken answer" where spokenAnswer == nil:
                    spokenAnswer = paragraphs(subsection.body)
                case "likely follow-ups" where followUps == nil:
                    var slot = 0
                    followUps = parseFollowUps(subsection.body, parentID: id, slot: &slot)
                default:
                    report(.unrecognisedSection, line: subsection.line, "\(id): `### \(subsection.heading)` is not part of a question and was ignored.")
                }
            }

            guard let spokenAnswer, !spokenAnswer.isEmpty else {
                report(.missingSpokenAnswer, line: section.line, "\(id) has no `### Spoken answer` text.")
                return nil
            }

            let variants = fields["likely variants"].map {
                $0.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            } ?? []

            return InterviewPackQuestion(
                id: id,
                title: title,
                likelyVariants: variants,
                panelListeningFor: fields["panel is listening for"],
                primaryEvidence: fields["primary evidence"],
                backupEvidence: fields["backup"],
                spokenAnswer: spokenAnswer,
                followUps: followUps ?? []
            )
        }

        /// Every bold-only line (`**Question?**`) starts a follow-up; its answer runs to the
        /// next bold-only line or the end of `lines` (the caller already cut at the next
        /// heading). A bold-only line ending in `:` is a label inside an answer, not a
        /// question. Empty answers are dropped with a warning but still consume their
        /// `F<nn>` slot, so fixing one never renumbers its siblings. `slot` is the last
        /// number already used under `parentID`, so several blocks share one sequence.
        mutating func parseFollowUps(_ lines: [Line], parentID: String, slot index: inout Int) -> [InterviewPackFollowUp] {
            var result: [InterviewPackFollowUp] = []
            var current: (question: String, line: Int, body: [Line])?

            func flush(_ run: inout Run) {
                guard let item = current else { return }
                let id = "\(parentID).F" + String(format: "%02d", index)
                let answer = paragraphs(item.body)
                if answer.isEmpty {
                    run.report(.emptyFollowUpAnswer, line: item.line, "\(id) \"\(item.question)\" has no answer and was skipped.")
                } else {
                    result.append(InterviewPackFollowUp(id: id, question: item.question, spokenAnswer: answer))
                }
                current = nil
            }

            for line in lines {
                if let question = boldOnlyText(line.text) {
                    flush(&self)
                    index += 1
                    current = (question, line.number, [])
                } else if current != nil {
                    current!.body.append(line)
                } else if !isBlank(line.text) {
                    report(.unrecognisedContent, line: line.number, "\(parentID): follow-up text before the first **question** was ignored.")
                }
            }
            flush(&self)
            return result
        }

        /// A `### Likely follow-ups...` / `### Follow-ups...` sibling heading attaches to the
        /// last STAR parsed in this section, continuing that STAR's F-number sequence after
        /// any nested `#### Likely follow-ups`.
        mutating func parseStories(_ section: Block, into stories: inout [InterviewPackStory]) {
            var lastStory: (index: Int, slot: Int)?
            for subsection in split(section.body, level: 3).blocks {
                let heading = subsection.heading.lowercased()
                if heading.hasPrefix("likely follow-ups") || heading.hasPrefix("follow-ups") {
                    guard var target = lastStory else {
                        report(.unrecognisedContent, line: subsection.line, "`### \(subsection.heading)` has no preceding STAR and was ignored.")
                        continue
                    }
                    stories[target.index].followUps += parseFollowUps(subsection.body, parentID: stories[target.index].id, slot: &target.slot)
                    lastStory = target
                    continue
                }
                guard let match = try? InterviewPackParser.storyHeading.wholeMatch(in: subsection.heading),
                      let rawID = match.output[1].substring, let rawTitle = match.output[2].substring else {
                    report(.unrecognisedSection, line: subsection.line, "`### \(subsection.heading)` in Core STAR Library is not `### STAR N - Title` or `### Reserve STAR - Title` and was ignored.")
                    continue
                }
                let id = collapseWhitespace(String(rawID))
                if stories.contains(where: { $0.id == id }) {
                    report(.duplicateStoryID, line: subsection.line, "Duplicate story ID \(id).")
                    continue
                }

                // `#### Likely follow-ups` switches to follow-up collection; any other
                // `####` heading is part of the evidence and switches back.
                var evidence: [Line] = []
                var followUpLines: [Line] = []
                var inFollowUps = false
                var capabilities: [String]?
                for line in subsection.body {
                    if let heading = headingText(line.text, level: 4) {
                        inFollowUps = ["likely follow-ups", "follow-ups"].contains(heading.lowercased())
                        if !inFollowUps { evidence.append(line) }
                    } else if inFollowUps {
                        followUpLines.append(line)
                    } else if capabilities == nil, let (label, value) = metadataLine(line.text), label.lowercased() == "capabilities" {
                        capabilities = splitList(value)
                    } else {
                        evidence.append(line)
                    }
                }

                let evidenceText = paragraphs(evidence)
                if evidenceText.isEmpty {
                    report(.emptyStoryEvidence, line: subsection.line, "\(id) has no evidence text.")
                }
                var slot = 0
                let followUps = parseFollowUps(followUpLines, parentID: id, slot: &slot)
                stories.append(InterviewPackStory(
                    id: id,
                    title: String(rawTitle).trimmingCharacters(in: .whitespaces),
                    capabilities: capabilities ?? [],
                    evidenceText: evidenceText,
                    followUps: followUps
                ))
                lastStory = (stories.count - 1, slot)
            }
        }

        mutating func parseQuickAnswers(_ section: Block, into answers: inout [InterviewPackQuickAnswer], used: inout Set<String>) {
            for subsection in split(section.body, level: 3).blocks {
                let base = "QA." + slug(subsection.heading)
                var id = base
                var suffix = 2
                while used.contains(id) {
                    id = "\(base)-\(suffix)"
                    suffix += 1
                }
                used.insert(id)
                if id != base {
                    report(.duplicateQuickAnswerID, line: subsection.line, "Quick answer `\(subsection.heading)` collides with \(base); stored as \(id).")
                }
                let answer = paragraphs(subsection.body)
                guard !answer.isEmpty else {
                    report(.emptyQuickAnswer, line: subsection.line, "Quick answer `\(subsection.heading)` has no text and was skipped.")
                    continue
                }
                answers.append(InterviewPackQuickAnswer(id: id, title: subsection.heading, spokenAnswer: answer))
            }
        }

        /// `- item` / `* item` / `+ item` lines, text kept verbatim after the marker.
        mutating func bullets(_ section: Block) -> [String] {
            var items: [String] = []
            for line in section.body {
                let text = line.text.trimmingCharacters(in: .whitespaces)
                if isBlank(text) { continue }
                if let marker = text.first, "-*+".contains(marker), text.dropFirst().first == " " {
                    items.append(text.dropFirst(2).trimmingCharacters(in: .whitespaces))
                } else {
                    report(.unrecognisedContent, line: line.number, "`## \(section.heading)`: non-bullet line ignored.")
                }
            }
            return items
        }
    }

    // MARK: - Line helpers

    /// Splits at ATX headings of exactly `level` hashes.
    private static func split(_ lines: [Line], level: Int) -> (intro: [Line], blocks: [Block]) {
        var intro: [Line] = []
        var blocks: [Block] = []
        var current: (heading: String, line: Int, body: [Line])?
        for line in lines {
            if let heading = headingText(line.text, level: level) {
                if let current { blocks.append(Block(heading: current.heading, line: current.line, body: current.body)) }
                current = (heading, line.number, [])
            } else if current != nil {
                current!.body.append(line)
            } else {
                intro.append(line)
            }
        }
        if let current { blocks.append(Block(heading: current.heading, line: current.line, body: current.body)) }
        return (intro, blocks)
    }

    private static func headingText(_ text: String, level: Int) -> String? {
        guard text.hasPrefix(String(repeating: "#", count: level)) else { return nil }
        let rest = text.dropFirst(level)
        guard rest.first == " " || rest.first == "\t" else { return nil }
        let heading = rest.trimmingCharacters(in: .whitespaces)
        return heading.isEmpty ? nil : heading
    }

    /// `Q3. Title` → (`Q03`, `Title`).
    private static func questionHeading(_ heading: String) -> (id: String, title: String)? {
        guard heading.first == "Q" else { return nil }
        let digits = heading.dropFirst().prefix { $0.isASCII && $0.isNumber }
        guard let number = Int(digits) else { return nil }
        let rest = heading.dropFirst(1 + digits.count)
        guard rest.first == ".", rest.dropFirst().first?.isWhitespace == true else { return nil }
        let title = rest.dropFirst().trimmingCharacters(in: .whitespaces)
        return title.isEmpty ? nil : (String(format: "Q%02d", number), title)
    }

    private static func isQuestionLike(_ heading: String) -> Bool {
        heading.first == "Q" && heading.dropFirst().first.map { $0.isASCII && $0.isNumber } == true
    }

    /// `**Label:** value` or `**Label**: value` → (label, value).
    private static func metadataLine(_ text: String) -> (label: String, value: String)? {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard text.hasPrefix("**") else { return nil }
        let afterOpen = text.dropFirst(2)
        guard let close = afterOpen.range(of: "**") else { return nil }
        var label = afterOpen[..<close.lowerBound].trimmingCharacters(in: .whitespaces)
        var rest = afterOpen[close.upperBound...]
        if label.hasSuffix(":") {
            label.removeLast()
        } else if rest.first == ":" {
            rest = rest.dropFirst()
        } else {
            return nil
        }
        return (label.trimmingCharacters(in: .whitespaces), rest.trimmingCharacters(in: .whitespaces))
    }

    /// Text of a line that is entirely one bold span, unless it ends in `:` (a label).
    private static func boldOnlyText(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard text.count > 4, text.hasPrefix("**"), text.hasSuffix("**") else { return nil }
        let inner = text.dropFirst(2).dropLast(2)
        guard !inner.contains("**") else { return nil }
        let question = inner.trimmingCharacters(in: .whitespaces)
        return question.isEmpty || question.hasSuffix(":") ? nil : question
    }

    private static func isBlank(_ text: String) -> Bool {
        let trimmed = text.filter { !$0.isWhitespace }
        if trimmed.isEmpty { return true }
        // Thematic break: 3+ of the same -, * or _.
        return trimmed.count >= 3 && Set(trimmed).count == 1 && "-*_".contains(trimmed.first!)
    }

    /// Joins lines, keeping single blank lines between paragraphs and trimming outer blanks.
    private static func paragraphs(_ lines: [Line]) -> String {
        var out: [String] = []
        var pendingBlank = false
        for line in lines {
            if isBlank(line.text) {
                pendingBlank = !out.isEmpty
                continue
            }
            if pendingBlank { out.append("") }
            pendingBlank = false
            var text = line.text
            while text.last?.isWhitespace == true { text.removeLast() }
            out.append(text)
        }
        return out.joined(separator: "\n")
    }

    /// Splits on `|`, `;` or `,` outside parentheses.
    private static func splitList(_ value: String) -> [String] {
        var items: [String] = []
        var current = ""
        var depth = 0
        for char in value {
            if char == "(" { depth += 1 }
            if char == ")" { depth = max(0, depth - 1) }
            if depth == 0, "|;,".contains(char) {
                items.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        items.append(current)
        return items.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func slug(_ heading: String) -> String {
        let words = heading.lowercased().split { !($0.isLetter || $0.isNumber) }
        return words.isEmpty ? "item" : words.joined(separator: "-")
    }

    private static func collapseWhitespace(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
