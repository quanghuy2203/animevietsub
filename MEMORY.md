# Project Memory

## Goal
Build a Swift iOS application for browsing and watching anime, with IPA builds produced through GitHub Actions. The user wants AnimeVietSub as a content source.

## Stable requirements
- Native Swift/iOS implementation.
- Automate IPA generation with GitHub Actions.
- Account for access from outside Vietnam, where AnimeVietSub may show a verification page.
- Preserve application functionality and make minimal, maintainable changes.
- Never store credentials, Apple signing assets, API keys, cookies, or verification tokens in project memory or source control.

## Security and integration boundaries
- A verification or anti-bot page must not be programmatically bypassed.
- Preferred integration order:
  1. Official or explicitly authorized API/feed.
  2. A normal in-app browser flow in which the user completes verification themselves, if the website permits embedding and playback.
  3. A provider-approved backend/proxy deployed in an allowed region, with no evasion of access controls.
- Confirm the site's terms, media rights, embedding rules, and technical interface before implementing extraction or playback.
- Apple signing certificates and provisioning profiles belong in encrypted GitHub repository secrets, never committed files.

## Current architecture knowledge
- No repository or application source is present in the current workspace yet.
- No existing memory files were available when this system was initialized.
- Architecture, deployment target, UI framework (SwiftUI/UIKit), player technology, data model, and signing method remain unknown.

## Working conventions
- Start from `STATE.md`, then load only relevant memory/source sections.
- Verify remembered implementation details against current code.
- Record stable decisions here and temporary progress in `STATE.md`.
- Keep memory compact and deduplicated.
