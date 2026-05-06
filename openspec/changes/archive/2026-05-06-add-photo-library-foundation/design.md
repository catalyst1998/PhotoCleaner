## Context

PhotoCleaner is currently a minimal SwiftUI app with `PhotoCleanerApp` loading `ContentView`. There is no Photos framework integration, no photo permission handling, and no app-owned photo state.

This change creates the foundation that later capabilities need before they can build a random review deck or duplicate detection. The foundation must respect iOS photo privacy, limited library access, and system deletion confirmation. SwiftUI should remain responsible for rendering and user gestures, while PhotoKit side effects live in small service types.

## Goals / Non-Goals

**Goals:**

- Introduce a reusable photo library authorization model that covers `authorized`, `limited`, `denied`, `restricted`, and `notDetermined`.
- Add a PhotoKit-backed service for requesting authorization, fetching accessible photo assets, requesting thumbnails, observing library changes, and deleting selected assets.
- Keep app state changes conservative: deletion only removes an asset from visible state after Photos reports success.
- Add privacy usage descriptions to the generated Info.plist build settings.
- Provide enough UI/state plumbing to exercise permission and basic photo access safely.

**Non-Goals:**

- Build the random stacked deck interaction.
- Implement duplicate or near-duplicate detection.
- Add bulk duplicate review UI.
- Add third-party photo processing dependencies.
- Persist full-size photos outside the Photos library.

## Decisions

### Decision: Use Native PhotoKit Services

Use Photos framework APIs directly through a small service abstraction, for example:

- `PhotoLibraryAuthorizationStatus`
- `PhotoLibraryAsset`
- `PhotoLibraryService`
- `PhotoLibraryError`
- `PhotoLibraryViewModel`

`PhotoLibraryService` should own PhotoKit calls such as `PHPhotoLibrary.authorizationStatus(for:)`, `PHPhotoLibrary.requestAuthorization(for:)`, `PHAsset.fetchAssets`, `PHImageManager.requestImage`, and `PHPhotoLibrary.performChanges`.

Alternative considered: add a third-party photo wrapper. This is unnecessary for the foundation layer because native PhotoKit directly supports the needed authorization, fetch, thumbnail, and deletion behavior.

### Decision: Keep SwiftUI Free of PhotoKit Side Effects

SwiftUI views should call view model intents such as `requestAccess()`, `reloadAssets()`, and `delete(asset:)`. Views should render states like `needsPermission`, `limited`, `loading`, `loaded`, `empty`, and `error`.

The view model translates service results into UI state. This keeps permission flows and deletion behavior testable without rendering SwiftUI.

### Decision: Represent Assets by Identifier and Lightweight Metadata

Use PhotoKit asset identifiers and lightweight metadata in app state instead of storing `PHAsset` directly throughout the UI. A wrapper such as `PhotoAsset` can contain:

- `id`
- `creationDate`
- `pixelWidth`
- `pixelHeight`
- `mediaSubtype` or a small capability flag if needed later

When PhotoKit APIs require `PHAsset`, resolve it within the service by local identifier or keep `PHAsset` contained at the service boundary.

Alternative considered: pass `PHAsset` through every view. That couples the UI to PhotoKit and makes preview/testing harder.

### Decision: Delete Only After Photos Reports Success

Deletion should call `PHPhotoLibrary.performChanges` with `PHAssetChangeRequest.deleteAssets`. The service returns success or a typed error. The view model removes the asset from visible state only after success.

If the system confirmation is cancelled or the change request fails, the current asset remains visible and the view model exposes a recoverable error or cancellation state.

### Decision: Treat Limited Access as a Valid Loaded State

Limited access is not an error. The app should fetch and display only the assets available to the app and expose a way for later UI to ask the user to manage limited selection.

If accessible photos are zero or fewer than a later feature requires, the foundation should report the accessible count accurately rather than assuming the full library count.

## Risks / Trade-offs

- [Risk] Photos permission can change outside the app -> Mitigation: refresh authorization and assets when the app becomes active and when Photos library change notifications arrive.
- [Risk] Deletion cancellation may be hard to distinguish from other failures in some API paths -> Mitigation: keep the asset visible for every non-success result and surface a generic recoverable message when cancellation cannot be identified.
- [Risk] iCloud-backed assets may load slowly or require network access -> Mitigation: default thumbnails to small target sizes and expose loading/error states.
- [Risk] Limited access can make later random selection return fewer than 10 photos -> Mitigation: foundation returns the accessible asset count and leaves feature-specific fallback behavior to later changes.
- [Risk] Generated Info.plist keys can be easy to miss in project settings -> Mitigation: include explicit implementation and validation tasks for privacy usage descriptions.

## Migration Plan

1. Add Info.plist privacy usage description build settings for photo library access.
2. Add PhotoKit service and model types.
3. Add view model state that can request permission and load accessible assets.
4. Replace the default `ContentView` placeholder with a small foundation entry UI.
5. Validate permission, limited access, asset loading, thumbnail loading, deletion success, cancellation, and failure paths.

Rollback is straightforward because the app currently has no production photo features. Remove the new service/view model/UI files and revert `ContentView` and project build setting changes if needed.

## Open Questions

- Should the first implementation include a visible "manage limited access" action, or only expose the state for a later UI change?
- Should the initial foundation UI include a manual delete test action, or should deletion be implemented in the service and exercised later through the random deck?
