.PHONY: build run clean bundle install icons

APP_NAME = FlashcardApp
BUILD_DIR = .build/release
BUNDLE_NAME = Flashcard.app
INSTALL_DIR = /Applications
ICON_SCRIPT = generate_icon.swift
ASSETS_DIR = FlashcardApp/Assets.xcassets
ICONSET_DIR = $(ASSETS_DIR)/AppIcon.appiconset

# Generate app icons
icons:
	@echo "Generating app icons..."
	@swift $(ICON_SCRIPT)
	@echo "Icons generated successfully"

# Build the executable
build:
	swift build -c release

# Bundle into .app
bundle: icons build
	@echo "Creating app bundle..."
	rm -rf $(BUNDLE_NAME)
	mkdir -p $(BUNDLE_NAME)/Contents/MacOS
	mkdir -p $(BUNDLE_NAME)/Contents/Resources
	cp $(BUILD_DIR)/$(APP_NAME) $(BUNDLE_NAME)/Contents/MacOS/
	cp FlashcardApp/Info.plist $(BUNDLE_NAME)/Contents/
	cp ../woorden.csv $(BUNDLE_NAME)/Contents/Resources/ 2>/dev/null || cp woorden.csv $(BUNDLE_NAME)/Contents/Resources/ 2>/dev/null || echo "Note: Copy woorden.csv manually to $(BUNDLE_NAME)/Contents/Resources/"
	@echo "Creating .icns file..."
	@mkdir -p $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset
	@cp $(ICONSET_DIR)/icon_16x16.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_16x16.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_16x16@2x.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_16x16@2x.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_32x32.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_32x32.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_32x32@2x.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_32x32@2x.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_128x128.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_128x128.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_128x128@2x.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_128x128@2x.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_256x256.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_256x256.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_256x256@2x.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_256x256@2x.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_512x512.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_512x512.png 2>/dev/null || true
	@cp $(ICONSET_DIR)/icon_512x512@2x.png $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset/icon_512x512@2x.png 2>/dev/null || true
	@iconutil -c icns $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset -o $(BUNDLE_NAME)/Contents/Resources/AppIcon.icns 2>/dev/null || echo "Note: iconutil not available, icon may not display"
	@rm -rf $(BUNDLE_NAME)/Contents/Resources/AppIcon.iconset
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
	rm -f $(ICONSET_DIR)/icon_*.png
