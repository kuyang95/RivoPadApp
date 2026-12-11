import RivoDocumentEngine
import Combine
import SwiftUI

struct HWPDocumentSearchResult: Identifiable, Equatable {
    /// The 원본 page showing the match, or nil when no page shows it (Android shows such a match in 간편 보기).
    let pageIndex: Int?
    /// The page block holding the match (its source block when no page shows it).
    let blockID: String
    let text: String
    let snippet: String
    let match: HWPTextMatch
    var id: String { match.id }
}

/// Paper coordinates stay fixed across scrolling, zooming and input updates.
struct HWPDocumentViewportLayout {
    let pageRects: [CGRect]
    let contentSize: CGSize

    init(pages: [HWPOriginalCanvasPage]) {
        let width = max(1, pages.map { $0.layout.widthPoints }.max() ?? 595) + 40
        var y = 20.0
        pageRects = pages.map { page in
            let rect = CGRect(x: (width - page.layout.widthPoints) / 2, y: y,
                width: page.layout.widthPoints, height: page.layout.heightPoints)
            y = rect.maxY + 18
            return rect
        }
        contentSize = CGSize(width: width, height: max(1, y + 2))
    }

    /// Pages are stacked in increasing Y order, with a gap between adjacent sheets.
    func visiblePageIndices(in viewport: CGRect) -> [Int] {
        guard !viewport.isNull else { return [] }
        var lower = 0
        var upper = pageRects.count
        while lower < upper {
            let mid = lower + (upper - lower) / 2
            if pageRects[mid].maxY < viewport.minY { lower = mid + 1 }
            else { upper = mid }
        }
        var result: [Int] = []
        for index in lower..<pageRects.count {
            let page = pageRects[index]
            if page.minY > viewport.maxY { break }
            if page.intersects(viewport) { result.append(index) }
        }
        return result
    }

    func pageIndex(in viewport: CGRect) -> Int {
        var best = 0
        var largestArea: CGFloat = 0
        for index in visiblePageIndices(in: viewport) {
            let area = visibleArea(pageRects[index], viewport)
            if area > largestArea {
                largestArea = area
                best = index
            }
        }
        return best
    }

    private func visibleArea(_ page: CGRect, _ viewport: CGRect) -> CGFloat {
        let visible = page.intersection(viewport)
        return visible.isNull ? 0 : visible.width * visible.height
    }
}

struct HWPDocumentScrollRequest: Equatable {
    let id = UUID()
    let rect: CGRect
    var alignsPageTop = false
}

struct HWPDocumentZoomRequest: Equatable {
    let id = UUID()
    /// nil means fit to the available width.
    let scale: CGFloat?
}

@MainActor
final class HWPDocumentNavigation: ObservableObject {
    @Published private(set) var pages: [HWPOriginalCanvasPage] = []
    @Published private(set) var viewport = HWPDocumentViewportLayout(pages: [])
    @Published private(set) var currentPageIndex = 0
    @Published private(set) var zoomScale: CGFloat = 1
    @Published private(set) var scrollRequest: HWPDocumentScrollRequest?
    @Published private(set) var zoomRequest: HWPDocumentZoomRequest?
    @Published var showsSearch = false
    /// Grows each time find is opened (or ⌘F pressed while open), so the bar puts the cursor in its query field.
    @Published private(set) var focusRequest = 0
    @Published var query = "" { didSet { if query != oldValue { replacementMessage = nil; search() } } }
    @Published var matchCase = false { didSet { if matchCase != oldValue { replacementMessage = nil; search() } } }
    @Published var showsReplacement = false
    @Published var replacement = ""
    @Published var replacementMessage: String?
    @Published private(set) var exceedsSearchLimit = false
    private var sourceBlocks: [HWPDocumentBlock] = []
    private var sourceLayouts: [HWPDocumentPageLayout]?
    @Published private(set) var results: [HWPDocumentSearchResult] = []
    @Published private(set) var selectedResultIndex = 0
    @Published private(set) var searchSelectionID = UUID()
    private var resolvedSelectionID: UUID?

    var selectedResult: HWPDocumentSearchResult? {
        results.indices.contains(selectedResultIndex) ? results[selectedResultIndex] : nil
    }

    func update(blocks: [HWPDocumentBlock], layouts: [HWPDocumentPageLayout], preparedPages: [HWPOriginalCanvasPage]? = nil) {
        guard sourceBlocks != blocks || sourceLayouts != layouts else { return }
        sourceBlocks = blocks
        sourceLayouts = layouts
        pages = preparedPages ?? HWPOriginalCanvasPageBuilder.makePages(blocks: blocks, layouts: layouts)
        viewport = HWPDocumentViewportLayout(pages: pages)
        currentPageIndex = min(currentPageIndex, max(0, pages.count - 1))
        search(preservingSelection: true)
    }

    func didScroll(_ rect: CGRect) {
        let index = viewport.pageIndex(in: rect)
        if currentPageIndex != index { currentPageIndex = index }
    }

    func didZoom(_ scale: CGFloat) {
        if abs(zoomScale - scale) > 0.0001 { zoomScale = scale }
    }

    func setZoom(_ scale: CGFloat?) {
        zoomRequest = HWPDocumentZoomRequest(scale: scale)
    }

    func goToPage(_ index: Int) {
        guard viewport.pageRects.indices.contains(index) else { return }
        currentPageIndex = index
        scrollRequest = HWPDocumentScrollRequest(rect: viewport.pageRects[index], alignsPageTop: true)
    }

