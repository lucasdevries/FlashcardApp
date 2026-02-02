.PHONY: build run clean bundle install

APP_NAME = FlashcardApp
BUILD_DIR = .build/release
BUNDLE_NAME = Flashcard.app
INSTALL_DIR = /Applications

# Build the executable
build:
	swift build -c release

# Bundle into .app
bundle: build
	@echo "Creating app bundle..."
	rm -rf $(BUNDLE_NAME)
	mkdir -p $(BUNDLE_NAME)/Contents/MacOS
	mkdir -p $(BUNDLE_NAME)/Contents/Resources
	cp $(BUILD_DIR)/$(APP_NAME) $(BUNDLE_NAME)/Contents/MacOS/
	cp FlashcardApp/Info.plist $(BUNDLE_NAME)/Contents/
	cp ../woorden.csv $(BUNDLE_NAME)/Contents/Resources/ 2>/dev/null || cp woorden.csv $(BUNDLE_NAME)/Contents/Resources/ 2>/dev/null || echo "Note: Copy woorden.csv manually to $(BUNDLE_NAME)/Contents/Resources/"
	@echo "Signing app bundle..."
	codesign --force --deep --sign - $(BUNDLE_NAME)
	@echo "Created and signed $(BUNDLE_NAME)"

# Run the app
run: bundle
	open $(BUNDLE_NAME)

# Install to Applications folder
install: bundle
	cp -R $(BUNDLE_NAME) $(INSTALL_DIR)/
	@echo "Installed to $(INSTALL_DIR)/$(BUNDLE_NAME)"

# Clean build artifacts
clean:
	rm -rf .build
	rm -rf $(BUNDLE_NAME)
