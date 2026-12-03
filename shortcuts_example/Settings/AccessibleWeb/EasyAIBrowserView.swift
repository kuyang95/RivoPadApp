import SwiftUI
import UniformTypeIdentifiers
import WebKit

enum EasyAIPlatform: String, CaseIterable, Identifiable {
    case claude, gemini, gpt

    var id: Self { self }

    var title: String {
        switch self {
        case .claude: "Claude"
        case .gemini: "Gemini"
        case .gpt: "GPT"
        }
    }

    var inputPrompt: String {
        switch self {
        case .claude: AppLocalization.string("오늘 어떤 도움을 드릴까요?")
        case .gemini: AppLocalization.string("Gemini에게 물어보세요")
        case .gpt: AppLocalization.string("ChatGPT에게 물어보세요")
        }
    }

    func conversationAddress(_ path: String) -> String? {
        let pattern: String
        switch self {
        case .claude: pattern = #"^/chat/[\w-]+/?$"#
        case .gemini: pattern = #"^/(?:u/\d+/)?app/[\w-]+/?$"#
        case .gpt: pattern = #"^/(?:g/[\w-]+/)?c/[\w-]+/?$"#
        }
        guard path.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return String(address.dropLast()) + path
    }

    var address: String {
        switch self {
        case .claude: "https://claude.ai/"
        case .gemini: "https://gemini.google.com/"
        case .gpt: "https://chatgpt.com/"
        }
    }
}

struct AIReplyReview {
    let matches: (String) -> Bool
    let open: (String) -> Void
}

@MainActor
struct EasyAIBrowserView: View {
    @ObservedObject var browser: AccessibleWebBrowserModel
    let initialDraft: String
    let reviewReply: AIReplyReview?
    let onClose: () -> Void

    var body: some View {
        ZStack {
            RatioWidgetWallpaper(dark: browser.showsAIHome || browser.palette == .dark)
            if browser.showsAIHome {
                EasyAIHomeView(onSelect: browser.openAIPlatform)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            VisionCraftBackButton(tint: AccessibleWebTheme.colors.text) { onClose() }
                        }
                    }
            } else if let platform = browser.aiPlatform {
                NativeAIChat(browser: browser, platform: platform, initialDraft: platform == .gpt ? initialDraft : "", reviewReply: platform == .gpt ? reviewReply : nil) { browser.handleBack(onExhausted: onClose) }
                    .id(ObjectIdentifier(browser.webView))
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .statusBarHidden()
        .visionCraftHandlesBackNavigation()
    }
}

private struct ChatOption: Decodable, Identifiable, Equatable {
    let id, label: String
}

private struct ChatSnapshot: Decodable, Equatable {
    struct Block: Decodable, Equatable {
        let kind, text: String
        let rows: [[String]]
    }
    struct Message: Decodable, Identifiable, Equatable {
        let id, text: String
        let user: Bool
        let links: [ChatOption]
        let blocks: [Block]
    }
    let version, doc, path, title, panel, ticket, delivery: String
    let files: [String]
    let stopping: Bool
    let recent: [AIRecentHistorySection.Entry]
    let messages: [Message]
    let actions, controls, choices: [ChatOption]
}

private struct NativeAIChat: View {
    @ObservedObject var browser: AccessibleWebBrowserModel
    let platform: EasyAIPlatform
    let reviewReply: AIReplyReview?
    let back: () -> Void
    init(browser: AccessibleWebBrowserModel, platform: EasyAIPlatform, initialDraft: String,
         reviewReply: AIReplyReview?, back: @escaping () -> Void) {
        self.browser = browser
        self.platform = platform
        self.reviewReply = reviewReply
        self.back = back
        _draft = State(initialValue: initialDraft)
    }
    @Environment(\.scenePhase) private var phase
    @State private var state: ChatSnapshot?
    @State private var draft = ""
    @State private var draftsByPath: [String: (text: String, uncertain: String?)] = [:]
    @State private var draftPath: String?
    @State private var submitted = ""
    @State private var ticket = ""
    @State private var uncertainDraft: String?
    @State private var notice = ""
    @State private var panel: ChatOption?
    @State private var signOut = false
    @State private var account = false
    @State private var filePicker = false
    @State private var fileDocument = ""
    @FocusState private var editing: Bool
    private var theme: RatioExperience { AccessibleWebTheme.colors }
    private func tr(_ key: String) -> String { AppLocalization.string(key) }

