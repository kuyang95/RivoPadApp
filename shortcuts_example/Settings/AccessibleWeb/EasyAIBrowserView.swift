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

    var historyAddress: String {
        switch self {
        case .claude: address + "new"
        case .gemini: address + "app"
        case .gpt: address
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
            if let swatch = AccessibleWebTheme.colors.homeSwatch {
                swatch.background.ignoresSafeArea()
            } else {
                RatioWidgetWallpaper(dark: browser.showsAIHome || browser.palette == .dark)
            }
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
    let version, doc, path, title, panel, ticket, delivery, consent: String
    let files: [String]
    let stopping, composerReady, requiresLogin, claudeChatAvailable: Bool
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
    @State private var loginCheckTimedOut = false
    @State private var loginCheckAttempt = 0
    @State private var state: ChatSnapshot?
    @State private var draft = ""
    @State private var draftsByPath: [String: (text: String, uncertain: String?)] = [:]
    @State private var draftPath: String?
    @State private var submitted = ""
    @State private var pendingMessage: ChatSnapshot.Message?
    @State private var submittedPath = ""
    @State private var submittedDocument = ""
    @State private var submittedIndex = 0
    @State private var priorUserTurns = 0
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
            if state?.requiresLogin == true {
                VStack(spacing: 12) {
                    Image("AIPlatform" + platform.title).renderingMode(.template)
                        .resizable().scaledToFit().frame(width: 88, height: 88)
                        .accessibilityLabel(Text(verbatim: platform.title))
                    Button { select(.init(id: "login", label: tr("로그인"))) } label: {
                        Text(verbatim: tr("로그인")).font(.title2.bold()).foregroundStyle(theme.homeSwatch?.background ?? Color(red: 0.08, green: 0.15, blue: 0.12))
                            .frame(maxWidth: 420, minHeight: 64)
                            .background(theme.homeSwatch?.foreground ?? Color(red: 0.8, green: 0.91, blue: 0.83), in: RoundedRectangle(cornerRadius: 16))
                    }.buttonStyle(.plain)
                }
                .foregroundStyle(theme.text)
            } else if platform == .claude && state?.claudeChatAvailable != true {
                VStack(spacing: 12) {
                    if loginCheckTimedOut {
                        Text(verbatim: tr("로그인 상태를 확인할 수 없습니다."))
                        Button(tr("다시 확인")) {
                            loginCheckTimedOut = false
                            loginCheckAttempt += 1
                            browser.webView.reload()
                        }
                    } else {
                        ProgressView().tint(theme.text)
                        Text(verbatim: tr("Claude 로그인 상태 확인 중"))
                    }
                }
                .foregroundStyle(theme.text)
                .task(id: loginCheckAttempt) {
                    loginCheckTimedOut = false
                    do { try await Task.sleep(for: .seconds(10)) } catch { return }
                    loginCheckTimedOut = true
                }
            } else {
                chatContent
            }
            if let panel {
                let choices = panel.id == "more" ? moreChoices : state?.panel == panel.id ? state?.choices ?? [] : []
                VisionCraftSelectionDialog(title: panel.label,
                    options: choices.map { .init(id: $0.id, title: $0.label) }, selectedID: "",
                    onSelect: { selected in
                        if panel.id == "more" || selected.id == "login" {
                            if panel.id != "more" { run("close") }
                            select(.init(id: selected.id, label: selected.title))
                        }
                        else if panel.id == "attach", selected.id == "file" {
                            fileDocument = state?.doc ?? ""
                            closePanel()
                            filePicker = true
                        } else {
                            if panel.id == "history" { pendingMessage = nil }
                            if panel.id != "logout" { self.panel = nil }
                            run("choose", selected.id)
                        }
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
        .fullScreenCover(isPresented: $account) {
            NavigationStack {
                AIAccountPage(platform: platform, signOut: signOut, store: browser.webView.configuration.websiteDataStore) { url in
                    guard account else { return }
                    pendingMessage = nil
                    draftsByPath.removeAll()
                    draftPath = nil
                    account = false
                    state = nil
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
                    if !next.requiresLogin, let previous = draftPath, previous != next.path, ticket.isEmpty {
                        draftsByPath[previous] = draft.isEmpty && uncertainDraft == nil ? nil : (draft, uncertainDraft)
                        let restored = draftsByPath.removeValue(forKey: next.path)
                        draft = restored?.text ?? ""
                        uncertainDraft = restored?.uncertain
                        notice = uncertainDraft == draft ? "전송 여부를 확인할 수 없습니다. 대화를 확인해 주세요." : ""
                    }
                    if !next.requiresLogin { draftPath = next.path }
                    if pendingMessage != nil {
                        let firstConversation = priorUserTurns == 0 && platform.conversationAddress(submittedPath) == nil &&
                            (platform.conversationAddress(next.path) != nil ||
                             (platform == .gpt && next.path.range(of: #"^/uc/[\w-]+/?$"#, options: .regularExpression) != nil))
                        if next.requiresLogin || (next.path != submittedPath && !firstConversation) ||
                            next.messages.lazy.filter(\.user).count > priorUserTurns {
                            pendingMessage = nil
                        }
                    }
                    state = next
                    if next.panel == "cookies" && !next.consent.isEmpty { panel = .init(id: "cookies", label: next.consent) }
                    else if panel?.id == "cookies" { panel = nil }
                    if next.panel == "signin", let id = panel?.id, ["history","attach","mode"].contains(id) {
                        panel = .init(id: "signin", label: tr("로그인"))
                    }
                    let recent = next.recent.prefix(3).filter { platform.conversationAddress($0.path) != nil && !$0.title.isEmpty }
                    if !recent.isEmpty {
                        if AIRecentHistory.shared.lists[platform] != recent { AIRecentHistory.shared.lists[platform] = recent }
                    } else if next.actions.contains(where: { $0.id == "login" }) {
                        AIRecentHistory.shared.lists.removeValue(forKey: platform)
                    }
                    if !ticket.isEmpty, platform == .gpt, next.ticket != ticket,
                       confirmsReloadedGPTTurn(next) {
                        finish("sent")
                    } else if !ticket.isEmpty, next.ticket == ticket, next.delivery != "sending" {
                        finish(next.delivery)
                    }
                } else if result == nil { state = nil }
                try? await Task.sleep(for: .milliseconds(ticket.isEmpty && state?.stopping != true ? 550 : 150))
            }
        }
        .task(id: ticket) {
            guard !ticket.isEmpty else { return }
            try? await Task.sleep(for: .seconds(16))
            if !Task.isCancelled { finish("uncertain") }
        }
    }

    private var chatContent: some View {
        let messages: [ChatSnapshot.Message] = {
            var transcript = state?.messages ?? []
            // A reply may arrive before the provider exposes the question.
            if let pendingMessage { transcript.insert(pendingMessage, at: min(submittedIndex, transcript.count)) }
            return transcript
        }()
        return VStack(spacing: 8) {
            if !messages.isEmpty {
                Image("AIPlatform" + platform.title)
                    .renderingMode(platform == .gemini ? .original : .template)
                    .resizable().scaledToFit()
                    .frame(width: 56, height: 56)
                    .accessibilityLabel(Text(verbatim: platform.title))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                ScrollViewReader { scroll in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            ForEach(messages) { item in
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
                                    .overlay {
                                        if item.user, theme.homeSwatch != nil {
                                            RoundedRectangle(cornerRadius: 16).strokeBorder(theme.outline)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: item.user ? .trailing : .leading)
                                    .id(item.id)
                                ForEach(item.links) { link in
                                    if let url = URL(string: link.id), ["https","http"].contains(url.scheme) {
                                        Link(link.label, destination: url).tint(theme.homeSwatch?.foreground).padding(.horizontal)
                                    }
                                }
                            }
                        }.padding(.horizontal)
                    }
                    .onChange(of: messages.last?.id, initial: true) { _, id in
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
                TextField(platform.inputPrompt, text: $draft, prompt: Text(verbatim: platform.inputPrompt).foregroundColor(theme.homeSwatch == nil ? theme.text.opacity(0.75) : VisionCraftUI.inputPlaceholder),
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
    }

    private var moreChoices: [ChatOption] {
        let voice = platform == .gpt ? [] : (state?.controls.filter { $0.id == "voice" || $0.id == "endVoice" } ?? [])
        return (state?.actions ?? [.init(id: "login", label: tr("로그인"))]) + voice +
            [.init(id: "platforms", label: tr("다른 AI 플랫폼 이동"))]
    }

    @ViewBuilder private var buttons: some View {
        let mode = state?.controls.first { $0.id == "mode" }
        Button(mode?.label ?? tr("채팅 모드")) {
            if let mode { select(.init(id: mode.id, label: tr("채팅 모드"))) }
        }
            .disabled(mode == nil || !ticket.isEmpty)
            .frame(minHeight: 48)
        icon("ellipsis", tr("더보기")) {
            editing = false
            panel = .init(id: "more", label: tr("더보기"))
        }.disabled(!ticket.isEmpty)
        let attach = state?.controls.first { $0.id == "attach" }
        icon("plus", tr("첨부")) { if let attach { select(attach) } }
            .disabled(attach == nil || !ticket.isEmpty)
        if platform == .gpt {
            let voice = state?.controls.first { $0.id == "voice" || $0.id == "endVoice" }
            icon(voice?.id == "endVoice" ? "phone.down.fill" : "waveform", voice?.label ?? tr("음성 대화")) {
                if let voice { select(voice) }
            }
            .disabled(voice == nil || (!ticket.isEmpty && voice?.id != "endVoice"))
        }
        let stopping = state?.stopping == true
        let sendEnabled = state?.composerReady == true && ticket.isEmpty &&
            !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && uncertainDraft != draft
        composerButton(
            stopping ? "stop.fill" : (platform == .gemini ? "paperplane.fill" : "arrow.up"),
            stopping ? tr("답변 중지") : tr("보내기"),
            enabled: stopping || sendEnabled
        ) {
            if stopping { run("stop") }
            else { send() }
        }
    }
    private func composerButton(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.title3.bold()).accessibilityHidden(true)
                Text(verbatim: label).visionCraftAndroidText(18, weight: .semibold)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(minHeight: 48)
            .foregroundStyle(HomeColorRole.background.media(0x14271E))
            .background(HomeColorRole.foreground.media(0xCCE7D3).opacity(enabled ? 1 : 0.55),
                        in: RoundedRectangle(cornerRadius: 14))
        }
        .disabled(!enabled)
    }

    private func icon(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.bold()).frame(width: 48, height: 48)
                .background(theme.background.opacity(0.75), in: Circle())
        }.accessibilityLabel(label)
    }
    private func confirmsReloadedGPTTurn(_ next: ChatSnapshot) -> Bool {
        guard next.doc.split(separator: ":").first != submittedDocument.split(separator: ":").first else { return false }
        let sameChat = next.path == submittedPath
        let newChat = priorUserTurns == 0 && platform.conversationAddress(submittedPath) == nil
            && (platform.conversationAddress(next.path) != nil ||
             next.path.range(of: #"^/uc/[\w-]+/?$"#, options: .regularExpression) != nil)
        guard sameChat || newChat else { return false }
        let turns = next.messages.filter(\.user)
        guard turns.count == priorUserTurns + 1, let latest = turns.last else { return false }
        return latest.text.split(whereSeparator: \.isWhitespace) == submitted.split(whereSeparator: \.isWhitespace)
    }

    private func send() {
        guard ticket.isEmpty else { return }
        editing = false
        submittedDocument = state?.doc ?? ""
        submittedPath = state?.path ?? ""
        submittedIndex = state?.messages.count ?? 0
        priorUserTurns = state?.messages.filter(\.user).count ?? 0
        submitted = draft
        ticket = UUID().uuidString
        pendingMessage = .init(id: ticket, text: submitted, user: true, links: [],
                               blocks: [.init(kind: "text", text: submitted, rows: [])])
        run("send", submitted, ticket: ticket)
    }
    private func finish(_ status: String) {
        if status == "sent" {
            if draft == submitted { draft = "" }
            notice = ""; uncertainDraft = nil
        } else {
            pendingMessage = nil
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
        if panel?.id == "cookies" { panel = nil; browser.showAIHome(); return }
        if panel?.id != "more" { run("close") }
        panel = nil
    }
    private func select(_ action: ChatOption) {
        editing = false; panel = nil
        if action.id == "newChat" { pendingMessage = nil }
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
    func makeUIView(context: Context) -> UIView {
        let root = UIView()
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        let appearance = AccessibleWebTheme.script + GoogleSignInPage.source + "\n" + AIAccountAppearance.source
        configuration.userContentController.addUserScript(WKUserScript(source: appearance, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.mount(view, in: root)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        let address: String = switch platform {
        case .gpt: platform.address
        case .claude: "https://claude.ai/login"
        case .gemini: signOut ? "https://accounts.google.com/SignOutOptions?continue=https%3A%2F%2Fgemini.google.com%2Fapp" : "https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fgemini.google.com%2Fapp"
        }
        view.load(URLRequest(url: URL(string: address)!))
        return root
    }
    func updateUIView(_ view: UIView, context: Context) {}
    static func dismantleUIView(_ view: UIView, coordinator: Coordinator) { coordinator.dispose() }
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let platform: EasyAIPlatform
        let finished: (URL) -> Void
        private var firstRequest = true
        private var completed = false
        private var visitedAuth = false
        private var addressObserver: NSKeyValueObservation?
        private weak var root: UIView?
        private weak var main: WKWebView?
        private var popup: WKWebView?
        func mount(_ webView: WKWebView, in root: UIView) {
            self.root = root
            main = webView
            visitedAuth = platform != .gpt
            addressObserver = webView.observe(\.url, options: [.new]) { [weak self] _, change in
                guard let url = change.newValue ?? nil else { return }
                Task { @MainActor [weak self] in
                    guard let self, self.visitedAuth, self.isChat(url) else { return }
                    self.complete(url)
                }
            }
            addPage(webView, to: root)
        }
        private func addPage(_ webView: WKWebView, to root: UIView) {
            webView.frame = root.bounds
            webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            webView.isOpaque = false
            webView.backgroundColor = UIColor(AccessibleWebTheme.colors.background)
            root.addSubview(webView)
        }
        private func allowed(_ url: URL) -> Bool {
            guard url.scheme == "https", url.port == nil || url.port == 443, url.user == nil, url.password == nil,
                  let host = url.host else { return false }
            return host == URL(string: platform.address)?.host ||
                ["auth.openai.com","auth0.openai.com","accounts.google.com","appleid.apple.com","login.microsoftonline.com",
                 "login.live.com","platform.claude.com","console.anthropic.com"].contains(host)
        }
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            guard popup == nil, webView === main, action.targetFrame == nil, let root,
                  let source = webView.url, allowed(source), let url = action.request.url,
                  allowed(url) || url.absoluteString == "about:blank" else { return nil }
            let child = WKWebView(frame: root.bounds, configuration: configuration)
            child.navigationDelegate = self
            child.uiDelegate = self
            popup = child
            main?.accessibilityElementsHidden = true
            addPage(child, to: root)
            return child
        }
        func webViewDidClose(_ webView: WKWebView) {
            guard webView === popup else { return }
            disposePage(webView)
            popup = nil
            main?.accessibilityElementsHidden = false
        }
        private func disposePage(_ webView: WKWebView?) {
            webView?.stopLoading()
            webView?.navigationDelegate = nil
            webView?.uiDelegate = nil
            webView?.removeFromSuperview()
        }
        func dispose() { addressObserver?.invalidate(); completed = true; disposePage(popup); popup = nil; disposePage(main) }
        private func complete(_ url: URL) {
            guard !completed else { return }
            completed = true
            finished(url)
        }
        private func isChat(_ url: URL) -> Bool {
            guard allowed(url), url.host == URL(string: platform.address)?.host else { return false }
            let chatPath: String = switch platform {
            case .gemini: #"^/(?:(?:u/[0-9]+/)?app(?:/[\w-]+)?/?)?$"#
            case .gpt: #"^/(?:c/[\w-]+/?|g/[\w-]+(?:/c/[\w-]+)?/?)?$"#
            case .claude: #"^/(?:new|chat/[\w-]+)/?$"#
            }
            return (url.path.isEmpty ? "/" : url.path).range(of: chatPath, options: .regularExpression) != nil
        }
        init(platform: EasyAIPlatform, finished: @escaping (URL) -> Void) { self.platform = platform; self.finished = finished }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard action.targetFrame?.isMainFrame != false else { decisionHandler(.allow); return }
            guard let url = action.request.url else { decisionHandler(.cancel); return }
            if (webView === popup || action.targetFrame == nil), url.absoluteString == "about:blank" {
                decisionHandler(.allow); return
            }
            guard allowed(url) else { decisionHandler(.cancel); return }
            guard webView === main, action.targetFrame != nil else { decisionHandler(.allow); return }
            let initialGPT = firstRequest && platform == .gpt && url.absoluteString == platform.address
            firstRequest = false
            if !initialGPT && isChat(url) && visitedAuth {
                decisionHandler(.cancel); complete(url); return
            }
            if !isChat(url) { visitedAuth = true }
            decisionHandler(.allow)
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
    @Environment(\.homeColorIndex) private var homeColorIndex
    let platform: EasyAIPlatform?
    var conversationTitle: String? = nil
    let action: () -> Void

    private var text: Color { HomeColorRole.foreground.media(0xF4F5EF) }
    private var accent: Color { HomeColorRole.foreground.media(0xCCE7D3) }
    private var ink: Color { HomeColorRole.background.media(0x14271E) }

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
                    .opacity(platform == nil && homeColorIndex >= 0 ? 1 : 0.90)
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
            .background {
                if homeColorIndex < 0 {
                    shape.fill(LinearGradient(stops: [.init(color: brand.opacity(0.24), location: 0),
                                       .init(color: HomeColorRole.foreground.media(0xFFFFFF).opacity(0.09), location: 0.32),
                                       .init(color: HomeColorRole.foreground.media(0xFFFFFF).opacity(0.045), location: 1)],
                               startPoint: .leading, endPoint: .trailing))
                } else {
                    shape.fill(LinearGradient(colors: [VisionCraftHomeUI.raisedTop, VisionCraftUI.background],
                                              startPoint: .leading, endPoint: .trailing))
                }
            }
            .background(conversationTitle == nil ? Color.clear : ink, in: shape)
            .overlay(shape.strokeBorder(homeColorIndex >= 0 ? text : HomeColorRole.foreground.media(0xFFFFFF).opacity(0.24)))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .multilineTextAlignment(.leading)
    }

    private func platformBrandColor(_ platform: EasyAIPlatform) -> Color {
        switch platform {
        case .claude: VisionCraftUI.fixedColor(0xD97757)
        case .gemini: VisionCraftUI.fixedColor(0x7AA7FA)
        case .gpt: HomeColorRole.foreground.media(0xF4F5EF)
        }
    }
}
