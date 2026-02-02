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
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 220),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )

        window?.contentView = hostingView
        window?.title = "Flashcard"
        window?.isReleasedWhenClosed = false
        window?.level = .floating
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
        VStack(spacing: 20) {
            // Dutch word (always visible)
            Text(word.dutch)
                .font(.system(size: 24, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundColor(.primary)
                .padding(.horizontal)

            if showTranslation {
                // Translation (visible after tapping Show)
                Text(word.translation)
                    .font(.system(size: 20))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                    .padding(.horizontal)

                if showFeedback {
                    // Feedback buttons
                    HStack(spacing: 20) {
                        Button(action: { answerNo() }) {
                            Text("No")
                                .frame(width: 80)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)

                        Button(action: { answerYes() }) {
                            Text("Yes")
                                .frame(width: 80)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    }

                    Text("Did you know it?")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            } else {
                // Show button
                Button(action: {
                    withAnimation {
                        showTranslation = true
                        showFeedback = true
                    }
                }) {
                    Text("Show")
                        .frame(width: 120)
                }
                .buttonStyle(.borderedProminent)
            }

            Spacer()
        }
        .padding(.vertical, 24)
        .frame(width: 300, height: 200)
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

#Preview {
    FlashcardView(
        word: Word(dutch: "een zaak", translation: "une affaire"),
        progressManager: ProgressManager.shared,
        sm2: SM2Algorithm(),
        onDismiss: {}
    )
}
