# make run   builds the app and opens it in the simulator
# make test  runs every test; unit and UI tests run side by side with make -j2 test
DEVICE ?= iPhone 17
BUNDLE = io.github.retris.pharmacyfinder
BUILD = xcodebuild -project PharmacyFinder.xcodeproj -scheme PharmacyFinder -destination 'platform=iOS Simulator,name=$(DEVICE)' -quiet

.PHONY: run test unit ui

run:
	$(BUILD) -derivedDataPath build/run build
	xcrun simctl bootstatus '$(DEVICE)' -b
	open -a Simulator
	xcrun simctl install '$(DEVICE)' build/run/Build/Products/Debug-iphonesimulator/PharmacyFinder.app
	xcrun simctl launch --terminate-running-process '$(DEVICE)' $(BUNDLE)

test: unit ui

# The opening hours must not depend on the time zone of the device.
unit:
	swift build --package-path Core --build-tests
	printf '%s\n' Europe/Helsinki America/Los_Angeles Asia/Tokyo | \
		xargs -P 3 -I{} env TZ={} swift test --package-path Core --skip-build --ignore-lock

ui:
	$(BUILD) -derivedDataPath build/ui -only-testing:PharmacyFinderUITests test
