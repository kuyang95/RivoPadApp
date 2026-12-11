import SwiftUI
import Combine

@MainActor
final class RatioBrowserWidgetSession: ObservableObject {
    @Published var browser: AccessibleWebBrowserModel?
    @Published var expanded = false
    private var appearanceObservation: AnyCancellable?
    private var shortsObservation: AnyCancellable?
    private var mailObservation: AnyCancellable?
    let easyYouTube: Bool
    let easyMail: Bool
    init(easyYouTube: Bool = false, easyMail: Bool = false) { self.easyYouTube = easyYouTube; self.easyMail = easyMail }
    func start() {
        guard browser == nil else { return }
        let model = AccessibleWebBrowserModel(easyYouTube: easyYouTube, embedded: true, easyMail: easyMail)
        browser = model
        if easyYouTube {
            shortsObservation = model.$currentAddress
                .map { AccessibleWebBrowserModel.isYouTubeShorts(URL(string: $0)) }
                .removeDuplicates()
                .sink { [weak self] shown in self?.expanded = shown }
        }
        if easyMail {
            mailObservation = model.$mailStart
                .combineLatest(model.$mailEntryEditing, model.$mailProvider, model.$mailAuthenticating)
                .combineLatest(model.$mailInbox)
                .sink { [weak self] _ in self?.objectWillChange.send() }
        }
        appearanceObservation = model.$palette.removeDuplicates().sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }
    func pause() { browser?.pauseMedia() }
    func shutdown() { shortsObservation = nil; mailObservation = nil; appearanceObservation = nil; browser?.shutdown(); browser = nil; expanded = false }
}

@MainActor
struct RatioBrowserWidgetView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var session: RatioBrowserWidgetSession
    var active = true
    var preview = false
    var onClose: () -> Void = {}
    var showsMailInboxBackButton = false
    var showsWidgetHistoryBackButton = false
    var onPageTurn: ((Int) -> Void)? = nil
    var onPageDrag: ((CGFloat) -> Void)? = nil
    // A missing completion handler lets the native swipe use onPageTurn.
    var onPageDragEnd: ((Bool) -> Void)? = nil
    var body: some View {
        Group {
            if let browser = session.browser, !session.expanded {
                AccessibleWebBrowserView(browser: browser, embedded: true, ownsSession: false, contentActive: active,
                    showsMailInboxBackButton: showsMailInboxBackButton, showsWidgetHistoryBackButton: showsWidgetHistoryBackButton,
                    onClose: { browser.resetExitRequest(); onClose() })
            } else if session.easyYouTube && active && !session.expanded {
                EasyYouTubeCheckingAccountView()
            } else { Color.clear }
        }
        .task(id: active) {
            if active {
                session.start(); session.browser?.setContentActive(scenePhase == .active)
                session.browser?.onLauncherPageTurn = onPageTurn.map { turn in
                    { [weak model = session.browser] delta in if model?.showingShorts == false { turn(delta) } }
                }
                session.browser?.onLauncherPageDrag = onPageDrag.map { drag in
                    { [weak model = session.browser] delta in if model?.showingShorts == false { drag(delta) } }
                }
                session.browser?.onLauncherPageDragEnd = onPageDragEnd.map { finish in
                    { [weak model = session.browser] cancelled in if model?.showingShorts == false { finish(cancelled) } }
                }
            }
            else {
                session.browser?.onLauncherPageTurn = nil; session.browser?.onLauncherPageDrag = nil
                session.browser?.onLauncherPageDragEnd = nil; session.pause()
            }
        }
        .task(id: preview) { if preview { session.start(); if !active { session.browser?.setContentActive(false) } } }
        .onChange(of: scenePhase) { _, phase in session.browser?.setContentActive(active && phase == .active) }
        .onDisappear {
            if !session.expanded {
                session.browser?.onLauncherPageTurn = nil; session.browser?.onLauncherPageDrag = nil
                session.browser?.onLauncherPageDragEnd = nil; session.pause()
            }
        }
        .fullScreenCover(isPresented: Binding(get: { active && session.expanded }, set: { _ in })) {
            if let browser = session.browser {
                AccessibleWebBrowserView(browser: browser, ownsSession: false,
                    onClose: onClose)
                    .interactiveDismissDisabled()
                    .onAppear { browser.setContentActive(active && scenePhase == .active) }
            }
        }
    }
}
