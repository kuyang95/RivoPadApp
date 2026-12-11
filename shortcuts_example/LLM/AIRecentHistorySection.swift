import Combine
import SwiftUI

@MainActor
final class AIRecentHistory: ObservableObject {
    static let shared = AIRecentHistory()
    @Published var lists: [EasyAIPlatform: [AIRecentHistorySection.Entry]] = [:]
    var refreshedAt: [EasyAIPlatform: ContinuousClock.Instant] = [:]
}

/// Limit concurrent lookups to two browser sessions.
struct AIRecentHistorySection: View {
    let showEmptyMessage: Bool

    struct Entry: Decodable, Identifiable, Equatable {
        let path, title: String
        var id: String { path }
    }

    private struct Lookup: Decodable {
        let rows: [Entry]
        let signedOut: Bool
    }

    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var history = AIRecentHistory.shared
    @State private var loadFailed = false
    @State private var loading = true
    @State private var sessions: [EasyAIPlatform: AccessibleWebBrowserModel] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(EasyAIPlatform.allCases) { platform in
                ForEach(history.lists[platform] ?? []) { entry in
                    AIPlatformCard(platform: platform, conversationTitle: entry.title) {
                        router.route = .aiConversation(platform, entry.path)
                    }
                }
            }
            if history.lists.values.allSatisfy(\.isEmpty) {
                if loading {
                    ProgressView("대화 목록 불러오는 중")
                } else if loadFailed {
                    Text("이 기능을 지금 사용할 수 없습니다.")
                } else if showEmptyMessage {
                    Text("대화가 없습니다")
                }
            }
        }
        .background {
            ForEach(EasyAIPlatform.allCases) { platform in
                if let session = sessions[platform] {
                    AccessibleWebSurface(webView: session.webView, interactionAvailable: false)
                    .frame(width: 480, height: 400)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
        }
        .task(id: phase == .active) {
            guard phase == .active else { return }
            loading = true
            loadFailed = false
            let last = UserDefaults.standard.string(forKey: "ai.lastPlatform").flatMap(EasyAIPlatform.init(rawValue:))
            let platforms = [last].compactMap { $0 } + EasyAIPlatform.allCases.filter { $0 != last }
            let pending = platforms.filter { platform in
                guard history.lists[platform] != nil, let refreshed = history.refreshedAt[platform] else { return true }
                return refreshed.duration(to: .now) >= .seconds(30)
            }
            await withTaskGroup(of: Void.self) { group in
                for (index, platform) in pending.enumerated() {
                    if index >= 2 { await group.next() }
                    guard !Task.isCancelled else { break }
                    group.addTask { @MainActor in
                        guard !Task.isCancelled else { return }
                        let entries = await fetch(platform)
                        guard !Task.isCancelled else { return }
                        if let entries {
                            history.lists[platform] = entries
                            history.refreshedAt[platform] = .now
                        } else {
                            loadFailed = true
                        }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            loading = false
        }
    }

    private func fetch(_ platform: EasyAIPlatform) async -> [Entry]? {
        let browser = AccessibleWebBrowserModel(easyYouTube: false, aiWeb: true, initialAIPlatform: platform)
        sessions[platform] = browser
        defer {
            browser.shutdown()
            if sessions[platform] === browser { sessions[platform] = nil }
        }
        let deadline = ContinuousClock.now + .seconds(6)
        var previous: [Entry]?
        var latest: [Entry]?
        var stable = 0
        while ContinuousClock.now < deadline {
            do { try await Task.sleep(for: .milliseconds(200)) } catch { return nil }
            let result = await browser.chatCall("return JSON.stringify(window.__rivoNativeChat?.lookupRecentHistory() ?? null)",
                                               arguments: [:], in: browser.webView)
            guard !Task.isCancelled else { return nil }
            guard let json = result as? String,
                  let lookup = try? JSONDecoder().decode(Lookup.self, from: Data(json.utf8)) else { continue }
            if lookup.signedOut { return [] }
            let entries = Array(lookup.rows.prefix(3).filter { platform.conversationAddress($0.path) != nil && !$0.title.isEmpty })
            stable = entries == previous ? stable + 1 : 0
            previous = entries
            guard !entries.isEmpty else { continue }
            latest = entries
            if history.lists[platform, default: []].count <= entries.count { history.lists[platform] = entries }
            if entries.count == 3 || stable >= 2 { return entries }
        }
        // A page that is still loading must not erase an earlier successful list.
        return latest ?? (history.lists[platform]?.isEmpty != false ? previous : nil)
    }
}
