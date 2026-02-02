import SwiftUI
import AppKit

class FlashcardWindowController {
    var window: NSWindow?

    func showWord(_ word: Word, progressManager: ProgressManager, sm2: SM2Algorithm) {
        // Close existing window if any
        window?.close()

        let contentView = FlashcardView(
            word: word,
            progressManager: progressManager,
            sm2: sm2,
            onDismiss: { [weak self] in
                self?.window?.close()
                self?.window = nil
            }
        )

        let hostingView = NSHostingView(rootView: contentView)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 240),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window?.contentView = hostingView
        window?.title = "Flashcard"
        window?.titlebarAppearsTransparent = true
        window?.titleVisibility = .hidden
        window?.isReleasedWhenClosed = false
        window?.level = .floating
        window?.backgroundColor = .windowBackgroundColor
        window?.center()

        // Make the window appear and bring it to front
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct FlashcardView: View {
    let word: Word
    let progressManager: ProgressManager
    let sm2: SM2Algorithm
    let onDismiss: () -> Void

    @State private var showTranslation = false
    @State private var showFeedback = false

    var body: some View {
        VStack(spacing: 0) {
            // Drag area / title bar
            Color.clear
                .frame(height: 28)

            Spacer()

            // Dutch word (always visible)
            Text(word.dutch)
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.primary)
                .padding(.horizontal, 24)

            if showTranslation {
                // Translation (visible after tapping Show)
                Text(word.translation)
                    .font(.system(size: 20, weight: .regular, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)

                if showFeedback {
                    // Feedback buttons with Apple-like styling
                    HStack(spacing: 16) {
                        Button(action: { answerNo() }) {
                            Label("Didn't Know", systemImage: "xmark.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red.opacity(0.85))
                        .controlSize(.large)

                        Button(action: { answerYes() }) {
                            Label("Knew It", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green.opacity(0.85))
                        .controlSize(.large)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                }
            } else {
                // Show button
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showTranslation = true
                        showFeedback = true
                    }
                }) {
                    Text("Show Answer")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 140)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.accentColor)
                .controlSize(.large)
                .padding(.top, 24)
            }

            Spacer()
        }
        .frame(width: 320, height: 220)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func answerYes() {
        recordAnswer(correct: true)
    }

    private func answerNo() {
        recordAnswer(correct: false)
    }

    private func recordAnswer(correct: Bool) {
        let currentProgress = progressManager.progress[word.id] ?? WordProgress(wordId: word.id)
        let updatedProgress = sm2.updateProgress(currentProgress, correct: correct)
        progressManager.updateProgress(for: word, with: updatedProgress)
        onDismiss()
    }
}

// MARK: - Add Word Window

class AddWordWindowController {
    var window: NSWindow?
    var onWordAdded: ((Word) -> Void)?

    func show(csvPath: String, headerNames: (column1: String, column2: String)) {
        window?.close()

        let contentView = AddWordView(
            csvPath: csvPath,
            headerNames: headerNames,
            onDismiss: { [weak self] in
                self?.window?.close()
                self?.window = nil
            },
            onWordAdded: { [weak self] word in
                self?.onWordAdded?(word)
            }
        )

        let hostingView = NSHostingView(rootView: contentView)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 140),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window?.contentView = hostingView
        window?.title = "Add Word"
        window?.titlebarAppearsTransparent = true
        window?.titleVisibility = .hidden
        window?.isReleasedWhenClosed = false
        window?.level = .floating
        window?.backgroundColor = .windowBackgroundColor
        window?.center()

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct AddWordView: View {
    let csvPath: String
    let headerNames: (column1: String, column2: String)
    let onDismiss: () -> Void
    let onWordAdded: (Word) -> Void

    @State private var inputText: String = ""
    @State private var showConfirmation = false
    @State private var errorMessage: String?

    private var placeholderText: String {
        "\(headerNames.column1.lowercased()), \(headerNames.column2.lowercased())"
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 28)

            VStack(spacing: 16) {
                if showConfirmation {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.system(size: 20))
                        Text("Added!")
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                    }
                    .transition(.scale.combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            onDismiss()
                        }
                    }
                } else {
                    TextField(placeholderText, text: $inputText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 14, design: .rounded))
                        .frame(width: 280)
                        .onSubmit {
                            addWord()
                        }

                    if let error = errorMessage {
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundStyle(.red)
                    }

                    Button(action: addWord) {
                        Text("Add Word")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 100)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .padding(.horizontal, 24)

            Spacer()
        }
        .frame(width: 340, height: 120)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func addWord() {
        let parts = inputText.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }

        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
            errorMessage = "Please use format: word, translation"
            return
        }

        let word = Word(dutch: parts[0], translation: parts[1])

        // Append to CSV file
        let csvLine = "\n\(parts[0]),\(parts[1])"
        if let data = csvLine.data(using: .utf8) {
            if let handle = FileHandle(forWritingAtPath: csvPath) {
                handle.seekToEndOfFile()
                handle.write(data)
                handle.closeFile()

                withAnimation(.easeInOut(duration: 0.2)) {
                    showConfirmation = true
                }
                onWordAdded(word)
            } else {
                errorMessage = "Could not write to file"
            }
        }
    }
}

