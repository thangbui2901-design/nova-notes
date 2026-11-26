import SwiftUI
import SwiftData
import AppCore
import DesignSystem
import SearchEngine

/// Fast local-first Global Search across subjects, notebooks, notes, tags, and indexed PDFs.
public struct GlobalSearchView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable private var router: NavigationRouter

    @State private var query: String
    @State private var selectedCategory: SearchCategory = .all
    @State private var results: [SearchResultItem] = []
    @State private var errorMessage: String?

    public init(initialQuery: String = "", router: NavigationRouter) {
        self._query = State(initialValue: initialQuery)
        self.router = router
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                categoryFilterBar
                Divider()

                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "magnifyingglass",
                        title: "Search Your Knowledge",
                        message: "Find subjects, notebooks, typed notes, tags, and indexed PDFs — including accent-insensitive Vietnamese search."
                    )
                } else if results.isEmpty {
                    NOVAEmptyStateView(
                        systemImage: "doc.text.magnifyingglass",
                        title: "No Matches for \"\(query)\"",
                        message: "Try a shorter keyword or switch to the All category."
                    )
                } else {
                    List(results) { item in
                        Button {
                            if let route = item.destinationRoute {
                                dismiss()
                                router.navigate(to: route)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Image(systemName: item.category.systemImage)
                                        .foregroundStyle(NOVAColors.primaryAccent)
                                    Text(item.title)
                                        .novaTextStyle(NOVATypography.cardTitle)
                                    Spacer()
                                    NOVABadge(item.category.title, tint: NOVAColors.inkSecondary)
                                }
                                Text(item.subtitle)
                                    .novaTextStyle(NOVATypography.caption, color: NOVAColors.inkSecondary)
                                if !item.matchedSnippet.isEmpty {
                                    Text(item.matchedSnippet)
                                        .novaTextStyle(NOVATypography.callout, color: NOVAColors.inkPrimary)
                                        .lineLimit(2)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .novaTextStyle(NOVATypography.caption, color: NOVAColors.urgentCoral)
                        .padding(NOVASpacing.sm)
                }
            }
            .navigationTitle("Global Search")
            .searchable(text: $query, prompt: "Search notes, subjects, tags…")
            .onChange(of: query) { _, _ in performSearch() }
            .onChange(of: selectedCategory) { _, _ in performSearch() }
            .onAppear(perform: performSearch)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NOVASpacing.xs) {
                ForEach(SearchCategory.allCases) { category in
                    Button {
                        selectedCategory = category
                    } label: {
                        NOVABadge(
                            category.title,
                            systemImage: category.systemImage,
                            tint: selectedCategory == category ? NOVAColors.primaryAccent : NOVAColors.inkSecondary
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, NOVASpacing.md)
            .padding(.vertical, NOVASpacing.xs)
        }
        .background(NOVAColors.elevatedSurface)
    }

    private func performSearch() {
        let service = LocalSearchService(context: modelContext)
        do {
            results = try service.search(query: query, category: selectedCategory)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
