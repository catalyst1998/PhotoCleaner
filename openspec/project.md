# PhotoCleaner Project Context

## Product Goal

PhotoCleaner is an iOS photo cleanup app. Its primary goal is to help users quickly review, delete, and organize photos from their system photo library while keeping every destructive action explicit, reversible through the system flow where available, and respectful of iOS privacy controls.

The app focuses on two main capabilities:

- Random photo review: select a small random batch of photos from the user's accessible photo library and let the user review them quickly with swipe-based interactions.
- Duplicate photo detection: identify duplicate or near-duplicate photos and help the user decide which ones to keep or delete.

## Technology Stack

- Platform: iOS
- Language: Swift
- UI framework: SwiftUI
- Photo library integration: Photos framework (`PhotoKit`)
- Preferred architecture: small, testable Swift types with SwiftUI views backed by observable view models or state containers.

Avoid introducing third-party dependencies unless a change proposal explicitly justifies the need and compares it with native iOS APIs.

## Domain Rules

- The app must request photo library authorization before reading user photos.
- The app must support the iOS limited photo library permission mode.
- The app must handle empty libraries, insufficient accessible photos, denied permission, restricted permission, and permission changes while the app is running.
- The app should prefer working with `PHAsset` identifiers and request image data through `PHImageManager` or related Photos framework APIs instead of copying photos into app storage by default.
- The app must avoid permanently caching full-size user photos unless a future proposal explicitly defines retention, cleanup, and privacy behavior.

## Deletion Requirements

All photo deletion behavior must follow iOS Photos framework rules and system confirmation behavior.

- The app must use Photos framework deletion APIs, such as `PHPhotoLibrary.performChanges`, for photo deletion.
- The app must not remove a photo from the user-facing deck or duplicate group as deleted until the Photos deletion request succeeds.
- If the user cancels the system deletion confirmation, the app must keep the photo visible and show a non-destructive state.
- If deletion fails, the app must keep the photo visible and expose a recoverable error state.
- The app must never auto-delete photos without an explicit user gesture and system confirmation where iOS requires it.
- Batch delete flows must clearly show which assets are selected before requesting deletion.

## UX Principles

- The first screen should be the usable photo cleanup experience, not a marketing or onboarding page.
- The app should feel fast, simple, and focused. Avoid decorative UI that slows down repeated review actions.
- Destructive controls must be visually and behaviorally clear.
- Random review should use direct manipulation gestures:
  - Horizontal swipe: move through the selected photo stack.
  - Upward swipe: request deletion of the current photo.
- Duplicate review should group similar photos clearly and make the recommended keep/delete choices easy to inspect before the user confirms.

## Implementation Preferences

- Keep business rules out of SwiftUI view bodies when possible.
- Prefer async Photos loading APIs or thin wrappers around callback-based PhotoKit APIs.
- Keep photo selection, deck state, deletion state, and duplicate detection state testable without requiring SwiftUI rendering.
- Use lightweight thumbnails for list and deck previews; request higher quality images only when needed for close inspection or duplicate analysis.
- Duplicate detection should start with conservative exact or near-exact matching. More aggressive visual similarity matching should be proposed separately if it increases false-positive risk.

## OpenSpec Guidance

Use separate changes for independent capabilities. Recommended first changes:

- `add-photo-library-foundation`: authorization, asset fetching, thumbnail loading, and deletion service.
- `add-random-photo-review-deck`: random batch selection, stacked deck UI, horizontal navigation, and upward deletion.
- `add-duplicate-photo-detection`: duplicate grouping, review UI, and safe batch deletion.

Every proposal should include edge cases for authorization, limited library access, insufficient photos, deletion cancellation, and deletion failure when relevant.
