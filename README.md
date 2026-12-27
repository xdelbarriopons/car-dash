# Car Dash

A landscape car dashboard for iPhone, laid out like CarPlay:

- **Apple Maps** with live traffic and Car Dash's own turn-by-turn directions: a turn card, spoken directions that lower Spotify while they talk, automatic rerouting, and arrival times that account for traffic.
- **Spotify** now playing, with play/pause/skip and your recent playlists.
- **Phone** keypad, favourites and recents.
- **Speed limits and speed cameras** (Waze-style): a limit sign beside your speed, your speed turning red when you're over, and a banner and voice warning before fixed cameras.
- **Live traffic** on the map (Apple Maps), and traffic-aware arrival times.
- **Music screen:** big now playing with a progress bar you can drag, shuffle, repeat and like, your Spotify home as a grid of covers, and **Spotify search** (songs, artists, albums, playlists).
- **Background** from the cover of the song playing, blurred (or graphite or black in Settings), behind light glass cards.
- **Dock:** Dashboard (map and Spotify), full-screen Map, Music, Phone, and the gear for Settings. The map is light by day and dark after sunset (change it in Settings).
- **Swipe the song** on the dashboard left or right to skip.

It costs nothing: there are no map keys and no billing. GitHub builds it on its free Mac machines, and you install it from Linux with iloader.

```
┌──────┬──────────────────────────┬───────────────────┐
│ 23:46│ [↱ 300 m  Turn right …]  │ ▣ Song title      │
│ ▭    │                          │   Artist          │
│ [Map]│       Apple map          │  ◀◀    ▶    ▶▶    │
│[Music]                          │ (Recent)(Playlists)│
│[Phone] (54 km/h) [12 min · End] │ ▣  ▣  ▣  ▣ →      │
│  ▦   │                       ⤢  │                   │
└──────┴──────────────────────────┴───────────────────┘
```

---

## 1. Build on GitHub

Every `git push` to `main` builds the app on a free GitHub Mac. When the run in the **Actions** tab is green, **Releases** has a new `CarDash.ipa`.

```bash
git add -A && git commit -m "Update" && git push
gh run watch
```

**If it goes red**, paste the errors to Claude:

```bash
rm -f build.log
gh run download $(gh run list --limit 1 --json databaseId -q '.[0].databaseId') -n build-log && grep -n -E "error:|fatal error" build.log | head -80
```

## 2. Install on the iPhone with iloader (Linux)

1. Download the newest build:
   ```bash
   rm -f ~/Downloads/CarDash.ipa
   gh release download -R xdelbarriopons/car-dash --pattern CarDash.ipa -D ~/Downloads
   ```
2. Plug in the iPhone and unlock it. Then open iloader:
   ```bash
   WEBKIT_DISABLE_DMABUF_RENDERER=1 iloader
   ```
   That extra setting is needed with NVIDIA graphics.
3. Choose **Import IPA** and pick `~/Downloads/CarDash.ipa`. Reinstalling over the old version keeps your settings.
4. **Every 7 days** (free Apple ID limit), repeat steps 1 to 3.

If iloader asks you to sign in to Apple again, enter the 2FA code right after tapping **Allow** on the iPhone. Don't retry repeatedly: Apple locks the account after too many failed attempts.

## 3. Spotify (5 minutes, needs Premium)

1. Go to **developer.spotify.com/dashboard** and choose **Create app**:
   - **Name:** Car Dash
   - **Redirect URI:** `cardash://spotify-login`
   - **APIs used:** tick **iOS**
2. In the app's **Settings**, add the **Bundle ID** that Car Dash shows in its Settings screen under *iOS app bundles*.
3. In the app's settings, make sure both **iOS** and **Web API** are ticked (Web API is used for music search). Copy the **Client ID**. In Car Dash, tap the gear at the bottom of the dock to open **Settings**, paste it, and tap **Save Client ID** and then **Connect Spotify**.

## 4. Open it automatically in the car

1. Open **Shortcuts › Automation › + › Bluetooth**.
2. Choose your car adapter, then **Is Connected** and **Run Immediately**.
3. Choose **New Blank Automation › Add Action › Open App › Car Dash**.

---

## How it behaves

- **Maps:** tap 🔍 and type a place. Pick it and directions start right away, with a turn card at the top, a voice, and a bar at the bottom showing time left, distance, arrival time and **End**.
  - Swipe a recent place left to open it in **Waze** or **Google Maps** instead.
  - The buttons on the right are: follow me, whole route, map or satellite, and full-width map. The 🔈 button mutes the voice.
  - The voice lowers Spotify's volume while it speaks. Directions keep going with the screen off, and iOS shows a blue location pill meanwhile.
  - **Settings › Simulate driving along routes** lets you test a route at home without moving.
- **Spotify:** the big card has large ◀◀ ▶ ▶▶ buttons and tabs for your Spotify rows (recently played, your playlists, made for you…). Tap a cover to play it. Car Dash stays connected while it's on screen. If Spotify's login has expired (about hourly), tap **Connect Spotify**, which flips to Spotify and back.
- **Phone:** keypad, plus Recents and your Contacts as big buttons. iOS doesn't let apps read the real call history, so recents are the calls you start from Car Dash.
- **The screen stays on** while Car Dash is open.

## Speed limits and cameras

Each week, GitHub downloads the free OpenStreetMap data for the regions in `tools/roaddata/regions.txt` (Andorra, Catalonia, France and the UK), keeps only speed limits and speed cameras, and packs them into the app. The phone looks them up offline. UK limits show in mph on the sign, like the real ones.

- **Driving elsewhere:** add the region's Geofabrik id to `regions.txt` (see download.geofabrik.de, e.g. `aragon` or `midi-pyrenees`), push, and reinstall. Bigger regions make a bigger app.
- **OpenStreetMap is mapped by volunteers.** Some roads have no limit (then no sign shows) and some cameras may be missing or outdated. Always follow the road signs.
- **Legality:** apps warning of fixed cameras are legal in Spain. In France, apps may only warn of wider "danger zones", not exact cameras, so French cameras are left out of the data (`nocameras` in `regions.txt`); French speed limits are still included. Fixed-camera alerts are legal in the UK. Radar *detectors* (devices that sense radar) are illegal in both.

## What's in the project

```
project.yml                     Xcode project description (XcodeGen runs on GitHub)
.github/workflows/build.yml     Cloud build → unsigned CarDash.ipa in Releases
CarDash/App                     App start-up and lifecycle
CarDash/Services                Map and turn-by-turn, place and music search, Spotify, speed limits, location, settings and Keychain
CarDash/Views                   Dashboard, dock, map panel, music, search pages, phone, settings
tools/roaddata                  Builds the offline speed limit and camera data from OpenStreetMap
```

Requires iOS 18 or later. Uses Apple MapKit (free) and Spotify iOS SDK 5.0.1. Speed limits and cameras © OpenStreetMap contributors (ODbL).
