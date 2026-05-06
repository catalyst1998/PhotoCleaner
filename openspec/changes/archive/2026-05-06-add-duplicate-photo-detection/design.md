## Overview

Duplicate detection will be implemented as a conservative local workflow over user-accessible `PhotoLibraryAsset` values. The first version should prefer precision over recall: it is acceptable to miss some duplicates, but it should avoid grouping unrelated photos.

The workflow has four stages:

1. Fetch accessible photo assets through the existing photo library foundation.
2. Build inexpensive candidate buckets using metadata such as pixel dimensions and creation proximity where available.
3. Load bounded thumbnails only for candidate buckets and compute lightweight fingerprints.
4. Present duplicate groups for explicit user review before any deletion request.

## Detection Strategy

The first implementation should avoid full-size image loading by default. It should use thumbnail-sized images and keep all analysis transient in memory.

Suggested first-pass grouping:

- Filter candidates by near-matching pixel width and height.
- Filter candidates by media subtype.
- When both assets have creation dates, require the dates to be within a conservative time window.
- For buckets with more than one asset, request thumbnails at a stable analysis size.
- Compute a lightweight perceptual fingerprint from downsampled grayscale pixels.
- Group assets whose fingerprints are identical or within a strict distance threshold.

The app should not depend on private Photos framework fields for original file size. If a future change needs file-byte-size matching, it should add a public `PHAssetResource`-based design with performance and iCloud-download behavior called out explicitly.

If the threshold produces uncertain results, the app should omit the group rather than show a risky duplicate suggestion.

## UX

The duplicate screen should expose clear states:

- Permission needed or denied.
- Scanning in progress.
- No duplicate groups found.
- Duplicate groups found.
- Deletion in progress.
- Recoverable errors.

Each duplicate group should show all candidates with stable thumbnail cells that handle portrait and landscape photos consistently. The UI should make the current keep/delete selection explicit before a batch deletion request. A safe default is to keep one item selected and mark the rest as delete candidates, but the user must be able to change the selection before confirming.

## Deletion Semantics

Deletion must use Photos framework deletion behavior through the existing service layer. The app must request deletion only after an explicit user action and must rely on the iOS system confirmation mechanism.

When a batch deletion succeeds, deleted assets should be removed from duplicate groups. When the user cancels or deletion fails, the affected assets should remain visible and selected state should be preserved where possible.

## Permission and Library Changes

The workflow must respect limited library access. Duplicate groups only represent duplicates inside the current accessible asset set, not necessarily the user's entire system library.

If authorization changes or Photos reports library changes, the duplicate scan state should be invalidated or refreshed before the user continues acting on stale groups.

## Testing

Detection should be tested separately from SwiftUI using deterministic fake assets and fake thumbnails. Tests should cover exact duplicates, non-duplicates, strict near-duplicate grouping, empty libraries, limited accessible sets, deletion success, deletion cancellation, deletion failure, and library-change invalidation.