    var body: some View {
        ZStack {
            // Give the adapter a real viewport without exposing web pixels, focus or touch targets.
            AccessibleWebSurface(webView: browser.webView, interactionAvailable: false)
                .opacity(0).allowsHitTesting(false).accessibilityHidden(true)
            VStack(spacing: 8) {
                if let state, !state.messages.isEmpty {
                    Text(verbatim: state.title).font(.headline).lineLimit(1)
                    ScrollViewReader { scroll in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 16) {
                                ForEach(state.messages) { item in
                                    VStack(alignment: .leading, spacing: 8) {
                                        ForEach(item.blocks.indices, id: \.self) { index in
                                            let block = item.blocks[index]
                                            if block.kind == "table" {
                                                ScrollView(.horizontal) {
                                                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                                                        ForEach(block.rows.indices, id: \.self) { row in
                                                            GridRow {
                                                                ForEach(block.rows[row].indices, id: \.self) { col in
                                                                    Text(verbatim: block.rows[row][col])
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            } else if block.kind == "code" {
                                                ScrollView(.horizontal) { Text(verbatim: block.text).monospaced() }
                                            } else { Text(verbatim: block.text) }
                                        }
                                    }.textSelection(.enabled)
                                        .visionCraftAndroidText(24)
                                        .padding(12)
                                        .background(item.user ? theme.surface.opacity(0.85) : Color.clear,
                                                    in: RoundedRectangle(cornerRadius: 16))
                                        .frame(maxWidth: .infinity, alignment: item.user ? .trailing : .leading)
                                        .id(item.id)
                                    ForEach(item.links) { link in
                                        if let url = URL(string: link.id), ["https","http"].contains(url.scheme) {
                                            Link(link.label, destination: url).padding(.horizontal)
                                        }
                                    }
                                }
                            }.padding(.horizontal)
                        }
                        .onChange(of: state.messages.last?.id, initial: true) { _, id in
                            if let id { scroll.scrollTo(id, anchor: .bottom) }
                        }
                    }
                } else {
                    VStack(spacing: 12) {
                        Image("AIPlatform" + platform.title).resizable().scaledToFit().frame(width: 80, height: 80)
                        Text(verbatim: tr("어디서 시작할까요?")).visionCraftAndroidText(24)
                    }.accessibilityHidden(true).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                VStack(alignment: .leading, spacing: 8) {
                    if let files = state?.files, !files.isEmpty { Text(verbatim: files.joined(separator: ", ")) }
                    if !notice.isEmpty { Text(verbatim: tr(notice)).font(.callout) }
                    else if uncertainDraft == draft {
                        Text(verbatim: tr("전송 여부를 확인할 수 없습니다. 대화를 확인해 주세요.")).font(.callout)
                    }
                    if let reviewReply, let state, !state.stopping,
                       let reply = state.messages.last, !reply.user, reviewReply.matches(reply.text) {
                        Button(tr("수정안 검토")) { reviewReply.open(reply.text) }
                    }
                    TextField(platform.inputPrompt, text: $draft, prompt: Text(verbatim: platform.inputPrompt).foregroundColor(theme.text.opacity(0.75)),
                              axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(1...5).visionCraftAndroidText(24).focused($editing)
                        .padding(.vertical, 4).frame(minHeight: 48)
                    ViewThatFits(in: .horizontal) {
                        HStack { Spacer(minLength: 0); buttons }
                        ScrollView(.horizontal) { HStack { buttons } }
                    }
                }
                .padding(8).background(theme.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(theme.outline).allowsHitTesting(false) }
                .padding(.horizontal).padding(.bottom, 8)
            }.foregroundStyle(theme.text).accessibilityHidden(panel != nil)
            if let panel {
                let choices = panel.id == "more" ? moreChoices : state?.panel == panel.id ? state?.choices ?? [] : []
                VisionCraftSelectionDialog(title: panel.label,
                    options: choices.map { .init(id: $0.id, title: $0.label) }, selectedID: "",
                    onSelect: { selected in
                        if panel.id == "more" { select(.init(id: selected.id, label: selected.title)) }
                        else if panel.id == "attach", selected.id == "file" {
                            fileDocument = state?.doc ?? ""
                            closePanel()
                            filePicker = true
                        } else { if panel.id != "logout" { self.panel = nil }; run("choose", selected.id) }
                    }, onDismiss: closePanel,
                    notices: state?.panel == panel.id && choices.isEmpty ? [.init(text: tr("사용 가능한 항목이 없습니다."))] : [])
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                VisionCraftBackButton(tint: theme.text) { if panel != nil { closePanel() } else { back() } }
            }
        }
        .accessibilityAction(.escape) { if panel != nil { closePanel() } else { back() } }
        .fileImporter(isPresented: $filePicker, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result { Task { await attach(url, document: fileDocument) } }
        }
        .sheet(isPresented: $account) {
            NavigationStack {
                AIAccountPage(platform: platform, signOut: signOut, store: browser.webView.configuration.websiteDataStore) { url in
                    guard account else { return }
                    draftsByPath.removeAll()
                    draftPath = nil
                    account = false
                    browser.navigate(url.absoluteString)
                }
                    .navigationTitle(tr(signOut ? "로그아웃" : "로그인")).toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button(tr("닫기")) { account = false } }
                    }
            }
        }
        .task(id: phase == .active && !account) {
            guard phase == .active, !account else { return }
            let view = browser.webView
            let language = AppLanguage.current().localizationCode ?? "ko"
            while !Task.isCancelled {
                let result = await browser.chatCall(
                    "return window.__rivoNativeChat?.snapshot(version, lang) ?? false",
                    arguments: ["version": state?.version ?? "", "lang": language], in: view)
                guard !Task.isCancelled else { return }
                if let dict = result as? [String: Any],
                   let data = try? JSONSerialization.data(withJSONObject: dict),
                   let next = try? JSONDecoder().decode(ChatSnapshot.self, from: data) {
                    if let previous = state, next.doc != previous.doc || next.path != previous.path { panel = nil }
                    if panel?.id == "logout", !next.actions.contains(where: { $0.id == "logout" }) { panel = nil }
                    if let previous = draftPath, previous != next.path, ticket.isEmpty {
                        draftsByPath[previous] = draft.isEmpty && uncertainDraft == nil ? nil : (draft, uncertainDraft)
                        let restored = draftsByPath.removeValue(forKey: next.path)
                        draft = restored?.text ?? ""
                        uncertainDraft = restored?.uncertain
                        notice = uncertainDraft == draft ? "전송 여부를 확인할 수 없습니다. 대화를 확인해 주세요." : ""
                    }
                    draftPath = next.path
                    state = next
                    let recent = next.recent.prefix(3).filter { platform.conversationAddress($0.path) != nil && !$0.title.isEmpty }
                    if !recent.isEmpty {
                        if AIRecentHistory.shared.lists[platform] != recent { AIRecentHistory.shared.lists[platform] = recent }
                    } else if next.actions.contains(where: { $0.id == "login" }) {
                        AIRecentHistory.shared.lists.removeValue(forKey: platform)
                    }
                    if !ticket.isEmpty, next.ticket == ticket, next.delivery != "sending" {
                        finish(next.delivery)
                    }
                } else if result == nil { state = nil }
                try? await Task.sleep(for: .milliseconds(ticket.isEmpty ? 550 : 200))
            }
        }
        .task(id: ticket) {
            guard !ticket.isEmpty else { return }
            try? await Task.sleep(for: .seconds(7))
            if !Task.isCancelled { finish("uncertain") }
        }
    }

    private var moreChoices: [ChatOption] {
        (state?.actions ?? [.init(id: "login", label: tr("로그인"))]) +
        [.init(id: "platforms", label: tr("다른 AI 플랫폼 이동"))]
    }

    @ViewBuilder private var buttons: some View {
        if let mode = state?.controls.first(where: { $0.id == "mode" }) {
            Button(mode.label) { select(mode) }.disabled(!ticket.isEmpty).frame(minHeight: 48)
        }
        icon("ellipsis", tr("더보기")) {
            editing = false
            panel = .init(id: "more", label: tr("더보기"))
        }.disabled(!ticket.isEmpty)
        ForEach(state?.controls.filter { $0.id != "mode" && ($0.id != "voice" || draft.isEmpty) } ?? []) { action in
            icon(action.id == "attach" ? "plus" : action.id == "endVoice" ? "phone.down.fill" : "waveform", action.label) { select(action) }
                .disabled(!ticket.isEmpty && action.id != "endVoice")
        }
        if state?.stopping == true {
            composerButton("stop.fill", tr("답변 중지")) { run("stop") }
        } else if !draft.isEmpty {
            composerButton(platform == .gemini ? "paperplane.fill" : "arrow.up", tr("보내기")) { send() }
                .disabled(!ticket.isEmpty || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || uncertainDraft == draft)
        }
    }
    private func composerButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.title3.bold()).accessibilityHidden(true)
                Text(verbatim: label).visionCraftAndroidText(18, weight: .semibold)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(minHeight: 48)
            .foregroundStyle(VisionCraftUI.fixedColor(0x14271E))
            .background(VisionCraftUI.fixedColor(0xCCE7D3), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func icon(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.bold()).frame(width: 48, height: 48)
                .background(theme.background.opacity(0.75), in: Circle())
        }.accessibilityLabel(label)
    }
    private func send() {
        guard ticket.isEmpty else { return }
        editing = false
        submitted = draft
        ticket = UUID().uuidString
        run("send", draft, ticket: ticket)
    }
    private func finish(_ status: String) {
        if status == "sent" {
            if draft == submitted { draft = "" }
            notice = ""; uncertainDraft = nil
        } else {
            notice = status == "uncertain" ? "전송 여부를 확인할 수 없습니다. 대화를 확인해 주세요." : "지금 보낼 수 없습니다. 입력한 내용은 남아 있습니다."
            uncertainDraft = status == "uncertain" ? submitted : nil
        }
        ticket = ""
    }
    private func attach(_ url: URL, document: String) async {
        let view = browser.webView
        let token = UUID().uuidString
        guard document == state?.doc else { notice = "이 기능을 지금 사용할 수 없습니다."; return }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        func part(_ operation: String, _ data: String = "", mime: String = "") async -> Bool {
            let result = await browser.chatCall(
                "return window.__rivoNativeChat?.filePart(doc,operation,token,data,mime) === true",
                arguments: ["doc":document,"operation":operation,"token":token,"data":data,"mime":mime], in: view)
            return result as? Bool == true
        }
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            guard await part("begin", url.lastPathComponent, mime: mime) else { throw CocoaError(.fileReadUnknown) }
            while let chunk = try handle.read(upToCount: 192 * 1024), !chunk.isEmpty {
                try Task.checkCancellation()
                guard await part("chunk",chunk.base64EncodedString()) else { throw CocoaError(.fileReadUnknown) }
            }
            guard await part("end") else { throw CocoaError(.fileReadUnknown) }
        } catch {
            _ = await part("cancel")
            notice = "이 기능을 지금 사용할 수 없습니다."
        }
    }

    private func closePanel() {
        if panel?.id != "more" { run("close") }
        panel = nil
    }
    private func select(_ action: ChatOption) {
        editing = false; panel = nil
        if action.id == "login" || action.id == "logout" { AIRecentHistory.shared.lists.removeValue(forKey: platform) }
        switch action.id {
        case "platforms": browser.showAIHome()
        case "login": signOut = false; account = true
        case "logout" where platform == .gemini: signOut = true; account = true
        default:
            if ["attach","history","model","mode","menu","extras","logout"].contains(action.id) {
                panel = action
            }
            run(action.id)
        }
    }
    private func run(_ id: String, _ argument: String = "", ticket request: String = "") {
        let view = browser.webView
        let doc = state?.doc ?? ""
        if id == "voice" { browser.prepareChatVoice(in: view) }
        notice = ""
        Task { @MainActor in
            let result = await browser.chatCall("return window.__rivoNativeChat?.act(doc,id,arg,ticket) === true",
                arguments: ["doc": doc,"id":id,"arg":argument,"ticket":request], in: view)
            guard view === browser.webView else { return }
            if result as? Bool != true {
                panel = nil
                if id == "send", ticket == request { finish("failed") }
                else if id != "close" { notice = "이 기능을 지금 사용할 수 없습니다." }
            }
        }
    }
}

