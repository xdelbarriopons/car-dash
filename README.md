# Car Dash

A landscape car dashboard for iPhone: Google Maps with in-app turn-by-turn navigation, Spotify now playing and controls, weather, speed, and a big phone keypad. It's built in the cloud on GitHub's free Mac machines and installed with SideStore, so you don't need a Mac or a paid Apple developer account.

```
┌──────┬───────────────────────────────┬──────────────┐
│ 23:46│ 🔍                       ⌖    │  Now playing │
│ ▭    │                               │  ◀◀  ▶  ▶▶  │
│ [Map]│        Google map             │              │
│[Music]                               ├──────────────┤
│[Phone]  (54 km/h)   [12 min · End] ▢ │  -4° Cloudy  │
│  ▦   │                            ⤢  │  Andorra     │
└──────┴───────────────────────────────┴──────────────┘
```

Work through the steps in order. The first time takes about an hour.

---

## 1. Build it on GitHub (about 15 minutes)

1. On github.com, create a **new public repository** called `car-dash`. Leave it empty, with no README.
2. On your Linux machine, in the folder with `car-dash.zip`:

   ```bash
   unzip car-dash.zip
   cd car-dash
   git init -b main
   git add .
   git commit -m "Car Dash"
   git remote add origin https://github.com/YOUR-NAME/car-dash.git
   git push -u origin main
   ```

   When git asks for a password, use a personal access token or run `gh auth login`.

3. Open the repo's **Actions** tab. "Build Car Dash" runs by itself, and the first run takes around 10 to 15 minutes.
   - **Green:** go to **Releases**, where you'll find `CarDash.ipa`.
   - **Red:** open the failed run, download the **build-log** artifact at the bottom, and send me the lines with `error:` in them. I'll fix the code.

**Why a public repo?** GitHub's Mac builders are free for public repos. Nothing secret is in the code: your Google and Spotify keys are typed into the app and stay in the iPhone's Keychain.

## 2. Set up SideStore (once, about 20 minutes)

SideStore installs apps signed with your own Apple ID and refreshes them on the phone. The official guide is at **docs.sidestore.io**. In short:

1. On the iPhone, install **LocalDevVPN** from the App Store, open it, connect, and allow the VPN.
2. On Linux, install `usbmuxd` (`sudo apt install usbmuxd` or `sudo dnf install usbmuxd`).
3. Download **iloader** from the SideStore docs (DEB, RPM or AppImage) and run it:
   `chmod +x iloader*.AppImage && ./iloader*.AppImage`
4. Plug in the iPhone, tap **Trust**, sign in with your Apple ID in iloader, and install SideStore.
   - If iloader doesn't see the phone, open another terminal and run `sudo systemctl stop usbmuxd`, then `sudo usbmuxd -v -f`.
5. Turn on **Settings › Privacy & Security › Developer Mode** on the iPhone. The iPhone restarts.

## 3. Install Car Dash

1. In Safari on the iPhone, open `github.com/YOUR-NAME/car-dash/releases` and download **CarDash.ipa**.
2. Open **SideStore › My Apps › +** and choose the file. LocalDevVPN must be connected.
3. **Every 7 days:** in SideStore, tap **My Apps › Refresh All** on Wi-Fi, with the VPN on. A free Apple ID allows 3 sideloaded apps, including SideStore itself.

## 4. Get a Google Maps key (about 15 minutes)

1. Go to **console.cloud.google.com**, create a project called "Car Dash", and link a billing account. Google requires a card even for the free allowance.
2. In **APIs & Services › Library**, enable these three:
   - **Maps SDK for iOS**
   - **Navigation SDK**
   - **Places API (New)**
3. In **APIs & Services › Credentials**, choose **Create credentials › API key**, then edit the key:
   - **API restrictions:** limit it to the three APIs above.
   - **Application restrictions:** choose **iOS apps** and add the **Bundle ID** that Car Dash shows in its Settings. Use the ID the app shows, because SideStore can change it.
