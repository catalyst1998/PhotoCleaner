## Why

PhotoCleaner already supports photo library access and a random review deck, but users also need a focused way to find clusters of duplicate or near-duplicate photos before deleting them. Duplicate detection should help users reduce clutter while staying conservative enough to avoid false-positive deletion suggestions.

## What Changes

- Add duplicate photo detection for user-accessible photo assets.
- Group exact or near-exact duplicate candidates using lightweight metadata and image fingerprints.
- Present duplicate groups so users can inspect each candidate and choose which photos to keep or delete.
- Provide a safe batch deletion flow for selected duplicate candidates.
- Use the existing Photos deletion foundation so iOS system confirmation is preserved.
- Handle authorized, limited, denied, restricted, empty library, no duplicates, permission changes, library changes, deletion cancellation, and deletion failure.

### Scope

- Duplicate candidate discovery from already accessible photo assets.
- Conservative exact and near-exact grouping based on metadata plus lightweight thumbnail/image analysis.
- Duplicate group state, selection state, and SwiftUI review UI.
- Batch deletion request integration with the existing photo library service.
- Minimal empty, scanning, no-duplicates, error, permission, and completion states.

### Non-goals

- No aggressive semantic similarity matching such as "same subject but different moment".
- No cloud sync or server-side analysis.
- No permanent storage of full-size photos or image fingerprints.
- No automatic deletion.
- No ranking based on aesthetics, faces, screenshots, or personal content quality.

### Risks

- Large photo libraries can make scanning slow if image requests are not bounded or incremental.
- Limited access may prevent complete duplicate discovery across the full system library.
- Near-duplicate matching can produce false positives if thresholds are too loose.
- Batch deletion must not remove items from visible state unless Photos reports success.
- Library changes during scanning or review can make candidate assets stale.

### Open Questions

- Should the first version include only exact duplicates, or include very conservative near-exact matches?
- Should the app recommend a default keep photo in each group, or require the user to choose manually?
- Should scanning start automatically after authorization, or only after an explicit user action?

## Capabilities

### New Capabilities

- `duplicate-photo-detection`: Conservative duplicate grouping, duplicate review UI, per-group keep/delete selection, safe batch deletion, and edge-state handling.

### Modified Capabilities

- None.

## Impact

- Affected code: photo library service extensions or helpers, duplicate detection engine, duplicate review view model/state, SwiftUI duplicate review UI, and tests.
- Existing specs used: `photo-library-foundation` for authorization, accessible asset fetching, thumbnail loading, deletion, and library refresh semantics.
- APIs: Photos framework remains accessed through the existing service layer.
- Dependencies: No third-party dependencies unless a future proposal justifies one.
- Systems: iOS photo library permission, limited access, and system deletion confirmation.