/// A separate, user-opened account flow shares the service session with the chat adapter.
private struct AIAccountPage: UIViewRepresentable {
    let platform: EasyAIPlatform
    let signOut: Bool
    let store: WKWebsiteDataStore
    let finished: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(platform: platform, finished: finished) }
    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        let address: String = switch platform {
        case .gpt: "https://chatgpt.com/auth/login"
        case .claude: "https://claude.ai/login"
        case .gemini: signOut ? "https://accounts.google.com/SignOutOptions?continue=https%3A%2F%2Fgemini.google.com%2Fapp" : "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fgemini.google.com%2Fapp"
        }
        view.load(URLRequest(url: URL(string: address)!))
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.navigationDelegate = nil
        view.stopLoading()
    }
    final class Coordinator: NSObject, WKNavigationDelegate {
        let platform: EasyAIPlatform
        let finished: (URL) -> Void
        init(platform: EasyAIPlatform, finished: @escaping (URL) -> Void) { self.platform = platform; self.finished = finished }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard action.targetFrame?.isMainFrame != false else { decisionHandler(.allow); return }
            guard let url = action.request.url, url.scheme == "https", let host = url.host else { decisionHandler(.cancel); return }
            let provider = URL(string: platform.address)?.host
            let chatPath: String = switch platform {
            case .gemini: #"^/(?:(?:u/[0-9]+/)?app(?:/[\w-]+)?/?)?$"#
            case .gpt: #"^/(?:c/[\w-]+/?|g/[\w-]+(?:/c/[\w-]+)?/?)?$"#
            case .claude: #"^/(?:new|chat/[\w-]+)/?$"#
            }
            if host == provider, url.port == nil || url.port == 443,
               (url.path.isEmpty ? "/" : url.path).range(of: chatPath, options: .regularExpression) != nil {
                decisionHandler(.cancel); finished(url); return
            }
            let allowed = host == provider || ["auth.openai.com","auth0.openai.com","accounts.google.com",
                                              "appleid.apple.com","login.microsoftonline.com","login.live.com",
                                              "platform.claude.com","console.anthropic.com"].contains(host)
            decisionHandler(allowed ? .allow : .cancel)
        }
    }
}

