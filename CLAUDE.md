# Working on this repo

SwiftUI app in `App/`, logic without UI in the local package `Core/`, UI tests in `UITests/`. iOS 26 or newer, no third-party code in the app.

## Rules that must hold

- The user's coordinates and the address they type stay in memory. Never store or log them, and never send them to a server of ours. Only MapKit may receive the address text and the map area.
- Directions pass on the destination only.
- Never show "open" or "closed" unless the data supports it. When unsure, show "hours not known". Hours the parser doesn't understand are unknown, not an error and not closed.
- Opening hours are worked out in Helsinki time, whatever the device's time zone.
- Ask for location only after the user taps the button.
- The list must work without the map and without a connection. Every state needs text, not only colour.
- All user-facing text lives in `App/Localizable.xcstrings` and `App/InfoPlist.xcstrings`, in both Finnish and English. Finnish is the fallback.
- No API keys, accounts or analytics.
- Tests never use live services or the real date. Inject the clock, location, address search and data.
- `TestScenario` and everything else for UI tests stays inside `#if DEBUG`.

## Checks

`make test`, then `make run` and use the app yourself: search several times in a row, switch between list and map, and look at it in dark mode and at the largest text size.

After changing the hours parser or the pharmacy data, run `scripts/update-data.sh`. It regenerates the expected opening hours with opening_hours.js, which is a development tool only.
