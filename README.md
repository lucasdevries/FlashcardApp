# Flashcard App

A macOS menu bar app for vocabulary learning with spaced repetition (SM-2 algorithm).

## Features

- **Menu bar app**: Lives in the menu bar, no Dock icon
- **System notifications**: Shows a Dutch word every 10 minutes
- **Flashcard review**: Click notification to reveal translation
- **Spaced repetition**: SM-2 algorithm schedules words based on your answers
- **Persistence**: Progress saved to `~/Library/Application Support/FlashcardApp/progress.json`

## Requirements

- macOS 15.0 or later
- Swift 5.9+
- Xcode Command Line Tools

## Installation

The app must be installed to `/Applications` to work properly (required for notifications and proper resource access).

```bash
# Build and install to /Applications
make clean && make bundle && make install

# Launch the app
open /Applications/Flashcard.app
```

Alternatively, build step by step:

```bash
make bundle    # Creates Flashcard.app in current directory
make install   # Copies to /Applications
```

### First Launch

On first launch, macOS may block the app. To allow it:

1. Open **System Settings** > **Privacy & Security**
2. Scroll down to find the message about "Flashcard.app"
3. Click **Open Anyway**

You'll also need to grant notification permissions when prompted.

## Usage

1. **Menu bar**: Click the book icon (📖) in the menu bar
2. **Notifications**: Every 10 minutes, you'll see a notification with a Dutch word
3. **Review**: Click the notification to open the flashcard window
4. **Show translation**: Click "Show" to reveal the French translation
5. **Rate yourself**: Click "Yes" if you knew it, "No" if you didn't

### Menu Options

- **Pause/Resume**: Temporarily stop/start notifications
- **Show Card Now**: Trigger a card immediately (for testing)
- **Reset Progress**: Clear all learning data
- **Quit**: Exit the app

## SM-2 Algorithm

The app uses the SuperMemo 2 (SM-2) spaced repetition algorithm:

- **Correct answer**: Interval increases (1 day → 3 days → interval × easiness)
- **Incorrect answer**: Reset to high frequency, easiness decreases
- **Maximum interval**: Capped at 1 week

## Word List

Place your `woorden.csv` file in the Resources folder of the app bundle. Format:
```
nl,fr
een zaak,une affaire
elders,ailleurs
...
```

## Files

- `FlashcardApp.swift` - Main app, menu bar setup, notifications
- `Word.swift` - Word model
- `SM2Algorithm.swift` - Spaced repetition logic
- `ProgressManager.swift` - Persistence (JSON storage)
- `CSVParser.swift` - CSV file parser
- `FlashcardWindowController.swift` - Flashcard popup window
