# AnimeVietPlayer

SwiftUI native iOS anime browser. The app uses a native catalog/search UI and is prepared to use `AVPlayer` for HLS playback. Metadata is loaded through the public AniMapper API's AnimeVietSub provider mapping. It does not bypass CAPTCHA, anti-bot checks, regional controls, or authentication.

## Build

Open `AnimeVietPlayer/AnimeVietPlayer.xcodeproj` in Xcode, or run the included GitHub Actions workflow. The workflow creates an **unsigned** IPA artifact; install tooling/signing is intentionally separate.

The API base is centralized in `ContentView.swift`. Open a title, select an AnimeVietSub episode, and the app requests a fresh HTTPS HLS source for native playback. Test catalog, episode loading, and playback separately. The live AniMapper response and playback on iPhone still need verification.
