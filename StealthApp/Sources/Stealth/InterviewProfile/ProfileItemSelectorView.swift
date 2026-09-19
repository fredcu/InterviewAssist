import SwiftUI

/// One Matrix item's role-emphasis state in an Interview Profile.
enum ProfileEmphasis: String, CaseIterable, Identifiable {
    case none = "None"
    case focus = "Focus"
    case support = "Support"
    var id: String { rawValue }
}

/// Checkbox-style tri-state list: every eligible (non-boundary) KnowledgeItem gets exactly
/// one of None / Focus / Support. Boundary items are excluded entirely — they remain
/// governed by explicit retrieval triggers and Matrix truth, never by role emphasis.
struct ProfileItemSelectorView: View {
    let items: [KnowledgeItem]
    @Binding var focusItemIDs: [String]
    @Binding var supportingItemIDs: [String]
    /// Optional JD-analysis score shown next to a matched item, keyed by item ID.
    var matchedScores: [String: Int] = [:]

    @State private var searchText: String = ""

    private var eligibleItems: [KnowledgeItem] {
        items.filter { !$0.isBoundary }
    }

    private var filteredItems: [KnowledgeItem] {
        let query = TextNormalizer.normalize(searchText)
        guard !query.isEmpty else { return eligibleItems }
        return eligibleItems.filter { item in
            let haystack = TextNormalizer.normalize(
                ([item.id, item.title, item.category] + item.topics + item.aliases).joined(separator: " ")
            )
            return haystack.contains(query)
        }
    }

    private func emphasis(for id: String) -> ProfileEmphasis {
        if focusItemIDs.contains(id) { return .focus }
        if supportingItemIDs.contains(id) { return .support }
        return .none
    }

    private func setEmphasis(_ emphasis: ProfileEmphasis, for id: String) {
        focusItemIDs.removeAll { $0 == id }
        supportingItemIDs.removeAll { $0 == id }
        switch emphasis {
        case .none: break
        case .focus: focusItemIDs.append(id)
        case .support: supportingItemIDs.append(id)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Search items…", text: $searchText)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filteredItems) { item in
                        HStack(alignment: .top, spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text(item.title)
                                        .font(.caption)
                                    if let score = matchedScores[item.id] {
                                        Text("match \(score)")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                Text("\(item.id) · \(item.category)")
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Picker("", selection: Binding(
                                get: { emphasis(for: item.id) },
                                set: { setEmphasis($0, for: item.id) }
                            )) {
                                ForEach(ProfileEmphasis.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .frame(minHeight: 200)
        }
    }
}
