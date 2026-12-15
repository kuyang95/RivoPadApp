//
//  shortcuts_exampleApp.swift
//  shortcuts_example
//
//  Created by meee on 1/30/26.
//
import SwiftUI
import RivoDocumentEngine
import UniformTypeIdentifiers
import UIKit

@main
struct shortcuts_exampleApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appSettings =
        AppSettingsStore.shared
    @StateObject private var appFonts =
        AppFontCatalogStore.shared
    @StateObject private var shortcutRouter = ShortcutRouter()
    @StateObject private var appRouter = AppRouter()
    @StateObject private var rivoRemoteManager =
        RivoRemoteManager()
    @StateObject private var rivoButtonGestureInterpreter =
        RivoButtonGestureInterpreter()
    @StateObject private var rivoRemoteControlCenter =
        RivoRemoteControlCenter()
    @StateObject private var rivoScreenRemoteControlCenter =
        RivoScreenRemoteControlCenter()
    @StateObject private var visionLinkManager =
        VisionLinkManager()
    @AppStorage("display.app.interfaceInverted")
    private var isAppInterfaceInverted = false
    @AppStorage("display.app.orientation")
    private var appDisplayOrientation =
        AppDisplayOrientation.automatic.rawValue

    @State private var path = NavigationPath()   // ✅ App이 path 관리
    @State private var didHandleDirectScannerLaunch = false
    @State private var isConsumingSharedInbox = false
    @State private var sharedInboxError: String?

    init() {
        DocumentEngineAppleServices.install()
        //UIApplication.shared.isIdleTimerDisabled = true

        guard ProcessInfo.processInfo.environment[
            "XCTestConfigurationFilePath"
        ] == nil else {
            return
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--local-llm-benchmark") {
            return
        }
        #endif
        LauncherNewsBackgroundTasks.register()
        FirebaseRuntime.configureIfAvailable()
        AppBootstrap.prepareAppGroup()
        _ = TTSManager.shared
        AppAudioManager.shared.configure()
       }
    
    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $path) {
                AppHomeRoot()
                    .environmentObject(shortcutRouter)
                    .navigationDestination(for: AppRoute.self) { event in
                        Group {
                            switch event {
                        case .settings:
                            AppSettingsView()
                        case .allSettings:
                            HomeAllSettingsView()
                        case .standardHome:
                            HomeView()
                        case .aiWeb:
                            AccessibleWebBrowserView(aiWeb: true)
                        case .aiConversation(let platform, let path):
                            AccessibleWebBrowserView(aiWeb: true, initialAIPlatform: platform, initialAIPath: path)
                        case .easyBrowser:
                            AccessibleWebBrowserView()
                        case .listening:
                            ListeningView()
                                .homeColorPreference()
                        case .easyMail:
                            AccessibleWebBrowserView(easyMail: true)
                        case .easyYouTube:
                            AccessibleWebBrowserView(easyYouTube: true)
                        case .mediaWidget(let kind):
                            RatioMediaWidgetScreen(kind: kind)
                                .homeColorPreference()
                        case .releaseNotes:
                            HelpReleaseNotesView(
                                notes: (try? HelpContentLibrary.releaseNotes(
                                    language: appSettings.appLanguage
                                )) ?? []
                            )
                        case .help:
                            HelpGuideView(
                                language:
                                    appSettings
                                    .appLanguage,
                                onAction: openHelpGuideAction
                            )
                        case .chatHistory:
                            ChatHistoryView()
                                .homeColorPreference()
                        case .aiDocument:
                            AIDocumentSelectionView()
                                .documentColorPreference()
                        case .localChat(let conversationID):
                            LLMContentView(
                                intent: .textChat(
                                    conversationID: conversationID
                                )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(.localAIChat)
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(.localAIChat)
                            }
                        case .translation(
                            let initialText,
                            let automaticallyStarts
                        ):
                            TranslationView(
                                initialText:
                                    initialText,
                                automaticallyStarts:
                                    automaticallyStarts
                            )
                        case .webQuestion(
                            let initialURL,
                            let autoLoad
                        ):
                            WebQuestionView(
                                initialURL:
                                    initialURL,
                                autoLoad:
                                    autoLoad
                            )
                        case .sharedWebQuestion(
                            let initialURL,
                            let automaticallyStartsVoiceInput
                        ):
                            WebQuestionView(
                                initialURL:
                                    initialURL,
                                autoLoad: true,
                                automaticallyStartsSharedVoiceInput:
                                    automaticallyStartsVoiceInput
                            )
                        case .webSearch(
                            let initialQuery,
                            let autoSearch,
                            let speaksAnswer
                        ):
                            WebSearchView(
                                initialQuery:
                                    initialQuery,
                                autoSearch:
                                    autoSearch,
                                speaksAnswer:
                                    speaksAnswer
                            )
                        case .webPageQuestion(
                            let content,
                            let question
                        ):
                            LLMContentView(
                                intent:
                                    .webPageQA(
                                        content:
                                            content,
                                        question:
                                            question
                                    )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localAIChat
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localAIChat
                                    )
                            }
                        case .webSearchQuestion(
                            let response,
                            let question,
                            let speaksResponse
                        ):
                            LLMContentView(
                                intent:
                                    .webSearchQA(
                                        response:
                                            response,
                                        question:
                                            question,
                                        speaksResponse:
                                            speaksResponse
                                    )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localAIChat
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localAIChat
                                    )
                            }
                        case .launcherQuestion(let question):
                            LLMContentView(intent: .launcherQuestion(question: question))
                                .onAppear { rivoScreenRemoteControlCenter.activate(.localAIChat) }
                                .onDisappear { rivoScreenRemoteControlCenter.deactivate(.localAIChat) }
                        case .voiceQuestion(let question):
                            LLMContentView(
                                intent: .voiceQuestion(
                                    question: question
                                )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(.localAIChat)
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(.localAIChat)
                            }
                        case .sharedTextQuestion(
                            let text,
                            let automaticallyStartsVoiceInput
                        ):
                            // 공유 → 음성 모드는 Android VoiceQueryActivity 와 같은
                            // 전용 음성 질의 화면, 채팅 모드는 AI 대화 화면.
                            if automaticallyStartsVoiceInput {
                                VoiceQueryResponseView(
                                    source: .text(text, kind: .text)
                                ).homeColorPreference()
                            } else {
                                LLMContentView(
                                    intent: .sharedTextQuestion(
                                        text: text,
                                        automaticallyStartsVoiceInput: false
                                    )
                                )
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(.localAIChat)
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(.localAIChat)
                                }
                            }
                        case .sharedAttachmentQuestion(
                            let attachment,
                            let automaticallyStartsVoiceInput
                        ):
                            if automaticallyStartsVoiceInput {
                                VoiceQueryResponseView(
                                    source: .attachment(attachment)
                                ).homeColorPreference()
                            } else {
                                LLMContentView(
                                    intent:
                                        .sharedAttachmentQuestion(
                                            attachment:
                                                attachment,
                                            automaticallyStartsVoiceInput: false
                                        )
                                )
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .localAIChat
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .localAIChat
                                        )
                                }
                            }
                        case .voiceAction:
                            LocalVoiceActionView(
                                onRoute: {
                                    replaceNavigation(
                                        with: $0
                                    )
                                },
                                onFileImport: {
                                    path = NavigationPath()
                                    Task { @MainActor in
                                        await Task.yield()
                                        appRouter
                                            .requestFileImport()
                                    }
                                },
                                onClose: {
                                    path = NavigationPath()
                                }
                            )
                            .homeColorPreference()
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(.voiceAction)
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(.voiceAction)
                            }
                        case .sharedInbox:
                            SharedInboxView {
                                item in
                                await openSharedInboxItem(
                                    item
                                )
                            }
                        case .documentLibrary:
                            DocumentLibraryView()
                                .documentColorPreference()
                        case .localDocument(let fileURL):
                            Group {
                                let pathExtension = fileURL
                                    .pathExtension.lowercased()
                                if pathExtension == "xlsx" {
                                    ExcelWorkbookView(fileURL: fileURL)
                                } else if pathExtension == "xls" {
                                    LegacyXLSConversionView(
                                        fileURL: fileURL
                                    )
                                } else if [
                                    "hwp", "hwpx",
                                ].contains(pathExtension) {
                                    HWPDocumentView(
                                        fileURL: fileURL
                                    )
                                } else if [
                                    "doc", "docx", "docs",
                                ].contains(pathExtension) {
                                    WordDocumentView(
                                        fileURL: fileURL
                                    )
                                } else {
                                    LocalDocumentView(fileURL: fileURL)
                                }
                            }
                                .documentColorPreference()
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .localDocumentReader
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .localDocumentReader
                                    )
                                }
                        case .originalDocument(
                            let documentID
                        ):
                            OriginalDocumentHostView(
                                documentID: documentID
                            )
                            .documentColorPreference()
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                            }
                        case .localTextDocument(
                            let title,
                            let text
                        ):
                            LocalDocumentView(
                                title: title,
                                text: text
                            )
                            .documentColorPreference()
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                                }
                        case .imageTextDocument(let image):
                            ImageTextDocumentView(
                                image: image
                            )
                            .documentColorPreference()
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                            }
                        case .textEditorDocument(let fileURL):
                            TextEditorViewerView(
                                fileURL: fileURL
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                            }
                        case .textEditorText(
                            let title,
                            let text
                        ):
                            TextEditorViewerView(
                                title: title,
                                text: text
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                            }
                        case .textEditorImage(let image):
                            TextEditorViewerView(
                                image: image
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localDocumentReader
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localDocumentReader
                                    )
                            }
                        case .documentQuestion(
                            let document,
                            let question
                        ):
                            LLMContentView(
                                intent: .documentQA(
                                    document: document,
                                    question: question
                                )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(.localAIChat)
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(.localAIChat)
                            }
                        case .readerLibrary:
                            ReaderLibraryView()
                                .homeColorPreference()
                        case .epubReader(let fileURL):
                            EPUBReaderView(fileURL: fileURL)
                                .homeColorPreference()
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .publicationReader
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .publicationReader
                                        )
                                }
                        case .rivoRemote:
                            RivoRemoteView()
                        case .visionLink:
                            VisionLinkView()
                                .homeColorPreference()
                        case .magnifier:
                            MagnifierView(mode: .magnifier)
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(.magnifier)
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(.magnifier)
                                }
                                .visionCraftCameraScreen()
                        case .liveTextReader:
                            MagnifierView(mode: .liveTextReader)
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .liveTextReader
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .liveTextReader
                                        )
                                }
                                .visionCraftCameraScreen()
                        case .imageDescriptionCamera:
                            MagnifierView(
                                mode:
                                    .imageDescription
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .magnifier
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .magnifier
                                    )
                            }
                            .visionCraftCameraScreen()
                        case .photoReview:
                            PhotoReviewView()
                        case .imageAnalysisPhoto:
                            PhotoReviewView(startsWithImageDescription: true)
                        case .cameraAskAI:
                            MagnifierView(mode: .askAI)
                                .onAppear {
                                    rivoScreenRemoteControlCenter.activate(.magnifier)
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter.deactivate(.magnifier)
                                }
                                .visionCraftCameraScreen()
                        case .capturedImageAnalysis(
                            let image,
                            let question
                        ):
                            LLMContentView(
                                intent:
                                    .capturedImageAnalysis(
                                        image:
                                            image,
                                        question:
                                            question
                                    )
                            )
                            .onAppear {
                                rivoScreenRemoteControlCenter
                                    .activate(
                                        .localAIChat
                                    )
                            }
                            .onDisappear {
                                rivoScreenRemoteControlCenter
                                    .deactivate(
                                        .localAIChat
                                    )
                            }
                        case .documentScanning:
                            DocumentScanRootView()
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .documentScanner
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .documentScanner
                                        )
                                }
                        case .OCRResult (let image):
                            OCRResultView(image: image)
                            }
                        }
                        .visionCraftRouteBackButton()
                        .cameraAppearance(enabled: event.usesCameraColors)
                    }
                    .navigationDestination(for: ShortcutRouter.IntentEvent.self) { event in
                        Group {
                            switch event {
                        case .documentQA(let document, let question, _):
                            LLMContentView(intent: .documentQA(document: document, question: question))
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(.localAIChat)
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(.localAIChat)
                                }
                            
                        case .imageQA(url: let url, question: let question, token: _):
                            LLMContentView(intent: .imageAnalysis(imageURL: url, question: question))
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(.localAIChat)
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(.localAIChat)
                                }
                            
                        case .importImage:
                            DocumentScanRootView()
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .documentScanner
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .documentScanner
                                        )
                                }
                            
                        case .documentScanning:
                            DocumentScanRootView()
                                .onAppear {
                                    rivoScreenRemoteControlCenter
                                        .activate(
                                            .documentScanner
                                        )
                                }
                                .onDisappear {
                                    rivoScreenRemoteControlCenter
                                        .deactivate(
                                            .documentScanner
                                        )
                                }
                            
                        case .voiceQuery(image: let image, document: let document):
                         
                            if let image {
                                  let _ = RVLogger.d("무사히?2")
                                  VoiceQueryResponseView(source: .image(image)).homeColorPreference()
                              } else if let document {
                                  let _ = RVLogger.d("무사히?2")
                                  VoiceQueryResponseView(source: .text(document)).homeColorPreference()
                              } else {
                                  EmptyView()
                              }
                            }
                        }
                        .visionCraftRouteBackButton()
                        .cameraAppearance(enabled: event.usesCameraColors)
                    }
               
            }
            .environmentObject(appSettings)
            .preferredColorScheme(appSettings.appTheme.colorScheme)
            .environmentObject(appRouter)
            .environmentObject(rivoRemoteManager)
            .environmentObject(rivoRemoteControlCenter)
            .environmentObject(
                rivoScreenRemoteControlCenter
            )
            .environmentObject(visionLinkManager)
            .overlay {
                ZStack {
                    if isAppInterfaceInverted {
                        Color.white
                            .blendMode(.difference)
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                    }
                    if rivoRemoteControlCenter.isMenuPresented {
                        RivoQuickMenuOverlay(
                            controlCenter: rivoRemoteControlCenter,
                            onCommand: performRivoRemoteCommand
                        )
                    } else if rivoRemoteControlCenter
                                .isCommandModeActive {
                        RivoCommandModeOverlay(
                            controlCenter:
                                rivoRemoteControlCenter
                        )
                    }
                }
            }
            .animation(
                .easeInOut(duration: 0.2),
                value:
                    rivoRemoteControlCenter.isMenuPresented
                        || rivoRemoteControlCenter
                            .isCommandModeActive
            )
            .onChange(of: appRouter.selectedHomeRequestID) { _, _ in path = NavigationPath() }
            .task {
                #if DEBUG
                if await LocalLLMBenchmark.runIfRequested() { return }
                #endif
                LauncherNewsRefresh.applicationActive(scenePhase == .active)
                visionLinkManager
                    .setApplicationActive(
                        scenePhase == .active
                    )
                openScannerFromLaunchArgumentsIfNeeded()
                shortcutRouter.consumeLastIfNeeded()
                consumeSharedInboxIfNeeded()
                await appFonts.prepare()
            }
            .onOpenURL { url in
                handleIncomingURL(url)
            }
          //  .onAppear { router.consumeLastIfNeeded() }
            .onChange(of: scenePhase) { _, phase in
                LauncherNewsRefresh.applicationActive(phase == .active)
                if phase == .background {
                    LauncherNewsBackgroundTasks.schedule()
                    AIRecentHistory.shared.lists.removeAll()
                }
                visionLinkManager
                    .setApplicationActive(
                        phase == .active
                    )
                if phase == .active {
                   //  UIApplication.shared.isIdleTimerDisabled = true
                    shortcutRouter.consumeLastIfNeeded()
                    consumeSharedInboxIfNeeded()
                }
            }
            .onChange(
                of:
                    rivoScreenRemoteControlCenter
                    .activeScreen
            ) { _, screen in
                rivoRemoteControlCenter
                    .updateActiveScreen(screen)
            }
            .onChange(of: shortcutRouter.intentEvent) { _, dest in
                guard let dest else { return }

                // (선택) 항상 Home부터 시작하고 싶으면:
                // path = NavigationPath()

                path.append(dest)          // ✅ App이 push 처리
                shortcutRouter.intentEvent = nil   // ✅ 이벤트 소비
            }
            .onChange(
                of: shortcutRouter.appDestination
            ) { _, destination in
                guard let destination else {
                    return
                }
                openAppDestination(
                    destination
                )
                shortcutRouter.appDestination = nil
            }
            .onChange(of: appRouter.route) { _, route in
                guard let route else { return }
                path.append(route)
                appRouter.route = nil
            }
            .onReceive(
                rivoRemoteManager.$latestInputBatch
            ) { inputs in
                guard !inputs.isEmpty else {
                    return
                }
                rivoButtonGestureInterpreter
                    .receive(inputs)
            }
            .onReceive(
                rivoButtonGestureInterpreter.$latestBatch
            ) { inputs in
                for input in inputs {
                    routeRivoRemoteInput(input)
                }
            }
            .onChange(of: rivoRemoteManager.state) {
                oldState,
                newState in
                if oldState.isReady,
                   !newState.isReady {
                    rivoButtonGestureInterpreter
                        .releaseAll()
                }
            }
            .alert(
                "공유 항목을 열지 못했습니다",
                isPresented: Binding(
                    get: {
                        sharedInboxError != nil
                    },
                    set: { isPresented in
                        if !isPresented {
                            sharedInboxError = nil
                        }
                    }
                )
            ) {
                Button("확인", role: .cancel) {
                    sharedInboxError = nil
                }
            } message: {
                Text(
                    sharedInboxError
                        ?? AppLocalization.string(
                            "알 수 없는 오류입니다."
                        )
                )
            }
            .overlay { VisionCraftSplashShine().homeColorPreference() }
            
        }
        .environment(
            \.font,
            appFonts.font(
                languageCode:
                    appSettings
                    .appLanguage
                    .effectiveLanguageCode
            )
        )
        .environment(
            \.visionCraftAppFontName,
            appFonts.fontName(
                languageCode:
                    appSettings
                    .appLanguage
                    .effectiveLanguageCode
            )
        )
        .environment(
            \.locale,
            appSettings.appLanguage.locale
        )
    }

    private func openScannerFromLaunchArgumentsIfNeeded() {
        guard !didHandleDirectScannerLaunch,
              Self.shouldOpenScanner(
                  arguments: ProcessInfo.processInfo.arguments,
                  environment: ProcessInfo.processInfo.environment
              ) else {
            return
        }
        didHandleDirectScannerLaunch = true
        path = NavigationPath()
        path.append(AppRoute.documentScanning)
    }

    private func handleIncomingURL(_ url: URL) {
        if url.isFileURL {
            Task { @MainActor in
                do {
                    let route = try await
                        PersistentOriginalDocumentOpening
                        .route(for: url)
                    replaceNavigation(with: route)
                } catch {
                    sharedInboxError = error.localizedDescription
                }
            }
            return
        }
        if url.scheme?.lowercased() == "rivopad",
           url.host?.lowercased()
            == "share-inbox" {
            consumeSharedInboxIfNeeded()
            return
        }
        guard let destination =
                AppDeepLinkRouter.destination(
                    for: url
                ) else {
            return
        }
        openAppDestination(destination)
    }

    private func openAppDestination(
        _ destination:
            AppDeepLinkDestination
    ) {
        let route: AppRoute
        switch destination {
        case .settings:
            route = .settings
        case .ai:
            route = .chatHistory
        case .aiNew:
            route = .localChat(
                conversationID: nil
            )
        case .aiHistory:
            route = .chatHistory
        case .reader:
            route = .readerLibrary
        case .camera:
            route = .magnifier
        case .magnifier:
            route = .magnifier
        case .liveText:
            route = .liveTextReader
        case .voiceAction:
            route = .voiceAction
        case .scanner:
            route = .documentScanning
        case .files:
            route = .documentLibrary
        case .textViewer:
            let text = HomeTextSourcePolicy.availableClipboardText(
                UIPasteboard.general.string
            )
            route = .textEditorText(
                title: AppLocalization.string(text == nil ? "텍스트" : "클립보드 텍스트"),
                text: text ?? ""
            )
        case .rivo:
            route = .rivoRemote
        case .visionLink:
            route = .visionLink
        }
        replaceNavigation(with: route)
    }

    private func consumeSharedInboxIfNeeded() {
        guard !isConsumingSharedInbox else {
            return
        }
        isConsumingSharedInbox = true
        Task { @MainActor in
            defer {
                isConsumingSharedInbox = false
            }
            do {
                let items = try
                        SharedInboxStore.shared
                        .pendingItems()
                guard let item = items.first
                else {
                    return
                }
                if items.count > 1 {
                    replaceNavigation(
                        with: .sharedInbox
                    )
                    return
                }
                let route = try await route(
                    for: item
                )
                try SharedInboxStore.shared
                    .remove(item)
                replaceNavigation(with: route)
            } catch {
                sharedInboxError =
                    error.localizedDescription
            }
        }
    }

    private func openSharedInboxItem(
        _ item: SharedInboxItem
    ) async -> Bool {
        do {
            let destination =
                try await route(
                    for: item
                )
            try SharedInboxStore.shared
                .remove(item)
            path = NavigationPath()
            path.append(
                AppRoute.sharedInbox
            )
            path.append(destination)
            return true
        } catch {
            sharedInboxError =
                error.localizedDescription
            return false
        }
    }

    private func route(
        for item: SharedInboxItem
    ) async throws -> AppRoute {
        switch item.kind {
        case .text:
            guard let text = item.text?
                .trimmingCharacters(
                    in: .whitespacesAndNewlines
                ),
            !text.isEmpty else {
                throw SharedInboxStoreError
                    .emptyText
            }
            if let url =
                    WebURLInputParser
                    .firstWebURL(
                        in: text
                    ) {
                return .sharedWebQuestion(
                    initialURL:
                        url.absoluteString,
                    automaticallyStartsVoiceInput:
                        appSettings
                        .sharedTextEntryMode
                        .automaticallyStartsVoiceInput
                )
            }
            guard let plan =
                    SharedTextEntryPlan.make(
                        rawText: text,
                        mode:
                            appSettings
                            .sharedTextEntryMode
                    ) else {
                throw SharedInboxStoreError
                    .emptyText
            }
            return .sharedTextQuestion(
                text: plan.text,
                automaticallyStartsVoiceInput:
                    plan
                    .automaticallyStartsVoiceInput
            )
        case .image:
            let url = try SharedInboxStore
                .shared.payloadURL(for: item)
            let contentType =
                UTType(
                    item.typeIdentifier
                        ?? ""
                )
                ?? UTType(
                    filenameExtension:
                        url.pathExtension
                )
            let attachment =
                try await
                ChatAttachmentStore.shared
                .importImage(
                    from: url,
                    mimeType:
                        contentType?
                        .preferredMIMEType
                        ?? "image/jpeg"
                )
            return sharedAttachmentRoute(
                attachment,
                mode:
                    appSettings
                    .sharedTextEntryMode
            )
        case .file:
            let url = try SharedInboxStore
                .shared.payloadURL(for: item)
            let contentType = UTType(
                item.typeIdentifier ?? ""
            )
                ?? UTType(
                    filenameExtension:
                        url.pathExtension
                )
            if contentType?
                .conforms(to: .image) == true {
                return try await
                    sharedQuestionRoute(
                        for: url,
                        contentType:
                            contentType
                    )
            }
            if url.pathExtension
                .lowercased() == "epub" {
                let bookURL = try await
                    EPUBLibraryStore.shared
                    .importBook(from: url)
                EPUBProgressStore.lastBookURL =
                    bookURL
                return .epubReader(
                    fileURL: bookURL
                )
            }
            return try await
                sharedQuestionRoute(
                    for: url,
                    contentType:
                        contentType
                )
        }
    }

    private func sharedQuestionRoute(
        for url: URL,
        contentType: UTType?
    ) async throws -> AppRoute {
        let mode =
            appSettings
            .sharedTextEntryMode
        let pathExtension =
            url.pathExtension
            .lowercased()

        if contentType?
            .conforms(to: .image) == true {
            let attachment =
                try await
                ChatAttachmentStore.shared
                .importImage(
                    from: url,
                    mimeType:
                        contentType?
                        .preferredMIMEType
                        ?? "image/jpeg"
                )
            return sharedAttachmentRoute(
                attachment,
                mode: mode
            )
        }

        if pathExtension == "txt"
            || pathExtension == "text"
            || contentType?
                .conforms(
                    to: .plainText
                ) == true {
            let text = try await
                ChatAttachmentStore.shared
                .readTextDocument(
                    from: url
                )
            guard let plan =
                    SharedTextEntryPlan.make(
                        rawText: text,
                        mode: mode
                    ) else {
                throw SharedInboxStoreError
                    .emptyText
            }
            return .sharedTextQuestion(
                text: plan.text,
                automaticallyStartsVoiceInput:
                    plan
                    .automaticallyStartsVoiceInput
            )
        }

        if pathExtension == "pdf"
            || contentType?
                .conforms(to: .pdf) == true {
            let attachment =
                try await
                ChatAttachmentStore.shared
                .importPDF(from: url)
            return sharedAttachmentRoute(
                attachment,
                mode: mode
            )
        }

        if pathExtension == "xlsx" {
            let importedURL = try await
                LocalDocumentImportService.shared
                .importDocument(from: url)
            return .localDocument(
                fileURL: importedURL
            )
        }

        let attachment:
            StoredChatFileAttachment
        switch pathExtension {
        case "xls":
            attachment = try await
                ChatAttachmentStore.shared
                .importLegacySpreadsheet(
                    from: url
                )
        case "hwp":
            attachment = try await
                ChatAttachmentStore.shared
                .importHWP(from: url)
        case "hwpx":
            attachment = try await
                ChatAttachmentStore.shared
                .importHWPX(from: url)
        default:
            let importedURL = try await
                LocalDocumentImportService.shared
                .importDocument(from: url)
            return .localDocument(
                fileURL: importedURL
            )
        }
        return sharedAttachmentRoute(
            attachment,
            mode: mode
        )
    }

    private func sharedAttachmentRoute(
        _ attachment:
            StoredChatFileAttachment,
        mode: SharedTextEntryMode
    ) -> AppRoute {
        let plan =
            SharedAttachmentEntryPlan
            .make(
                attachment: attachment,
                mode: mode
            )
        return .sharedAttachmentQuestion(
            attachment:
                plan.attachment,
            automaticallyStartsVoiceInput:
                plan
                .automaticallyStartsVoiceInput
        )
    }

    static func shouldOpenScanner(
        arguments: [String],
        environment: [String: String]
    ) -> Bool {
        guard environment["XCTestConfigurationFilePath"] == nil else {
            return false
        }
        if arguments.contains("--scanner-open-scanner") {
            return true
        }
        guard let index = arguments.firstIndex(of: "-ScannerOpenScanner"),
              arguments.indices.contains(index + 1) else {
            return false
        }
        return arguments[index + 1] != "0"
    }

    private func performRivoRemoteCommand(
        _ command: RivoRemoteCommand
    ) {
        switch command {
        case .startVoiceAction:
            replaceNavigation(with: .voiceAction)
        case .stopSpeech:
            TTSManager.shared.stop()
        case .toggleAppInterfaceInversion:
            isAppInterfaceInverted.toggle()
        case .appBrightness(let action):
            adjustAppBrightness(action)
        case .appOrientation(let action):
            updateAppOrientation(action)
        case .home:
            if !appRouter.requestLauncherHome() { path = NavigationPath() }
        case .back:
            if !path.isEmpty {
                path.removeLast()
            }
        case .screen(
            let screen,
            let action
        ):
            _ = rivoScreenRemoteControlCenter
                .send(
                    action,
                    to: screen
                )
        case .navigate(let destination):
            let route: AppRoute
            switch destination {
            case .aiChat:
                route = .localChat(conversationID: nil)
            case .aiChatHistory:
                route = .chatHistory
            case .reader:
                route = .readerLibrary
            case .translation:
                let clipboardText =
                    UIPasteboard
                    .general.string?
                    .trimmingCharacters(
                        in:
                            .whitespacesAndNewlines
                    )
                route = .translation(
                    initialText:
                        clipboardText?
                        .isEmpty == false
                        ? clipboardText
                        : nil,
                    automaticallyStarts:
                        clipboardText?
                        .isEmpty == false
                )
            case .magnifier:
                route = .magnifier
            case .liveTextReader:
                route = .liveTextReader
            case .imageDescription:
                route =
                    .imageDescriptionCamera
            case .scanner:
                route = .documentScanning
            case .textSource:
                path = NavigationPath()
                appRouter.requestTextSource()
                return
            case .settings:
                route = .settings
            case .remoteSettings:
                route = .rivoRemote
            }
            path = NavigationPath()
            path.append(route)
        }
    }

    private func openHelpGuideAction(_ action: HelpGuideAction) {
        let route: AppRoute
        switch action {
        case .textSource:
            path = NavigationPath()
            Task { @MainActor in
                await Task.yield()
                appRouter.requestTextSource()
            }
            return
        case .permissions:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
            return
        case .camera: route = .magnifier
        case .scan: route = .documentScanning
        case .liveText: route = .liveTextReader
        case .image: route = .imageDescriptionCamera
        case .chat: route = .localChat(conversationID: nil)
        case .history: route = .chatHistory
        case .documents: route = .documentLibrary
        case .books: route = .readerLibrary
        case .translation: route = .translation(initialText: nil)
        case .webSearch:
            route = .webSearch(initialQuery: nil, autoSearch: false, speaksAnswer: false)
        case .voice: route = .voiceAction
        case .remote: route = .rivoRemote
        case .visionLink: route = .visionLink
        case .settings: route = .settings
        }
        path.append(route)
    }

    private func adjustAppBrightness(
        _ action: RivoQuickValueAction
    ) {
        guard let screen = UIApplication.shared
            .connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: {
                $0.activationState == .foregroundActive
            })?
            .screen else {
            return
        }
        let current = screen.brightness
        switch action {
        case .decrease:
            screen.brightness =
                max(current - 0.1, 0.05)
        case .reset:
            screen.brightness = 0.5
        case .increase:
            screen.brightness =
                min(current + 0.1, 1)
        }
    }

    private func updateAppOrientation(
        _ action: RivoQuickOrientationAction
    ) {
        let orientations =
            AppDisplayOrientation.allCases
        let current =
            AppDisplayOrientation(
                rawValue: appDisplayOrientation
            ) ?? .automatic
        let updated: AppDisplayOrientation
        switch action {
        case .automatic:
            updated = .automatic
        case .previous:
            let index = orientations
                .firstIndex(of: current) ?? 0
            updated = orientations[
                (index - 1 + orientations.count)
                    % orientations.count
            ]
        case .next:
            let index = orientations
                .firstIndex(of: current) ?? 0
            updated = orientations[
                (index + 1) % orientations.count
            ]
        }
        appDisplayOrientation = updated.rawValue

        guard let scene = UIApplication.shared
            .connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: {
                $0.activationState == .foregroundActive
            }) else {
            return
        }
        let preferences =
            UIWindowScene.GeometryPreferences.iOS(
                interfaceOrientations:
                    updated.interfaceOrientations
            )
        scene.requestGeometryUpdate(preferences)
    }

    private func routeRivoRemoteInput(
        _ input: RivoRemoteInput
    ) {
        if RivoScreenInputPriorityPolicy
            .shouldOfferToScreenFirst(
                input,
                isMenuPresented:
                    rivoRemoteControlCenter
                    .isMenuPresented
            ),
        rivoScreenRemoteControlCenter
            .receivePriorityInput(input) {
            return
        }
        let decision =
            rivoRemoteControlCenter
                .receiveDecision(input)
        if let command = decision.command {
            performRivoRemoteCommand(command)
        }
        if !decision.consumed {
            rivoScreenRemoteControlCenter
                .receive(input)
        }
    }

    private func replaceNavigation(
        with route: AppRoute
    ) {
        path = NavigationPath()
        path.append(route)
    }
}

private enum AppDisplayOrientation:
    String,
    CaseIterable
{
    case portrait
    case automatic
    case landscape

    var interfaceOrientations:
        UIInterfaceOrientationMask
    {
        switch self {
        case .portrait:
            return .portrait
        case .automatic:
            return .all
        case .landscape:
            return .landscape
        }
    }
}