4. **Protect yourself from surprise bills:**
   - In **Billing › Budgets & alerts**, make a €5 budget with email alerts. Note that an alert warns you but doesn't stop charges.
   - In **APIs & Services › Navigation SDK › Quotas**, set a daily cap of about 50. Under **Places API (New)**, cap autocomplete requests at about 300 a day. Quotas are what actually stop spending.

   For reference, the map itself is free in iPhone apps, and navigation is free for the first 1,000 destinations a month.

## 5. Make a Spotify app (about 5 minutes, needs Premium)

1. Go to **developer.spotify.com/dashboard** and choose **Create app**:
   - **Name:** Car Dash
   - **Redirect URI:** `cardash://spotify-login`
   - **APIs used:** tick **iOS**
2. In the app's **Settings**, add the **Bundle ID** that Car Dash shows under *iOS app bundles*.
3. Copy the **Client ID**.
4. If Spotify asks, add your own Spotify email under **User Management**.

## 6. First launch

1. Open Car Dash, tap the grid button, then **Settings**.
2. Paste the Google key and tap **Save key**. Then close Car Dash in the app switcher and open it again, because Google loads the key once per launch.
3. Accept Google's navigation terms, and allow location.
4. When you start your first route, iOS asks again: choose **Change to Always Allow**, so directions continue with the screen off.
5. Back in **Settings**, paste the Spotify **Client ID**, tap **Save Client ID**, then **Connect Spotify**. Spotify opens for a second and sends you back.

**To test navigation at home:** turn on **Settings › Simulate driving along routes**. You'll "drive" the route without moving.

## 7. Open it automatically in the car

1. Open **Shortcuts › Automation › + › Bluetooth**.
2. Choose your car adapter, then **Is Connected** and **Run Immediately**.
3. Choose **New Blank Automation › Add Action › Open App › Car Dash**.

You can also add a **Set Focus › Driving** action to the same automation if you want.

---

## How it behaves

- **Maps:** the dashboard shows a Google map with live traffic. Tap 🔍, pick a place, and Google's turn-by-turn directions, with voice, run inside the map. The bar at the bottom shows time left, distance and arrival time, with an **End** button. The buttons on the right are: follow me, whole route, map or satellite, and full-width map.
- **Spotify:** the card shows the song, artwork and ◀◀ ▶ ▶▶. Tap the song to open the music screen with your recent playlists.
  - Spotify only lets Car Dash stay connected while it's on screen. When you come back, it reconnects by itself.
  - If Spotify's login has expired, which happens about once an hour, tap **Connect Spotify**. It flips to Spotify and back in a second.
- **Phone:** you get a keypad, favourites (press **+** to pick from your contacts, or press and hold a favourite to remove it), a **Contacts** button and recents.
  - iOS doesn't let any app read the real call history, so **Recents** lists the calls you start from Car Dash.
  - Calls use the normal iPhone call screen, and come through your car speakers via the adapter.
- **Grid button:** shortcuts to Google Maps, Spotify, Waze, Messages and Settings.
- **The screen stays on** while Car Dash is open.

## Updating

When I send you changed files, replace them in the folder, then run:

```bash
git add -A && git commit -m "Update" && git push
```

Wait for the new release, download the new `CarDash.ipa`, and install it in SideStore over the old one. Your settings and keys are kept.

## What's in the project

```
project.yml                     Xcode project description (XcodeGen builds the project on GitHub)
.github/workflows/build.yml     Cloud build → unsigned CarDash.ipa in Releases
CarDash/App                     App start-up and lifecycle
CarDash/Services                Google map and navigation, Places search, Spotify, location, weather, settings and Keychain
CarDash/Views                   Dashboard, dock, map panel, music, weather, phone, launcher, settings
```

Requires iOS 18 or later. Built with Google Navigation SDK 11.4.0 and Spotify iOS SDK 5.0.1.
