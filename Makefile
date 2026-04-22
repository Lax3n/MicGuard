.PHONY: build dev install uninstall clean

# Build the .app bundle (release)
build:
	./build_app.sh release

# Run directly via SPM (no bundle — launch-at-login will be unavailable)
dev:
	swift run MicGuard

# Build and install into /Applications
install: build
	rm -rf /Applications/MicGuard.app
	cp -R build/MicGuard.app /Applications/
	open /Applications/MicGuard.app

# Remove the installed app
uninstall:
	-killall MicGuard 2>/dev/null || true
	rm -rf /Applications/MicGuard.app
	defaults delete io.velys.micguard 2>/dev/null || true

# Remove build artifacts
clean:
	rm -rf .build build
