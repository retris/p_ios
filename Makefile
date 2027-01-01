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
	TZ=Europe/Helsinki swift test --package-path Core --skip-build
	TZ=America/Los_Angeles swift test --package-path Core --skip-build
	TZ=Asia/Tokyo swift test --package-path Core --skip-build

ui:
	$(BUILD) -derivedDataPath build/ui -only-testing:PharmacyFinderUITests \
		-parallel-testing-enabled YES -parallel-testing-worker-count 2 test
