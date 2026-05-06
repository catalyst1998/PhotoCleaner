## Why

PhotoCleaner's core features depend on safe access to the user's system photo library. Before building the random review deck or duplicate detection, the app needs a reusable foundation for authorization, asset fetching, thumbnail loading, and deletion that respects iOS privacy and Photos confirmation behavior.

## What Changes

- Add a photo library foundation capability for requesting and observing Photos authorization.
- Support `authorized`, `limited`, `denied`, `restricted`, and `notDetermined` states in user-facing app state.
- Fetch user-accessible photo assets through the Photos framework without copying full-size photos into app storage.
- Load thumbnails for browsing and review experiences.
- Delete selected photos through Photos framework change requests and iOS system confirmation.
- Preserve app state correctly when deletion succeeds, fails, or is cancelled by the user.
- Add required photo library privacy usage descriptions to generated Info.plist build settings.

### Scope

- Native Swift / SwiftUI / PhotoKit foundation only.
- Small testable services and state types that later features can reuse.
- Minimal UI states needed to request permission, display authorization status, and exercise the foundation.

### Non-goals

- No random stacked photo deck UI in this change.
- No duplicate or near-duplicate detection algorithm in this change.
- No batch duplicate review flow in this change.
- No third-party image processing or photo database dependency.
- No permanent full-size photo cache.

### Risks

- Photos deletion behavior depends on iOS system confirmation and can be cancelled by the user.
- Limited library access can make the accessible asset count smaller than the total library.
- Permission state can change outside the app and must not leave stale UI or stale assumptions.
- Simulator validation may not fully represent a user's real photo library size or iCloud-backed assets.

### Open Questions

- Should the first implementation expose a simple developer-only foundation screen, or should it immediately replace `ContentView` with a small user-facing permission and photo preview entry point?
- Should deletion error messages distinguish user cancellation from other Photos framework failures when the API exposes enough detail?

## Capabilities

### New Capabilities

- `photo-library-foundation`: Authorization, user-accessible photo asset fetching, thumbnail loading, deletion requests, and permission/deletion edge-case handling through the Photos framework.

### Modified Capabilities

- None.

## Impact

- Affected code: SwiftUI app entry content, new Photos framework service/state types, and generated Info.plist privacy keys in Xcode build settings.
- APIs: Photos framework / PhotoKit authorization, asset fetch, image request, and deletion APIs.
- Dependencies: No third-party dependencies.
- Systems: iOS photo library permission flow, limited access flow, and system deletion confirmation.
