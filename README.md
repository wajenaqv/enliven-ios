<p align="center"><img src="Brand/AppIcon-iOS-1024.png" alt="" width="128"></p>

<h1 align="center">Enliven for iPhone</h1>

<p align="center"><b>Bring your Lock Screen to life.</b><br>
Turn a short video into a Live Photo wallpaper that actually moves, right on your iPhone.</p>

<p align="center">
<img src="Brand/screenshots/make.png" alt="Enliven's start screen: Bring your Lock Screen to life, with a Choose a video button" width="240">
<img src="Brand/screenshots/editor.png" alt="The editor: a video preview with Play the clip, and a slider for the key photo" width="240">
<img src="Brand/screenshots/join.png" alt="The Join tab: Two files, one Live Photo, with a Choose the two files button" width="240">
</p>

- **Make:** pick a video from Photos or Files, choose the stretch (at most 5 s) and the key photo, and tap **Add to Photos**. Then in Photos: **Share → Use as Wallpaper**, keep **Live** on, and lock your phone.
- **Join:** got a Live Photo as two files (`IMG_1234.HEIC` and `IMG_1234.MOV`, from a PC, Google Drive or an iCloud.com download)? Pick both and Enliven puts them back together in Photos as one Live Photo.

## Why

Ordinary video-to-Live-Photo converters make Live Photos the Lock Screen refuses with **"Motion Not Available"**. The Lock Screen needs things Apple doesn't document, and Enliven writes them:

- 8-bit HEVC video, at most 1920 px on the long side and 5 seconds
- a `live-photo-info` timed-metadata track with one sample per frame
- a `still-image-time` sample at the key photo, never in the first half second
- a key photo carrying the movie's content identifier

On a Mac? [Enliven](https://github.com/wajenaqv/enliven) is the Mac app and command-line tool that does the same.

## Get it

There's no App Store or TestFlight build: publishing one needs a paid Apple Developer Program membership. You can build it and put it on your own iPhone for free.

**You need:** a Mac with Xcode 26 or later, an iPhone on iOS 26 or later, a cable, and an Apple account.

1. Clone this repo and open `Enliven.xcodeproj` in Xcode.
2. In Xcode, **Settings → Accounts**: sign in with your Apple account. That gives you a free Personal Team.
3. Copy `Config/Local.example.xcconfig` to `Config/Local.xcconfig` and fill in:
   - `DEVELOPMENT_TEAM`: your team's ID (Xcode → Settings → Accounts → your account → the team)
   - `BUNDLE_ID_PREFIX`: something that is yours, like `com.yourname`. Apple lets only one account use each bundle ID.

   `Local.xcconfig` isn't committed, so your team stays on your Mac.
4. Connect your iPhone, pick it as the run destination at the top of Xcode, and click **Run**.
5. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode** (it restarts), then trust your account in **Settings → General → VPN & Device Management**.

With a free Personal Team the app stops opening after 7 days; click **Run** in Xcode again to renew it.

To try it without an iPhone, pick a Simulator as the run destination; no `Local.xcconfig` needed.

## For developers

- The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`, then `xcodegen`). Change `project.yml`, not the project, and commit both.
- `Packages/EnlivenKit` is a copy of the conversion library in [wajenaqv/enliven](https://github.com/wajenaqv/enliven). A fix to the conversion belongs in both.
- Debug builds take `-EnlivenTest <video path>` (convert it and add it to Photos) and `-EnlivenOpen <video path>` (open it) as launch arguments, for testing without tapping.

## Credits

The Live Photo metadata layout was measured by [LivePaper](https://github.com/Yuyang16Z/LivePaper) and written down by [Glitter Live](https://github.com/BuddhaNag12/glitter-live), both MIT; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Enliven is MIT licensed.
