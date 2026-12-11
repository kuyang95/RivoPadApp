import Foundation

struct RatioAppLink: Identifiable, Codable {
    var id = UUID().uuidString
    var name: String
    var address: String
    var iconData: Data?
}

struct RatioAppCatalog: Decodable {
    let apps: [RatioAppLink]
    let byID: [String: RatioAppLink]

    init(from decoder: Decoder) throws {
        apps = try [RatioAppLink](from: decoder)
        byID = Dictionary(apps.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
}

// Tiles share one decoded snapshot until the AppStorage bytes change.
final class LauncherStoredValue<Value: Decodable> {
    private var data: Data?
    private var value: Value?

    func read(_ current: Data) -> Value? {
        if data != current {
            value = current.isEmpty ? nil : try? JSONDecoder().decode(Value.self, from: current)
            data = current
        }
        return value
    }
}
