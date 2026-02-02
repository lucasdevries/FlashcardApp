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
    var notificationTimer: Timer?
    var isPaused: Bool = false
    var isMuted: Bool = UserDefaults.standard.bool(forKey: "isMuted")
    var intervalSeconds: Int = UserDefaults.standard.object(forKey: "intervalSeconds") as? Int ?? 600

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
            if let loadedWords = CSVParser.parse(filePath: path), !loadedWords.isEmpty {
                self.words = loadedWords
                print("[App] Loaded \(words.count) words from \(path)")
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

    @objc func togglePause() {
        isPaused.toggle()
        if isPaused {
            notificationTimer?.invalidate()
            notificationTimer = nil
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
        if !isPaused {
            startNotificationTimer()
        }
        updateMenu()
    }

    @objc func importCSV() {
        let panel = NSOpenPanel()
        panel.title = "Import Word List"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url {
            // Parse the new CSV
            guard let newWords = CSVParser.parse(filePath: url.path), !newWords.isEmpty else {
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
            } catch {
                print("[Import] Failed to copy CSV: \(error)")
            }

            // Update words and reset progress
            self.words = newWords
            progressManager.resetProgress()

            let alert = NSAlert()
            alert.messageText = "Import Successful"
            alert.informativeText = "Loaded \(newWords.count) words. Progress has been reset."
            alert.alertStyle = .informational
            alert.runModal()

            print("[Import] Imported \(newWords.count) words from \(url.path)")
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
        notificationTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(intervalSeconds), repeats: true) { [weak self] _ in
            self?.sendFlashcardNotification()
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
