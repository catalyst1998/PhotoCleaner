## 1. Foundation Integration

- [x] 1.1 Confirm `photo-library-foundation` APIs expose the asset fetching, image loading, deletion, and permission states needed by the deck.
- [x] 1.2 Add any small service protocol refinements needed for larger card preview images without bypassing the foundation layer.

## 2. Deck State and Selection

- [x] 2.1 Add a random window selection helper that shuffles accessible assets and takes up to 10.
- [x] 2.2 Add deck state models covering loading, ready, empty, complete, denied, restricted, needsPermission, limited, and error states.
- [x] 2.3 Add `RandomPhotoReviewViewModel` backed by `PhotoLibraryServicing`.
- [x] 2.4 Implement rolling-window semantics so kept or deleted cards replenish up to 10 while unseen assets remain.
- [x] 2.5 Implement library/permission refresh behavior that removes inaccessible deck cards and keeps the current index valid.

## 3. Deck UI and Gestures

- [x] 3.1 Add a stable full-card photo view that renders portrait and landscape images without resizing or overlapping surrounding UI.
- [x] 3.2 Add a stacked deck view that shows the current card and visual depth from remaining cards.
- [x] 3.3 Implement horizontal drag gestures for previous/next navigation with non-wrapping boundaries.
- [x] 3.4 Implement upward drag gesture classification for deletion requests.
- [x] 3.5 Show deck progress, limited access messaging, empty state, completion state, deletion progress, cancellation, and deletion failure states.
- [x] 3.6 Make the random review deck the primary first-screen experience while preserving required permission flows.

## 4. Tests

- [x] 4.1 Add unit tests for random batch selection with zero, fewer than 10, exactly 10, and more than 10 assets.
- [x] 4.2 Add unit tests for deck navigation, non-wrapping boundaries, and current index preservation after removal.
- [x] 4.3 Add unit tests for deletion success, cancellation, failure, and last-card completion behavior.
- [x] 4.4 Add unit tests for denied, restricted, notDetermined, limited access, empty library, and library refresh states.

## 5. Validation

- [x] 5.1 Run an iOS simulator build for the PhotoCleaner target.
- [x] 5.2 Run test build or unit tests for the PhotoCleaner test target.
- [ ] 5.3 Manually validate random deck creation with at least 10 photos and with fewer than 10 accessible photos.
- [ ] 5.4 Manually validate horizontal navigation, boundary snap-back, upward delete, deletion cancellation, deletion success, and deletion failure behavior.
- [ ] 5.5 Manually validate portrait and landscape photos render in stable card frames.
- [x] 5.6 Run `openspec validate add-random-photo-review-deck --strict` and resolve any proposal/spec/task issues.
