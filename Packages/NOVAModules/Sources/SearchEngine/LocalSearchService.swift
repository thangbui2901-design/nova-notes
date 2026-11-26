import Foundation
import SwiftData
import AppCore
import DataLayer

/// Local-first, Vietnamese diacritic-aware global search engine across SwiftData learning records.
@MainActor
public final class LocalSearchService {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    public func search(
        query rawQuery: String,
        category: SearchCategory = .all,
        limit: Int = 50
    ) throws -> [SearchResultItem] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let foldedQuery = fold(trimmed)
        let lowerQuery = trimmed.lowercased()
        var results: [SearchResultItem] = []

        if category == .all || category == .subjects {
            let subjects = try context.fetch(
                FetchDescriptor<Subject>(predicate: #Predicate<Subject> { $0.isSoftDeleted == false })
            )
            for subject in subjects {
                if let match = scoreMatch(
                    title: subject.name,
                    body: subject.detail,
                    lowerQuery: lowerQuery,
                    foldedQuery: foldedQuery
                ) {
                    results.append(SearchResultItem(
                        entityID: subject.id,
                        category: .subjects,
                        title: subject.name,
                        subtitle: "\(subject.notebooks?.filter { !$0.isSoftDeleted }.count ?? 0) notebooks",
                        matchedSnippet: match.snippet,
                        updatedAt: subject.updatedAt,
                        relevanceScore: match.score,
                        destinationRoute: .subjectDetail(subject.id)
                    ))
                }
            }
        }

        if category == .all || category == .notebooks {
            let notebooks = try context.fetch(
                FetchDescriptor<Notebook>(predicate: #Predicate<Notebook> { $0.isSoftDeleted == false })
            )
            for notebook in notebooks {
                if let match = scoreMatch(
                    title: notebook.title,
                    body: notebook.subtitle,
                    lowerQuery: lowerQuery,
                    foldedQuery: foldedQuery
                ) {
                    results.append(SearchResultItem(
                        entityID: notebook.id,
                        category: .notebooks,
                        title: notebook.title,
                        subtitle: notebook.subject?.name ?? "Unassigned Subject",
                        matchedSnippet: match.snippet,
                        updatedAt: notebook.updatedAt,
                        relevanceScore: match.score,
                        destinationRoute: .notebookDetail(notebook.id)
                    ))
                }
            }
        }

        if category == .all || category == .notes {
            let pages = try context.fetch(
                FetchDescriptor<NotePage>(predicate: #Predicate<NotePage> { $0.isSoftDeleted == false })
            )
            for page in pages {
                let tagText = (page.noteTags ?? [])
                    .filter { !$0.isSoftDeleted }
                    .compactMap(\.tag)
                    .filter { !$0.isSoftDeleted }
                    .map(\.name)
                    .joined(separator: " ")

                let combinedBody = [page.plainTextContent, page.recognizedHandwritingText, tagText]
                    .filter { !$0.isEmpty }
                    .joined(separator: "\n")

                if let match = scoreMatch(
                    title: page.title,
                    body: combinedBody,
                    lowerQuery: lowerQuery,
                    foldedQuery: foldedQuery
                ) {
                    let notebookName = page.notebook?.title ?? "Notebook"
                    let sectionName = page.section?.title
                    let subtitle = sectionName.map { "\(notebookName) · \($0)" } ?? notebookName

                    results.append(SearchResultItem(
                        entityID: page.id,
                        category: .notes,
                        title: page.title,
                        subtitle: subtitle,
                        matchedSnippet: match.snippet,
                        updatedAt: page.updatedAt,
                        relevanceScore: match.score,
                        destinationRoute: .noteEditor(page.id)
                    ))
                }
            }
        }

        if category == .all || category == .tags {
            let tags = try context.fetch(
                FetchDescriptor<Tag>(predicate: #Predicate<Tag> { $0.isSoftDeleted == false })
            )
            for tag in tags {
                if let match = scoreMatch(
                    title: tag.name,
                    body: "",
                    lowerQuery: lowerQuery,
                    foldedQuery: foldedQuery
                ) {
                    let pageCount = (tag.noteTags ?? []).filter { !$0.isSoftDeleted }.count
                    let firstPageID = (tag.noteTags ?? []).first(where: { !$0.isSoftDeleted })?.notePage?.id
                    results.append(SearchResultItem(
                        entityID: tag.id,
                        category: .tags,
                        title: "#\(tag.name)",
                        subtitle: "\(pageCount) tagged note\(pageCount == 1 ? "" : "s")",
                        matchedSnippet: "Tag match",
                        updatedAt: tag.updatedAt,
                        relevanceScore: match.score,
                        destinationRoute: firstPageID.map { .noteEditor($0) }
                    ))
                }
            }
        }

        if category == .all || category == .pdfs {
            let pdfs = try context.fetch(
                FetchDescriptor<DataLayer.PDFDocument>(predicate: #Predicate<DataLayer.PDFDocument> { $0.isSoftDeleted == false })
            )
            for pdf in pdfs {
                if let match = scoreMatch(
                    title: pdf.title,
                    body: pdf.indexedTextSummary,
                    lowerQuery: lowerQuery,
                    foldedQuery: foldedQuery
                ) {
                    results.append(SearchResultItem(
                        entityID: pdf.id,
                        category: .pdfs,
                        title: pdf.title,
                        subtitle: "\(pdf.pageCount) pages",
                        matchedSnippet: match.snippet,
                        updatedAt: pdf.updatedAt,
                        relevanceScore: match.score,
                        destinationRoute: .pdfReader(pdf.id)
                    ))
                }
            }
        }

        return Array(
            results
                .sorted { lhs, rhs in
                    if lhs.relevanceScore != rhs.relevanceScore {
                        return lhs.relevanceScore > rhs.relevanceScore
                    }
                    return lhs.updatedAt > rhs.updatedAt
                }
                .prefix(limit)
        )
    }

    // MARK: - Scoring & Snippet Extraction

    private func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    private func scoreMatch(
        title: String,
        body: String,
        lowerQuery: String,
        foldedQuery: String
    ) -> (score: Int, snippet: String)? {
        let foldedTitle = fold(title)
        let foldedBody = fold(body)
        let lowerTitle = title.lowercased()
        let lowerBody = body.lowercased()

        var score = 0
        if lowerTitle == lowerQuery {
            score += 120
        } else if lowerTitle.hasPrefix(lowerQuery) {
            score += 95
        } else if foldedTitle.hasPrefix(foldedQuery) {
            score += 85
        } else if lowerTitle.contains(lowerQuery) {
            score += 75
        } else if foldedTitle.contains(foldedQuery) {
            score += 65
        }

        var snippet = ""
        if lowerBody.contains(lowerQuery) {
            score += 45
            snippet = extractSnippet(from: body, matching: lowerQuery, folded: false)
        } else if foldedBody.contains(foldedQuery) {
            score += 35
            snippet = extractSnippet(from: body, matching: foldedQuery, folded: true)
        }

        guard score > 0 else { return nil }
        if snippet.isEmpty {
            let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
            snippet = trimmedBody.isEmpty ? title : String(trimmedBody.prefix(120))
        }
        return (score, snippet)
    }

    private func extractSnippet(from source: String, matching needle: String, folded: Bool) -> String {
        let haystack = folded ? fold(source) : source.lowercased()
        guard let range = haystack.range(of: needle) else {
            return String(source.prefix(120))
        }
        let matchOffset = haystack.distance(from: haystack.startIndex, to: range.lowerBound)
        let startOffset = max(0, matchOffset - 36)
        let startIdx = source.index(source.startIndex, offsetBy: min(startOffset, source.count))
        let endIdx = source.index(startIdx, offsetBy: min(120, source.distance(from: startIdx, to: source.endIndex)))
        let slice = String(source[startIdx..<endIdx]).replacingOccurrences(of: "\n", with: " ")
        let prefix = startOffset > 0 ? "…" : ""
        let suffix = endIdx < source.endIndex ? "…" : ""
        return "\(prefix)\(slice)\(suffix)"
    }
}
