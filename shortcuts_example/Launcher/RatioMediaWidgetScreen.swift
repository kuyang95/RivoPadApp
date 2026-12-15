import SwiftUI

nonisolated enum RatioMediaKind: String, CaseIterable, Hashable {
    case daisy, listening, mail, browser, youTube = "youtube", news

    var title: String {
        switch self {
        case .daisy: "도서 읽기"
        case .listening: "listen.title"
        case .mail: "이메일"
        case .browser: "브라우저"
        case .youTube: "유튜브"
        case .news: "뉴스"
        }
    }
}

struct RatioWidgetWallpaper: View {
    let dark: Bool
    var home = false

    var body: some View {
        GeometryReader { geometry in
            Image(dark ? "RatioForestMist" : "RatioBlueMist")
                .resizable().scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height)
                .scaleEffect(home ? 1.10 : 1.06)
                .saturation(home ? 0.62 : 1)
                .blur(radius: home ? 24 : 10).clipped()
                .opacity(home ? (dark ? 0.45 : 0.44) : 1)
                .overlay {
                    if !home {
                        ZStack {
                            Color.black.opacity(dark ? 0.60 : 0.08)
                            LinearGradient(colors: [.clear, .black.opacity(dark ? 0.25 : 0.10)],
                                           startPoint: .top, endPoint: .bottom)
                        }
                    }
                }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@MainActor
struct RatioMediaWidgetScreen: View {
    let kind: RatioMediaKind
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var appColorScheme
    @Environment(\.homeColorIndex) private var homeColorIndex
    @StateObject private var web: RatioBrowserWidgetSession
    @State private var article: String?
    @State private var listeningBackRequest = 0

    init(kind: RatioMediaKind) {
        self.kind = kind
        _web = StateObject(wrappedValue: RatioBrowserWidgetSession(easyYouTube: kind == .youTube, easyMail: kind == .mail))
    }

    var body: some View {
        ZStack {
            AccessibleWebTheme.colors.background.ignoresSafeArea()
            if homeColorIndex < 0 { RatioWidgetWallpaper(dark: usesDarkWallpaper) }
            VStack(spacing: 0) {
                if showsBackButton {
                    let style = AccessibleWebTheme.colors
                    VisionCraftBackButton(tint: usesDarkWallpaper ? style.text : style.ink, action: goBack)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                mediaContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .padding(.horizontal, 16)
            .padding(.top, 24)
        }
        .environment(\.colorScheme, kind == .mail ? appColorScheme : .dark)
        .toolbar(.hidden, for: .navigationBar)
        .visionCraftHandlesBackNavigation()
        .accessibilityAction(.escape, goBack)
        .navigationDestination(item: $article) { url in
            AccessibleWebBrowserView(initialQuery: url, newsArticle: true)
        }
        .onDisappear { if !web.expanded { web.shutdown() } }
    }

    private var usesDarkWallpaper: Bool {
        kind != .browser || (web.browser?.palette ?? .dark) == .dark
    }

    private var showsBackButton: Bool {
        switch kind {
        case .browser, .youTube, .news: return true
        case .mail: return web.browser == nil
        case .daisy, .listening: return false
        }
    }

    @ViewBuilder private var mediaContent: some View {
        switch kind {
        case .daisy:
            RatioDaisyWidgetView(active: true, showsLibraryBackButton: true, onExit: close)
        case .listening:
            RatioListeningWidgetView(active: true, backRequest: listeningBackRequest,
                                     showsPlayerBackButton: true, onExit: close)
        case .news:
            RatioNewsWidget(active: article == nil) { article = $0 }
        case .browser, .mail, .youTube:
            RatioBrowserWidgetView(session: web, active: true, onClose: close,
                                   showsMailInboxBackButton: true)
        }
    }

    private func close() {
        dismiss()
    }

    private func goBack() {
        if kind == .listening { listeningBackRequest += 1 }
        else if let browser = web.browser { browser.handleBack(onExhausted: close) }
        else { close() }
    }
}
