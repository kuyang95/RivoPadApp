import Combine
import SwiftUI
import WebKit

@MainActor
final class AIRecentHistory: ObservableObject {
    static let shared = AIRecentHistory()
    @Published var lists: [EasyAIPlatform: [AIRecentHistorySection.Entry]] = [:]
}

/// A refresh opens just the selected service; the cache is confined to foreground use.
struct AIRecentHistorySection: View {
    struct Entry: Decodable, Identifiable, Equatable {
        let path, title: String
        var id: String { path }
    }

    @EnvironmentObject private var router: AppRouter
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var history = AIRecentHistory.shared
    @State private var loadFailed = false
    @State private var emptyPlatform: EasyAIPlatform?
    @State private var loading: EasyAIPlatform?
    @State private var session: AccessibleWebBrowserModel?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(EasyAIPlatform.allCases) { platform in
                ForEach(history.lists[platform] ?? []) { entry in
                    AIPlatformCard(platform: platform, conversationTitle: entry.title) {
                        router.route = .aiConversation(platform, entry.path)
                    }
                }
            }
            Menu {
                ForEach(EasyAIPlatform.allCases) { platform in
                    Button(platform.title) { loading = platform; emptyPlatform = nil }
                }
            } label: {
                Label("대화 불러오기", systemImage: "arrow.clockwise")
                    .frame(minHeight: 44)
            }
            if let loading {
                ProgressView("대화 목록 불러오는 중")
                    .background {
                        if let session, session.aiPlatform == loading {
                            AIRecentPage(view: session.webView)
                                .frame(width: 480, height: 400)
                                .opacity(0)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
            } else if let platform = emptyPlatform {
                if loadFailed {
                    Text("이 기능을 지금 사용할 수 없습니다.")
                } else {
                    Text("표시할 최근 대화가 없습니다. 서비스에서 로그인 상태와 목록을 확인하세요.")
                }
                Button(AppLocalization.format("%@ 열기", platform.title)) { router.route = .aiConversation(platform, "") }
            }
        }
        .task(id: loading) {
            guard let platform = loading else { return }
            let browser = AccessibleWebBrowserModel(easyYouTube: false, aiWeb: true, initialAIPlatform: platform)
            session = browser
            defer {
                browser.shutdown()
                if session === browser { session = nil }
            }
            var previous: [Entry]?
            var stable = 0
            for _ in 0..<32 {
                do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                let result = await browser.chatCall("return window.__rivoNativeChat?.recentHistory(true) ?? null",
                                                   arguments: [:], in: browser.webView)
                guard !Task.isCancelled, loading == platform else { return }
                guard let rows = result as? [[String: String]] else { continue }
                let entries = rows.prefix(3).compactMap { row -> Entry? in
                    guard let path = row["path"], platform.conversationAddress(path) != nil,
                          let title = row["title"], !title.isEmpty else { return nil }
                    return Entry(path: path, title: title)
                }
                stable = entries == previous ? stable + 1 : 0
                previous = entries
                if entries.count == 3 || (!entries.isEmpty && stable >= 2) { break }
            }
            guard !Task.isCancelled, loading == platform else { return }
            loadFailed = previous == nil
            emptyPlatform = previous?.isEmpty != false ? platform : nil
            if let previous { history.lists[platform] = previous }
            loading = nil
        }
        .onChange(of: phase) { if phase == .background { loading = nil } }
        .onDisappear { loading = nil }
    }
}

private struct AIRecentPage: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
