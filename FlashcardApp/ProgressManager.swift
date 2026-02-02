import Foundation

class ProgressManager {
    static let shared = ProgressManager()

    var progress: [String: WordProgress] = [:]

    private let fileManager = FileManager.default

    private var progressFileURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appFolder = appSupport.appendingPathComponent("FlashcardApp", isDirectory: true)

        // Create directory if needed
        if !fileManager.fileExists(atPath: appFolder.path) {
            try? fileManager.createDirectory(at: appFolder, withIntermediateDirectories: true)
        }

        return appFolder.appendingPathComponent("progress.json")
    }

    private init() {}

    func loadProgress() {
        guard fileManager.fileExists(atPath: progressFileURL.path) else {
            print("No existing progress file found at \(progressFileURL.path)")
            return
        }

        do {
            let data = try Data(contentsOf: progressFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let loadedProgress = try decoder.decode([String: WordProgress].self, from: data)
            self.progress = loadedProgress
            print("Loaded progress for \(progress.count) words")
        } catch {
            print("Failed to load progress: \(error)")
        }
    }

    func saveProgress() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(progress)
            try data.write(to: progressFileURL, options: .atomic)
            print("Saved progress for \(progress.count) words")
        } catch {
            print("Failed to save progress: \(error)")
        }
    }

    func updateProgress(for word: Word, with updatedProgress: WordProgress) {
        progress[word.id] = updatedProgress
        saveProgress()
    }

    func resetProgress() {
        progress = [:]
        saveProgress()
    }
}