// MARK: - Difficult Words Window

class DifficultWordsWindowController {
    var window: NSWindow?

    func show(words: [Word], progressManager: ProgressManager, sm2: SM2Algorithm) {
        window?.close()

        let difficultWords = words.filter { word in
            let progress = progressManager.progress[word.id]
            return (progress?.incorrectCount ?? 0) >= 3
        }

        let contentView = DifficultWordsView(
            words: difficultWords,
            progressManager: progressManager,
            sm2: sm2,
            onDismiss: { [weak self] in
                self?.window?.close()
                self?.window = nil
            }
        )

        let hostingView = NSHostingView(rootView: contentView)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 450),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window?.contentView = hostingView
        window?.title = "Difficult Words"
        window?.titlebarAppearsTransparent = true
        window?.isReleasedWhenClosed = false
        window?.backgroundColor = .windowBackgroundColor
        window?.center()
        window?.minSize = NSSize(width: 360, height: 300)

        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct DifficultWordsView: View {
    let words: [Word]
    let progressManager: ProgressManager
    let sm2: SM2Algorithm
    let onDismiss: () -> Void

    @State private var currentIndex: Int = 0
    @State private var isReviewing: Bool = false
    @State private var showTranslation: Bool = false
    @State private var showFeedback: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            // Title bar space
            Color.clear.frame(height: 40)

            if words.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.yellow)

                    Text("No Difficult Words")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))

                    Text("Words you get wrong 3+ times\nwill appear here.")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isReviewing {
                reviewView
            } else {
                listView
            }
        }
        .frame(minWidth: 360, minHeight: 280)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var listView: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Difficult Words")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))

                Spacer()

                Text("\(words.count) words")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            Divider()

            // Word list
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(words.enumerated()), id: \.element.id) { index, word in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(word.dutch)
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                Text(word.translation)
                                    .font(.system(size: 13, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if let progress = progressManager.progress[word.id] {
                                Text("\(progress.incorrectCount)× wrong")
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundStyle(.red.opacity(0.8))
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)

                        if index < words.count - 1 {
                            Divider().padding(.leading, 20)
                        }
                    }
                }
            }

            Divider()

            // Review button
            Button(action: {
                currentIndex = 0
                showTranslation = false
                showFeedback = false
                withAnimation {
                    isReviewing = true
                }
            }) {
                Label("Review All", systemImage: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(16)
        }
    }

    private var reviewView: some View {
        VStack(spacing: 0) {
            // Progress
            HStack {
                Button(action: {
                    withAnimation {
                        isReviewing = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .medium))
                }
                .buttonStyle(.plain)

                Spacer()

                Text("\(currentIndex + 1) / \(words.count)")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer()

                Color.clear.frame(width: 20)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)

            Spacer()

            let word = words[currentIndex]

            Text(word.dutch)
                .font(.system(size: 26, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            if showTranslation {
                Text(word.translation)
                    .font(.system(size: 20, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)

                if showFeedback {
                    HStack(spacing: 16) {
                        Button(action: { recordAnswer(correct: false) }) {
                            Label("Didn't Know", systemImage: "xmark.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red.opacity(0.85))
                        .controlSize(.large)

                        Button(action: { recordAnswer(correct: true) }) {
                            Label("Knew It", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 14, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green.opacity(0.85))
                        .controlSize(.large)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                }
            } else {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showTranslation = true
                        showFeedback = true
                    }
                }) {
                    Text("Show Answer")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 140)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 24)
            }

            Spacer()
        }
    }

    private func recordAnswer(correct: Bool) {
        let word = words[currentIndex]
        let currentProgress = progressManager.progress[word.id] ?? WordProgress(wordId: word.id)
        let updatedProgress = sm2.updateProgress(currentProgress, correct: correct)
        progressManager.updateProgress(for: word, with: updatedProgress)

        // Move to next word or finish
        if currentIndex < words.count - 1 {
            currentIndex += 1
            showTranslation = false
            showFeedback = false
        } else {
            withAnimation {
                isReviewing = false
            }
        }
    }
}

#Preview {
    FlashcardView(
        word: Word(dutch: "een zaak", translation: "une affaire"),
        progressManager: ProgressManager.shared,
        sm2: SM2Algorithm(),
        onDismiss: {}
    )
}