    func pageNumber(from input: String) -> Int? {
        guard let page = Int(input.trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...max(1, pages.count)).contains(page) else { return nil }
        return page
    }

    func moveResult(by offset: Int) {
        guard !results.isEmpty else { return }
        selectedResultIndex = (selectedResultIndex + offset % results.count + results.count) % results.count
        revealResult()
    }

    /// Opens the search bar and asks it to focus its query field (Android `openFind`).
    func openSearch() {
        showsSearch = true
        focusRequest += 1
    }

    func closeSearch() {
        showsSearch = false
        query = ""
    }

    func resolveSearchRect(_ rect: CGRect, selectionID: UUID) {
        guard selectionID == searchSelectionID, resolvedSelectionID != selectionID,
              !rect.isEmpty, !rect.isNull, selectedResult != nil else { return }
        resolvedSelectionID = selectionID
        scrollRequest = HWPDocumentScrollRequest(rect: rect.insetBy(dx: -16, dy: -24))
    }

    func selectAfterReplacement(of match: HWPTextMatch, insertedLength: Int) {
        let order = Dictionary(uniqueKeysWithValues: sourceBlocks.enumerated().map { ($0.element.id, $0.offset) })
        let oldIndex = order[match.blockID] ?? 0
        selectedResultIndex = results.firstIndex {
            let index = order[$0.match.blockID] ?? 0
            return index > oldIndex || (index == oldIndex && $0.match.range.location >= match.range.location + insertedLength)
        } ?? 0
        revealResult()
    }

    private func search(preservingSelection: Bool = false) {
        let previousID = selectedResult?.id
        let scan = HWPFindReplace.scan(sourceBlocks, query: query, matchCase: matchCase)
        exceedsSearchLimit = scan.exceedsLimit
        results = Self.results(for: scan.matches, blocks: sourceBlocks, pages: pages)
        selectedResultIndex = preservingSelection ? results.firstIndex(where: { $0.id == previousID }) ?? 0 : 0
        if !preservingSelection { revealResult() }
    }

    /// Each match with the page showing it. A match no page shows (text the pages do not carry) is kept
    /// without a page, so it is counted and replaced like the others (Android `revealInPages`).
    static func results(for matches: [HWPTextMatch], blocks: [HWPDocumentBlock],
                        pages: [HWPOriginalCanvasPage]) -> [HWPDocumentSearchResult] {
        guard !matches.isEmpty else { return [] }
        struct Surface {
            let page: Int
            let block: HWPDocumentBlock
            let start: Int
        }
        let sources = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0) })
        var surfaces: [String: [Surface]] = [:]
        for (pageIndex, page) in pages.enumerated() {
            for block in page.bodyBlocks {
                let id = HWPInlineParagraphGeometry.sourceID(block.id)
                guard let source = sources[id] else { continue }
                let start = block.id == source.id ? 0 : (block.lineLayouts.first?.textOffset(in: source.text) ?? 0)
                surfaces[id, default: []].append(Surface(page: pageIndex, block: block, start: start))
            }
        }
        return matches.compactMap { match in
            let candidates = (surfaces[match.blockID] ?? []).sorted {
                $0.start == $1.start ? $0.page < $1.page : $0.start < $1.start
            }
            // Repeated headers and carried merge labels are projections of one
            // logical occurrence. Count and replace the source only once.
            let chosen = candidates.last(where: { surface in
                surface.start <= match.range.location
                    && candidates.first(where: { $0.start == surface.start })?.page == surface.page
            }) ?? candidates.first
            guard let range = Range(match.range, in: match.sourceText) else { return nil }
            let text = match.sourceText
            let start = text.index(range.lowerBound, offsetBy: -25, limitedBy: text.startIndex) ?? text.startIndex
            let end = text.index(range.upperBound, offsetBy: 55, limitedBy: text.endIndex) ?? text.endIndex
            let snippet = (start == text.startIndex ? "" : "…")
                + text[start..<end].replacingOccurrences(of: "\n", with: " ") + (end == text.endIndex ? "" : "…")
            return HWPDocumentSearchResult(pageIndex: chosen?.page, blockID: chosen?.block.id ?? match.blockID,
                text: chosen?.block.text ?? match.sourceText, snippet: snippet, match: match)
        }
    }

    /// Shows the selected result again (a new selection for the page view to scroll to).
    func revealSelectedResult() {
        revealResult()
    }

    private func revealResult() {
        searchSelectionID = UUID()
        guard let page = selectedResult?.pageIndex else { return }
        goToPage(page)
    }
}

struct HWPDocumentSearchContext {
    var result: HWPDocumentSearchResult?
    var pageIndex: Int = -1
    func range(in block: HWPDocumentBlock, line: HWPDocumentLineLayout) -> NSRange? {
        guard matches(block), let result else { return nil }
        let start = line.textOffset(in: result.match.sourceText)
        let selected = NSIntersectionRange(result.match.range, NSRange(location: start, length: line.text.utf16.count))
        guard selected.length > 0 else { return nil }
        return NSRange(location: selected.location - start, length: selected.length)
    }

    func matches(_ block: HWPDocumentBlock) -> Bool {
        result?.pageIndex == pageIndex && result?.blockID == block.id && result?.text == block.text
    }
}

private struct HWPDocumentSearchKey: EnvironmentKey {
    static let defaultValue = HWPDocumentSearchContext()
}

extension EnvironmentValues {
    var hwpDocumentSearch: HWPDocumentSearchContext {
        get { self[HWPDocumentSearchKey.self] }
        set { self[HWPDocumentSearchKey.self] = newValue }
    }
}

struct HWPDocumentSearchRectKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}
