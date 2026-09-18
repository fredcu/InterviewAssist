import Foundation

/// Pure shared helper for text normalization used by indexing, routing, and retrieval.
public enum TextNormalizer {
    public static let stopWords: Set<String> = [
        "a", "an", "and", "are", "as", "at", "be", "been", "but", "by",
        "can", "could", "did", "do", "does", "for", "from", "had", "has",
        "have", "how", "i", "if", "in", "into", "is", "it", "me", "my",
        "of", "on", "or", "our", "so", "than", "that", "the", "their",
        "them", "then", "there", "they", "this", "to", "was", "we", "were",
        "what", "when", "where", "which", "who", "why", "will", "with",
        "would", "you", "your"
    ]

    /// Normalizes text: lowercase, punctuation to spaces (keeping alphanumerics and '&' for s&op), collapses whitespace.
    public static func normalize(_ text: String) -> String {
        let lowered = text.lowercased()
        var result = ""
        result.reserveCapacity(lowered.count)

        for scalar in lowered.unicodeScalars {
            // Keep alphanumeric, '&' (for "s&op"), and space
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "&" {
                result.unicodeScalars.append(scalar)
            } else {
                result.append(" ")
            }
        }

        // Collapse whitespace
        let components = result.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        return components.joined(separator: " ")
    }

    /// Tokenizes normalized text into words, excluding standard stop words.
    public static func tokenize(_ text: String, removeStopWords: Bool = true) -> [String] {
        let normalized = normalize(text)
        let rawTokens = normalized.components(separatedBy: " ").filter { !$0.isEmpty }
        if removeStopWords {
            return rawTokens.filter { !stopWords.contains($0) }
        }
        return rawTokens
    }

    /// Checks if a normalized phrase appears as a whole subphrase in normalized text.
    public static func phraseMatches(phrase: String, in text: String) -> Bool {
        let normPhrase = normalize(phrase)
        let normText = normalize(text)
        guard !normPhrase.isEmpty, !normText.isEmpty else { return false }
        let paddedPhrase = " \(normPhrase) "
        let paddedText = " \(normText) "
        return paddedText.contains(paddedPhrase)
    }
}
