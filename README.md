<p align="center"><img src="Brand/AppIcon-iOS-1024.png" alt="" width="128"></p>

<h1 align="center">Enliven for iPhone</h1>

<p align="center"><b>Bring your Lock Screen to life.</b><br>
Turn a short video into a Live Photo wallpaper that actually moves, right on your iPhone.</p>

- **Make:** pick a video from Photos or Files, choose the stretch (at most 5 s) and the key photo, and tap **Add to Photos**. Then in Photos: **Share → Use as Wallpaper**, keep **Live** on, and lock your phone.
- **Join:** got a Live Photo as two files (`IMG_1234.HEIC` and `IMG_1234.MOV`, from a PC, Google Drive or an iCloud.com download)? Pick both and Enliven puts them back together in Photos as one Live Photo.

Ordinary converters make Live Photos the Lock Screen refuses with "Motion Not Available". Enliven writes what it needs: 8-bit HEVC at most 1920 px and 5 s, a `live-photo-info` track with one sample per frame, a `still-image-time` sample at the key photo (never in the first half second), and a key photo carrying the movie's content identifier.

The Mac app and command-line tool are [Enliven](https://github.com/wajenaqv/enliven). This app carries its own copy of their conversion library, `Packages/EnlivenKit`.

## Build and install

Needs Xcode 26 or later and an iPhone on iOS 26 or later.

```sh
brew install xcodegen
xcodegen                 # makes Enliven.xcodeproj from project.yml
open Enliven.xcodeproj
```

In Xcode: **Settings → Accounts**, sign in with your Apple account (free). Select the **Enliven** target → **Signing & Capabilities** → your Personal Team. Connect the iPhone, pick it as the run destination and click **Run**. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode**, and trust your account in **Settings → General → VPN & Device Management**.

With a free account the app runs for 7 days; run it from Xcode again to renew.

## Credits

The Live Photo metadata layout was measured by [LivePaper](https://github.com/Yuyang16Z/LivePaper) and written down by [Glitter Live](https://github.com/BuddhaNag12/glitter-live), both MIT; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). MIT licence.
