# Current State

## Status
- Added native episode selection and HTTPS HLS playback using the documented AniMapper endpoints. Live response shape and playback remain unverified.
- Corrected Xcode source-group and Info.plist paths.
- Persistent memory initialized on 2026-12-02.
- Created a new SwiftUI native catalog project under `AnimeVietPlayer/`.
- Added an unsigned IPA GitHub Actions workflow at `.github/workflows/build-ipa.yml`.
- Found public AniMapper documentation exposing search, metadata, and AnimeVietSub stream-provider mappings; wired the search API into the native UI.
- Verification pages are left for the user to complete manually; no anti-bot bypass was implemented.

## Pending
- Run the project on macOS/Xcode; Linux cannot validate `xcodebuild` or iOS runtime behavior.
- Confirm AniMapper usage limits/terms and implement metadata, episode selection, and permitted HLS playback from its streaming API.
- Add signing only if requested, using Apple credentials in GitHub Secrets.

## Next step
Push this folder to GitHub, run the workflow, and test the resulting IPA on a device. Replace the provider URL if the official domain changes.

## Changed files
- `AGENTS.md`
- `MEMORY.md`
- `STATE.md`
- `AnimeVietPlayer/AnimeVietPlayerApp.swift`
- `AnimeVietPlayer/ContentView.swift`
- `AnimeVietPlayer/AnimeWebView.swift`
- `AnimeVietPlayer/Info.plist`
- `AnimeVietPlayer/AnimeVietPlayer.xcodeproj/project.pbxproj`
- `.github/workflows/build-ipa.yml`
- `README.md`
- `.gitignore`
