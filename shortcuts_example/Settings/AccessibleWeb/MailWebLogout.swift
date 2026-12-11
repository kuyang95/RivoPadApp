import Combine
import Foundation
import WebKit

/// Signs out and removes the mail accounts sharing the selected web data store.
@MainActor
final class MailWebLogout: ObservableObject {
    static let shared = MailWebLogout()
    @Published private(set) var storeInProgress: UUID?
    @Published private var versions: [UUID: Int] = [:]

    func version(_ store: UUID) -> Int { versions[store, default: 0] }

    func signOut(store identifier: UUID) async {
        guard storeInProgress == nil else { return }
        storeInProgress = identifier
        defer { storeInProgress = nil }
        let store = identifier == EasyYouTubePage.storeIdentifier
            ? GoogleWebSession.store : WKWebsiteDataStore(forIdentifier: identifier)
        await store.removeData(ofTypes: [WKWebsiteDataTypeCookies], modifiedSince: .distantPast)
        MailAccounts.remove(store: identifier)
        versions[identifier] = version(identifier) + 1
        if identifier == EasyYouTubePage.storeIdentifier {
            GoogleWebSession.shared.update(youtube: false, value: false)
            GoogleWebSession.shared.update(youtube: true, value: false)
        }
    }
}
