## 1. Specification

- [x] 1.1 Review existing `photo-library-foundation` and `random-photo-review-deck` specs for integration boundaries.
- [x] 1.2 Define duplicate detection states, grouping semantics, and deletion edge cases.
- [x] 1.3 Validate this change with `openspec validate add-duplicate-photo-detection --strict`.

## 2. Duplicate Detection Domain

- [x] 2.1 Add a duplicate photo group model that identifies group id, candidate assets, keep selection, and delete selection.
- [x] 2.2 Add a duplicate detection engine that builds conservative candidate buckets from accessible assets.
- [x] 2.3 Add lightweight thumbnail fingerprinting for exact or near-exact candidate comparison.
- [x] 2.4 Ensure detection works without permanent full-size photo caching.

## 3. Duplicate Review State

- [x] 3.1 Add a duplicate review view model for permission, scanning, groups, empty, no-duplicate, deletion, and error states.
- [x] 3.2 Support refreshing scan results when photo permissions or library assets change.
- [x] 3.3 Support per-group keep/delete selection changes before deletion.
- [x] 3.4 Remove deleted assets from visible duplicate groups only after deletion succeeds.
- [x] 3.5 Preserve visible assets and recoverable error state when deletion is cancelled or fails.
- [x] 3.6 Support deleting selected candidates from a single duplicate group.
- [x] 3.7 Allow a duplicate group to have no keep selection so all assets can be selected for deletion.

## 4. SwiftUI Experience

- [x] 4.1 Add a duplicate detection entry point from the main cleanup experience.
- [x] 4.2 Add scanning, no-duplicates, permission, and error states.
- [x] 4.3 Add duplicate group UI with stable thumbnail layout for portrait and landscape photos.
- [x] 4.4 Add explicit batch delete controls showing selected delete candidates before requesting deletion.
- [x] 4.5 Keep destructive controls visually clear and avoid automatic deletion.
- [x] 4.6 Add per-group delete controls.
- [x] 4.7 Add per-group select-all-delete and select-none-delete controls.
- [x] 4.8 Add global select-all-delete and select-none-delete controls.

## 5. Tests and Validation

- [x] 5.1 Add unit tests for duplicate grouping and fingerprint threshold behavior.
- [x] 5.2 Add unit tests for view model scan, selection, deletion success, deletion cancellation, and deletion failure.
- [x] 5.3 Build the app with Xcode.
- [ ] 5.4 Manually verify with authorized and limited photo library access.
- [ ] 5.5 Manually verify empty library, no duplicates, duplicates found, deletion cancellation, and deletion failure states.
