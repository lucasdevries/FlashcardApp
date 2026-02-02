import Foundation

struct Word: Identifiable, Codable, Equatable {
    let id: String
    let dutch: String
    let translation: String

    init(dutch: String, translation: String) {
        // Create stable ID from the word content
        self.id = "\(dutch)|\(translation)".data(using: .utf8)?.base64EncodedString() ?? UUID().uuidString
        self.dutch = dutch
        self.translation = translation
    }
}
