import SwiftUI

/// Checkbox list of runtime items (no Command-click required). Supports single or
/// multi-selection and searches ID, title, category, topics, and aliases.
struct RuntimeItemSelectorView: View {
    let items: [MatrixRuntimeItem]
    @Binding var selectedIDs: Set<String>

    @State private var searchText: String = ""

    private var filteredItems: [MatrixRuntimeItem] {
        let query = TextNormalizer.normalize(searchText)
        guard !query.isEmpty else { return items }
        return items.filter { Self.matches($0, query: query) }
    }

    static func matches(_ item: MatrixRuntimeItem, query: String) -> Bool {
        TextNormalizer.normalize(([item.id, item.title, item.category] + item.topics + item.aliases).joined(separator: " "))
            .contains(TextNormalizer.normalize(query))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Search items…", text: $searchText)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filteredItems) { item in
                        Button {
                            toggle(item.id)
                        } label: {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: selectedIDs.contains(item.id) ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(selectedIDs.contains(item.id) ? Color.accentColor : .secondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.id)
                                        .font(.system(.caption, design: .monospaced))
                                    Text(item.title)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(item.category)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(minHeight: 160, maxHeight: .infinity)
        }
    }

    private func toggle(_ id: String) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }
}
