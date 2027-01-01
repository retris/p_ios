# Lähin apteekki / Nearest pharmacy

An iOS app that finds the nearest pharmacies in Finland and shows which are open. In Finnish and English.

<p>
  <img src="docs/list.png" width="280" alt="The nearest pharmacies as a list, with distance, today's hours and buttons">
  <img src="docs/map.png" width="280" alt="The same pharmacies as numbered pins, with one selected">
</p>

## Run it

Needs Xcode 26 with an iOS 26 simulator. Open `PharmacyFinder.xcodeproj` and press Run, or:

```sh
make run                          # builds and opens the app in the iPhone 17 simulator
make run DEVICE="iPhone 16e"      # or another one
make test                         # every test
```

There are no keys, accounts or packages to set up. To run it on a phone, choose your own team under Signing & Capabilities.

## How it works

The app carries a file with every pharmacy it knows in Finland and does the rest on the device: sorting by distance, working out opening hours and filtering. Apple's MapKit provides the map and address search. There is no server of its own.

| Folder | Contents |
|---|---|
| `Core/` | Swift package without UI: distance, opening hours, holidays, data checks. Tested in seconds without a simulator. |
| `App/` | SwiftUI views, the app model, and the services for location, address search and network |
| `UITests/` | Tests that use the app as a person would, with a fixed clock, location, search and data |
| `scripts/` | Development tools. Nothing here ships in the app. |

## Trade-offs

### Straight line, not walking distance

"Nearest" is the straight-line distance, and the app says so. It is instant, works offline and keeps the user's coordinates on the device. The cost is accuracy: across a bay or railway, the nearest pharmacy by line may not be the quickest to reach. Showing ten results and a directions button softens that. MapKit can give walking times, but each request would send the user's position to Apple. If added, it should be optional and say that.

### A small parser for opening hours

OpenStreetMap writes hours as text such as `Mo-Fr 09:00-17:00; Su,PH off`. The full syntax is large, and the well-known library for it is JavaScript. I compared three ways:

| Option | For | Against |
|---|---|---|
| Swift parser for the patterns in the data | No dependency, easy to test | New syntax shows as "not known" until it is added |
| opening_hours.js in JavaScriptCore | Full syntax; it read every string | 1.1 MB script, LGPL-3.0 terms, and the holiday rule is still needed on top |
| Precomputed timetable | Simplest app | Runs out, and every data refresh needs the extra step |

I chose the parser. The data has 622 pharmacies with hours, in 325 different strings. A test compares the parser with opening_hours.js for all of them, on all 378 days from 28 December 2026 to 9 January 2028. They agree except on two strings, which the app leaves unknown on purpose (see below).

### "Not known" over a guess

Sending someone to a closed pharmacy is the worst thing this app can do. Hours that are missing, unreadable or conditional show as "Hours not known", never "Closed". On public holidays, Christmas Eve and Midsummer Eve, the app makes no claim unless the pharmacy's data covers that day. Hours always use Helsinki time.

This app is stricter than the [web version](https://github.com/retris/p_web), where checking the plan for this one turned up cases that say "Open" without support in the data:

- On Midsummer Eve, a month range such as `Jun-Aug`, or the fixed date `Jun 21`, counted as covering the day.
- Holiday hours given only for even weeks also counted in odd weeks.
- `Su 11:00-16:00 || "parittomina viikkoina"` (on odd weeks) showed as open every Sunday. The note doesn't say which hours it limits, so here the whole string is unknown.

### OpenStreetMap, with downloads

I found no downloadable official list of pharmacies with locations. OpenStreetMap had 785 on 1 January 2027: 97% with a name, 92% with a street and 79% with opening hours. I haven't been able to check that total against an official count, so some may be missing or out of date.

The snapshot in the app works offline from the first launch. At most once a day the app also looks for a newer one in the web app's repository. It accepts a file only if it is valid, newer, not dated in the future and has at least 95% as many pharmacies as now. New data is used from the next search, so the results don't change while someone reads them. Data over 30 days old comes with a warning.

### iOS 26 only

One code path, the current MapKit address API and the system's own look. The cost is that people on older versions can't use it.

## Privacy

Looking for a pharmacy can reveal something about a person's health, so the app shares as little as it can. There are no accounts or analytics. The location and the address stay in memory and are never logged. The only things stored are the downloaded pharmacy data and the time of the last check.

| Who | What they see |
|---|---|
| Apple, map | IP address and the map area viewed, which hints at the location. On iPhone, only after the map is opened; on iPad the map is next to the list. |
| Apple, address search | The text typed, including unfinished text while typing |
| Apple Maps | The pharmacy's name and position, when the user taps Directions |
| GitHub | IP address, when the app looks for newer data. Not the location or searches. |

The app asks for location only after a tap on "Use my location".

## Accessibility

The list holds everything the map shows. Status is always given in text and with an icon, not only with colour. Buttons are at least 44 points, and the layout changes for the accessibility text sizes. UI tests run Xcode's accessibility audit, and a unit test calculates colour contrast in light and dark mode. Labels and grouping for VoiceOver are checked through the accessibility tree. **Nobody has yet listened through the app with VoiceOver on a real iPhone.**

## Known limits

- When the phone's language is neither Finnish nor English, the app is in Finnish, but iOS shows the location prompt and the app's name in English.
- The map can't report that it failed to load. The app shows a notice when the phone is offline.
- Where pharmacies are in the same building, their pins overlap. "Show on map" in the list reaches each of them.

## Left out on purpose

Swedish, walking times, favourites, accounts, medicine availability and widgets.

## Built with an AI agent

I built this with Claude Code. I wrote the brief, with the rules and the lessons from the web version, and chose the minimum iOS version, the way to read opening hours, no walking times, and how data is updated. The agent researched the options, proposed the plan I approved, and wrote the code and tests.

Checking mattered more than generating. Some things the checks caught:

- **The web app's holiday errors** above, found while planning by running its code on awkward dates.
- **The wrong fallback language.** The plan assumed that Finnish as the development language was enough. A test with a phone in Swedish got English.
- **Return did nothing** if pressed before the suggestions arrived, because the test typed faster than the search answered.
- **Cut-off hours.** At the largest text size the closing time was missing. Every test passed; a screenshot showed it.
- **Hidden pins and unreadable buttons**, also seen only in screenshots: the location dot covered the nearest pharmacy in Mariehamn, and dark mode had white text on light green.
- **Tests that can fail.** The hours comparison passed on its first run, so the parser was broken on purpose to see that the test noticed.

The agent also used the normal app in the simulator with live MapKit, searching in Helsinki, Tampere, Rovaniemi and Mariehamn in a row. `CLAUDE.md` holds the rules it has to follow.

## Licences

Code: [MIT](LICENSE). Pharmacy data: © OpenStreetMap contributors, [ODbL](App/Data/LICENSE.txt), including the extract in `UITests/`. The expected hours in the tests were generated with [opening_hours.js](https://github.com/opening-hours/opening_hours.js) (LGPL-3.0), which is not part of the app.
