import Foundation

/// SM-2 Spaced Repetition Algorithm
/// Based on the SuperMemo 2 algorithm by Piotr Wozniak
class SM2Algorithm {
    // Maximum interval capped at 1 week (in days)
    private let maxInterval: Double = 7.0

    /// Select the next word to show based on SM-2 scheduling
    func selectNextWord(from words: [Word], progress: [String: WordProgress]) -> Word? {
        guard !words.isEmpty else { return nil }

        let now = Date()

        // Find words that are due for review
        var dueWords: [(Word, Double)] = []

        for word in words {
            let wordProgress = progress[word.id] ?? WordProgress(wordId: word.id)
            let dueDate = wordProgress.nextReviewDate

            if dueDate <= now {
                // Calculate priority: how overdue is it?
                let overdueDays = now.timeIntervalSince(dueDate) / 86400.0
                // Lower easiness factor = higher priority (harder words)
                let priority = overdueDays + (3.0 - wordProgress.easinessFactor)
                dueWords.append((word, priority))
            }
        }

        // If there are due words, pick the one with highest priority
        if !dueWords.isEmpty {
            dueWords.sort { $0.1 > $1.1 }
            // Add some randomness among top candidates
            let topCount = min(5, dueWords.count)
            let randomIndex = Int.random(in: 0..<topCount)
            return dueWords[randomIndex].0
        }

        // If no words are due, pick a random new word or the word with earliest next review
        let newWords = words.filter { progress[$0.id] == nil }
        if !newWords.isEmpty {
            return newWords.randomElement()
        }

        // Return word with earliest next review
        return words.min { word1, word2 in
            let progress1 = progress[word1.id] ?? WordProgress(wordId: word1.id)
            let progress2 = progress[word2.id] ?? WordProgress(wordId: word2.id)
            return progress1.nextReviewDate < progress2.nextReviewDate
        }
    }

    /// Update word progress after a review
    /// - Parameters:
    ///   - wordProgress: Current progress for the word
    ///   - correct: Whether the user answered correctly
    /// - Returns: Updated word progress
    func updateProgress(_ wordProgress: WordProgress, correct: Bool) -> WordProgress {
        var updated = wordProgress

        if correct {
            // Correct answer: increase interval
            updated.consecutiveCorrect += 1

            // Calculate new interval
            let newInterval: Double
            if updated.consecutiveCorrect == 1 {
                newInterval = 1.0 // 1 day
            } else if updated.consecutiveCorrect == 2 {
                newInterval = 3.0 // 3 days
            } else {
                newInterval = min(updated.interval * updated.easinessFactor, maxInterval)
            }
            updated.interval = newInterval

            // Increase easiness factor (max 2.5)
            updated.easinessFactor = min(updated.easinessFactor + 0.1, 2.5)
        } else {
            // Incorrect answer: reset to beginning
            updated.consecutiveCorrect = 0
            updated.interval = 0.0 // Review again soon (within minutes)
            updated.incorrectCount += 1 // Track for difficult words

            // Decrease easiness factor (min 1.3)
            updated.easinessFactor = max(updated.easinessFactor - 0.2, 1.3)
        }

        // Calculate next review date
        if updated.interval < 1.0 {
            // For very short intervals, use minutes instead of days
            // 0 interval = 10 minutes (next notification cycle)
            updated.nextReviewDate = Date().addingTimeInterval(600) // 10 minutes
        } else {
            updated.nextReviewDate = Date().addingTimeInterval(updated.interval * 86400)
        }

        updated.lastReviewDate = Date()
        updated.totalReviews += 1

        return updated
    }
}

/// Progress data for a single word
struct WordProgress: Codable {
    let wordId: String
    var easinessFactor: Double = 2.5 // SM-2 default
    var interval: Double = 0.0 // Days until next review
    var consecutiveCorrect: Int = 0
    var nextReviewDate: Date = Date()
    var lastReviewDate: Date?
    var totalReviews: Int = 0
    var incorrectCount: Int = 0 // Track total incorrect answers for difficult words

    init(wordId: String) {
        self.wordId = wordId
    }

    // Custom decoding for backwards compatibility with old progress files
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        wordId = try container.decode(String.self, forKey: .wordId)
        easinessFactor = try container.decode(Double.self, forKey: .easinessFactor)
        interval = try container.decode(Double.self, forKey: .interval)
        consecutiveCorrect = try container.decode(Int.self, forKey: .consecutiveCorrect)
        nextReviewDate = try container.decode(Date.self, forKey: .nextReviewDate)
        lastReviewDate = try container.decodeIfPresent(Date.self, forKey: .lastReviewDate)
        totalReviews = try container.decode(Int.self, forKey: .totalReviews)
        // Handle missing incorrectCount in old progress files
        incorrectCount = try container.decodeIfPresent(Int.self, forKey: .incorrectCount) ?? 0
    }
}
