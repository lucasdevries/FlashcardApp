import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

@main
struct FlashcardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem?
    var flashcardWindowController: FlashcardWindowController?
    var addWordWindowController: AddWordWindowController?
    var difficultWordsWindowController: DifficultWordsWindowController?
    var notificationTimer: Timer?
    var countdownTimer: Timer?
    var isPaused: Bool = false
    var isMuted: Bool = UserDefaults.standard.bool(forKey: "isMuted")
    var intervalSeconds: Int = UserDefaults.standard.object(forKey: "intervalSeconds") as? Int ?? 600
    var nextNotificationTime: Date?
    var currentCSVPath: String?
    var csvHeaderNames: (column1: String, column2: String) = ("word", "translation")

    // Available interval options (in seconds)
    let intervalOptions: [(label: String, seconds: Int)] = [
        ("5 minutes", 300),
        ("10 minutes", 600),
        ("15 minutes", 900),
        ("20 minutes", 1200),
        ("25 minutes", 1500),
        ("30 minutes", 1800),
        ("45 minutes", 2700),
        ("1 hour", 3600),
        ("2 hours", 7200)
    ]

    let progressManager = ProgressManager.shared
    let sm2 = SM2Algorithm()
    var words: [Word] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("[App] FlashcardApp launching...")

        // Hide from dock
        NSApp.setActivationPolicy(.accessory)

        // Load words from CSV
        loadWords()

        // Load saved progress
        progressManager.loadProgress()

        // Setup menu bar
        setupMenuBar()
        print("[App] Menu bar setup complete")

        // Setup notification delegate BEFORE requesting authorization
        UNUserNotificationCenter.current().delegate = self
        print("[App] Notification delegate set")

        // Request notification permissions
        requestNotificationPermissions()

        // Start the notification timer
        startNotificationTimer()
        let intervalLabel = intervalOptions.first { $0.seconds == intervalSeconds }?.label ?? "\(intervalSeconds)s"
        print("[App] Timer started - notifications every \(intervalLabel)")
        print("[App] Ready! Click menu bar icon > 'Show Card Now' to test")
    }

    func loadWords() {
        // First check for imported CSV in app support directory
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let importedCSV = appSupport.appendingPathComponent("FlashcardApp/words.csv").path

        let csvPath = Bundle.main.resourcePath.map { "\($0)/woorden.csv" }
            ?? FileManager.default.currentDirectoryPath + "/woorden.csv"

        // Try multiple locations for the CSV (imported first, then bundled)
        let possiblePaths = [
            importedCSV,
            csvPath,
            FileManager.default.currentDirectoryPath + "/woorden.csv",
            (FileManager.default.homeDirectoryForCurrentUser.path as NSString).appendingPathComponent("repos/resolutions/week3/woorden.csv"),
            Bundle.main.bundlePath + "/../woorden.csv"
        ]

        for path in possiblePaths {
            if let result = CSVParser.parseWithHeaders(filePath: path), !result.words.isEmpty {
                self.words = result.words
                self.currentCSVPath = path
                self.csvHeaderNames = result.headerNames
                print("[App] Loaded \(words.count) words from \(path)")
                print("[App] CSV headers: \(result.headerNames.column1), \(result.headerNames.column2)")
                return
            }
        }

        print("[App] Warning: Could not load words from any location")
    }

    func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "character.book.closed.fill", accessibilityDescription: "Flashcards")
        }

        updateMenu()
    }

    func updateMenu() {
        let menu = NSMenu()

        // Progress display
        let progressText = getProgressText()
        let progressItem = NSMenuItem(title: progressText, action: nil, keyEquivalent: "")
        progressItem.isEnabled = false
        menu.addItem(progressItem)

        // Countdown display
        let countdownText = getCountdownText()
        let countdownItem = NSMenuItem(title: countdownText, action: nil, keyEquivalent: "")
        countdownItem.isEnabled = false
        // Style as grey text using attributed string
        let attributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor.secondaryLabelColor,
            .font: NSFont.systemFont(ofSize: 12)
        ]
        countdownItem.attributedTitle = NSAttributedString(string: countdownText, attributes: attributes)
        menu.addItem(countdownItem)

        menu.addItem(NSMenuItem.separator())

        let pauseTitle = isPaused ? "Resume" : "Pause"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(togglePause), keyEquivalent: "p")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let testItem = NSMenuItem(title: "Show Card Now", action: #selector(showCardNow), keyEquivalent: "t")
        testItem.target = self
        menu.addItem(testItem)

        let muteTitle = isMuted ? "Unmute Sounds" : "Mute Sounds"
        let muteItem = NSMenuItem(title: muteTitle, action: #selector(toggleMute), keyEquivalent: "m")
        muteItem.target = self
        menu.addItem(muteItem)

        // Interval submenu
        let intervalItem = NSMenuItem(title: "Interval", action: nil, keyEquivalent: "")
        let intervalSubmenu = NSMenu()
        for (index, option) in intervalOptions.enumerated() {
            let item = NSMenuItem(title: option.label, action: #selector(selectInterval(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            if option.seconds == intervalSeconds {
                item.state = .on
            }
            intervalSubmenu.addItem(item)
        }
        intervalItem.submenu = intervalSubmenu
        menu.addItem(intervalItem)

        menu.addItem(NSMenuItem.separator())

        // Add Word option
        let addWordItem = NSMenuItem(title: "Add Word...", action: #selector(showAddWordWindow), keyEquivalent: "n")
        addWordItem.target = self
        menu.addItem(addWordItem)

        // Difficult Words option
        let difficultItem = NSMenuItem(title: "Difficult Words...", action: #selector(showDifficultWords), keyEquivalent: "d")
        difficultItem.target = self
        menu.addItem(difficultItem)

        menu.addItem(NSMenuItem.separator())

        let importItem = NSMenuItem(title: "Import CSV...", action: #selector(importCSV), keyEquivalent: "i")
        importItem.target = self
        menu.addItem(importItem)

        let resetItem = NSMenuItem(title: "Reset Progress", action: #selector(resetProgress), keyEquivalent: "r")
        resetItem.target = self
        menu.addItem(resetItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem?.menu = menu
    }

    // Refresh menu when opened to show current progress
    func menuWillOpen(_ menu: NSMenu) {
        updateMenu()
    }

    func getProgressText() -> String {
        let total = words.count
        guard total > 0 else { return "No words loaded" }

        // Count words that have been learned (at least 1 correct answer with interval > 0)
        let learned = progressManager.progress.values.filter { $0.consecutiveCorrect >= 1 }.count
        let percentage = Int(Double(learned) / Double(total) * 100)

        return "\(learned)/\(total) learned (\(percentage)%)"
    }

    func getCountdownText() -> String {
        guard !isPaused, let nextTime = nextNotificationTime else {
            return isPaused ? "Paused" : "Next card in: --"
        }

        let remaining = nextTime.timeIntervalSinceNow
        if remaining <= 0 {
            return "Next card in: soon"
        }

        let minutes = Int(remaining) / 60
        let seconds = Int(remaining) % 60

        if minutes >= 60 {
            let hours = minutes / 60
            let mins = minutes % 60
            return "Next card in: \(hours)h \(mins)m"
        } else if minutes > 0 {
            return "Next card in: \(minutes)m \(seconds)s"
        } else {
            return "Next card in: \(seconds)s"
        }
    }

    @objc func togglePause() {
        isPaused.toggle()
        if isPaused {
            notificationTimer?.invalidate()
            notificationTimer = nil
            countdownTimer?.invalidate()
            countdownTimer = nil
            nextNotificationTime = nil
        } else {
            startNotificationTimer()
        }
        updateMenu()
    }

    @objc func showCardNow() {
        print("[Menu] Show Card Now clicked")
        sendFlashcardNotification()
    }

    @objc func toggleMute() {
        isMuted.toggle()
        UserDefaults.standard.set(isMuted, forKey: "isMuted")
        print("[Settings] Sound \(isMuted ? "muted" : "unmuted")")
        updateMenu()
    }

    @objc func selectInterval(_ sender: NSMenuItem) {
        let index = sender.tag
        guard index >= 0 && index < intervalOptions.count else { return }

        intervalSeconds = intervalOptions[index].seconds
        UserDefaults.standard.set(intervalSeconds, forKey: "intervalSeconds")
        print("[Settings] Interval set to \(intervalOptions[index].label)")

        // Restart timer with new interval
        notificationTimer?.invalidate()
        countdownTimer?.invalidate()
        if !isPaused {
            startNotificationTimer()
        }
        updateMenu()
    }

    @objc func showAddWordWindow() {
        guard let csvPath = currentCSVPath else {
            let alert = NSAlert()
            alert.messageText = "No CSV Loaded"
            alert.informativeText = "Please import a CSV file first."
            alert.alertStyle = .warning
            alert.runModal()
            return
        }

        if addWordWindowController == nil {
            addWordWindowController = AddWordWindowController()
        }

        addWordWindowController?.onWordAdded = { [weak self] word in
            self?.words.append(word)
            print("[AddWord] Added: \(word.dutch) -> \(word.translation)")
        }

        addWordWindowController?.show(csvPath: csvPath, headerNames: csvHeaderNames)
    }

    @objc func showDifficultWords() {
        if difficultWordsWindowController == nil {
            difficultWordsWindowController = DifficultWordsWindowController()
        }
        difficultWordsWindowController?.show(words: words, progressManager: progressManager, sm2: sm2)
    }

    @objc func importCSV() {
        let panel = NSOpenPanel()
        panel.title = "Import Word List"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            // Parse the new CSV
            guard let result = CSVParser.parseWithHeaders(filePath: url.path), !result.words.isEmpty else {
                let alert = NSAlert()
                alert.messageText = "Import Failed"
                alert.informativeText = "Could not parse the CSV file. Make sure it has two columns: word and translation."
                alert.alertStyle = .warning
                alert.runModal()
                return
            }

            // Copy CSV to app support directory
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let appFolder = appSupport.appendingPathComponent("FlashcardApp", isDirectory: true)
            let destURL = appFolder.appendingPathComponent("words.csv")

            do {
                // Create directory if needed
                try FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)
                // Remove old file if exists
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                // Copy new file
                try FileManager.default.copyItem(at: url, to: destURL)
                currentCSVPath = destURL.path
            } catch {
                print("[Import] Failed to copy CSV: \(error)")
            }

            // Update words and reset progress
            self.words = result.words
            self.csvHeaderNames = result.headerNames
            progressManager.resetProgress()

            let alert = NSAlert()
            alert.messageText = "Import Successful"
            alert.informativeText = "Loaded \(result.words.count) words. Progress has been reset."
            alert.alertStyle = .informational
            alert.runModal()

            print("[Import] Imported \(result.words.count) words from \(url.path)")
            updateMenu()
        }
    }

    @objc func resetProgress() {
        let alert = NSAlert()
        alert.messageText = "Reset Progress?"
        alert.informativeText = "This will reset all spaced repetition data. You cannot undo this."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Reset")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            progressManager.resetProgress()
        }
    }

    @objc func quitApp() {
        progressManager.saveProgress()
        NSApplication.shared.terminate(nil)
    }

    func requestNotificationPermissions() {
        let center = UNUserNotificationCenter.current()

        // First check current authorization status
        center.getNotificationSettings { settings in
            print("[Notifications] Current authorization status: \(settings.authorizationStatus.rawValue)")
            print("[Notifications] Alert setting: \(settings.alertSetting.rawValue)")
            print("[Notifications] Sound setting: \(settings.soundSetting.rawValue)")

            switch settings.authorizationStatus {
            case .notDetermined:
                print("[Notifications] Status: Not determined - will request permission")
                self.requestAuthorizationNow(center: center)
            case .denied:
                print("[Notifications] Status: DENIED - user must enable in System Settings > Notifications > Flashcard")
            case .authorized:
                print("[Notifications] Status: Already authorized")
            case .provisional:
                print("[Notifications] Status: Provisional authorization")
            case .ephemeral:
                print("[Notifications] Status: Ephemeral authorization")
            @unknown default:
                print("[Notifications] Status: Unknown (\(settings.authorizationStatus.rawValue))")
                self.requestAuthorizationNow(center: center)
            }
        }
    }

    private func requestAuthorizationNow(center: UNUserNotificationCenter) {
        print("[Notifications] Requesting authorization...")

        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("[Notifications] ERROR requesting permission: \(error.localizedDescription)")
                    return
                }

                if granted {
                    print("[Notifications] Permission GRANTED by user")
                } else {
                    print("[Notifications] Permission DENIED by user")
                    print("[Notifications] To enable: System Settings > Notifications > Flashcard")
                }
            }
        }
    }

    func startNotificationTimer() {
        // Set next notification time
        nextNotificationTime = Date().addingTimeInterval(TimeInterval(intervalSeconds))

        notificationTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(intervalSeconds), repeats: true) { [weak self] _ in
            self?.sendFlashcardNotification()
            // Reset next notification time
            self?.nextNotificationTime = Date().addingTimeInterval(TimeInterval(self?.intervalSeconds ?? 600))
        }

        // Start countdown update timer (updates every second for smooth countdown)
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            // The menu will refresh on next open, no need to update constantly
            // This just keeps the nextNotificationTime accurate
        }

        // Also fire immediately for first card
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.sendFlashcardNotification()
        }
    }

    func sendFlashcardNotification() {
        guard !isPaused else {
            print("[Flashcard] Paused, skipping notification")
            return
        }
        guard !words.isEmpty else {
            print("[Flashcard] No words loaded, skipping notification")
            return
        }

        // Select next word using SM-2 algorithm
        guard let word = sm2.selectNextWord(from: words, progress: progressManager.progress) else {
            print("[Flashcard] No word selected by SM-2")
            return
        }

        print("[Flashcard] Sending notification for: \(word.dutch)")

        let content = UNMutableNotificationContent()
        content.title = "Flashcard"
        content.body = word.dutch
        content.sound = isMuted ? nil : .default
        content.userInfo = ["wordId": word.id]

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("[Flashcard] ERROR sending notification: \(error.localizedDescription)")
            } else {
                print("[Flashcard] Notification sent successfully")
            }
        }
    }

    // Handle notification click
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let wordId = response.notification.request.content.userInfo["wordId"] as? String,
           let word = words.first(where: { $0.id == wordId }) {
            DispatchQueue.main.async {
                self.showFlashcardWindow(for: word)
            }
        }
        completionHandler()
    }

    // Show notification when app is in foreground
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if isMuted {
            completionHandler([.banner])
        } else {
            completionHandler([.banner, .sound])
        }
    }

    func showFlashcardWindow(for word: Word) {
        if flashcardWindowController == nil {
            flashcardWindowController = FlashcardWindowController()
        }
        flashcardWindowController?.showWord(word, progressManager: progressManager, sm2: sm2)
    }
}