private struct EasyAIHomeView: View {
    private let showsRivoAI = false
    @EnvironmentObject private var router: AppRouter
    let onSelect: (EasyAIPlatform) -> Void

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(spacing: 12) {
                    if showsRivoAI {
                        AIPlatformCard(platform: nil) { router.route = .localChat(conversationID: nil) }
                    }
                    ForEach(EasyAIPlatform.allCases) { platform in
                        AIPlatformCard(platform: platform) { onSelect(platform) }
                    }
                }
                .frame(maxWidth: 520)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: viewport.size.height)
            }
        }
    }

}

struct AIPlatformCard: View {
    let platform: EasyAIPlatform?
    var conversationTitle: String? = nil
    let action: () -> Void

    private let text = VisionCraftUI.fixedColor(0xF4F5EF)
    private let accent = VisionCraftUI.fixedColor(0xCCE7D3)
    private let ink = VisionCraftUI.fixedColor(0x14271E)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 23, style: .continuous)
        let brand = platform.map(platformBrandColor) ?? accent
        return Button(action: action) {
            HStack(spacing: 18) {
                (platform.map { Image("AIPlatform" + $0.title) } ?? Image(systemName: "bubble.left.and.bubble.right"))
                    .renderingMode(platform == .gemini ? .original : .template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(brand)
                    .opacity(0.90)
                    .frame(width: 44, height: 44)
                    .frame(width: 48)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    if let conversationTitle {
                        Text(verbatim: conversationTitle)
                            .visionCraftAndroidText(20, weight: .semibold)
                            .lineLimit(2)
                    }
                    Text(platform?.title ?? AppLocalization.string("리보 AI"))
                        .visionCraftAndroidText(conversationTitle == nil ? 22 : 16,
                                                weight: conversationTitle == nil ? .semibold : .regular)
                }
                .foregroundStyle(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.forward")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ink)
                    .frame(width: 44, height: 44)
                    .background(accent, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(minHeight: 88)
            .background(
                LinearGradient(stops: [.init(color: brand.opacity(0.24), location: 0),
                                       .init(color: .white.opacity(0.09), location: 0.32),
                                       .init(color: .white.opacity(0.045), location: 1)],
                               startPoint: .leading, endPoint: .trailing),
                in: shape
            )
            .background(conversationTitle == nil ? Color.clear : ink, in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.24)))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .multilineTextAlignment(.leading)
    }

    private func platformBrandColor(_ platform: EasyAIPlatform) -> Color {
        switch platform {
        case .claude: VisionCraftUI.fixedColor(0xD97757)
        case .gemini: VisionCraftUI.fixedColor(0x7AA7FA)
        case .gpt: VisionCraftUI.fixedColor(0xF4F5EF)
        }
    }
}
