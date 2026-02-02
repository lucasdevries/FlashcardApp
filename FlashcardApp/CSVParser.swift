import Foundation

struct CSVParser {
    /// Parse a CSV file containing Dutch words and their translations
    /// Format: dutch,translation (with optional header row)
    static func parse(filePath: String) -> [Word]? {
        guard let content = try? String(contentsOfFile: filePath, encoding: .utf8) else {
            print("Could not read file at \(filePath)")
            return nil
        }

        var words: [Word] = []
        let lines = content.components(separatedBy: .newlines)

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Skip empty lines
            guard !trimmed.isEmpty else { continue }

            // Skip header row (first line with "nl" or "dutch")
            if index == 0 {
                let lowercased = trimmed.lowercased()
                if lowercased.contains("nl") || lowercased.contains("dutch") || lowercased.contains("word") {
                    continue
                }
            }

            // Parse the line - handle commas within fields
            let components = parseCSVLine(trimmed)

            guard components.count >= 2 else { continue }

            let dutch = components[0].trimmingCharacters(in: .whitespaces)
            let translation = components[1].trimmingCharacters(in: .whitespaces)

            // Skip if either field is empty
            guard !dutch.isEmpty, !translation.isEmpty else { continue }

            let word = Word(dutch: dutch, translation: translation)
            words.append(word)
        }

        return words
    }

    /// Parse a single CSV line, handling quoted fields
    private static func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false

        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        result.append(current)

        return result
    }
}
