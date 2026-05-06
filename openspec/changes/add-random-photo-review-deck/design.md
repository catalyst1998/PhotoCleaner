## Context

PhotoCleaner currently has a working photo library foundation: it can request authorization, fetch accessible photo assets, load thumbnails, delete through Photos confirmation, refresh after changes, and show a simple thumbnail grid. The next user-facing workflow should be faster than browsing a full grid: choose a small random batch and review one photo at a time.

The deck must build on `photo-library-foundation` rather than adding new direct PhotoKit calls in SwiftUI views. It should keep destructive behavior conservative and preserve iOS system deletion confirmation.

## Goals / Non-Goals

**Goals:**

- Select a random batch of up to 10 user-accessible photos.
- Present the selected batch as a stacked deck with the current photo on top.
- Support horizontal swipes to move to the previous or next card.
- Support upward swipes to request deletion of the current card.
- Remove a card only after Photos reports deletion success.
- Keep cancelled or failed deletion cards visible.
- Handle empty, insufficient, limited access, denied/restricted permission, library changes, and completion states.

**Non-Goals:**

- Detect duplicate or similar photos.
- Replenish the deck after deletion.
- Add batch deletion.
- Add ranking, scoring, or ML-based photo quality selection.
- Persist selected photos outside the Photos library.

## Decisions

### Decision: Add a Dedicated Deck View Model

Introduce a separate state container such as `RandomPhotoReviewViewModel` instead of expanding `PhotoLibraryViewModel` with deck-specific behavior.

Suggested state:

- `authorizationStatus`
- `allAccessibleAssets`
- `deckAssets`
- `currentIndex`
- `state`: `checking`, `needsPermission`, `loading`, `ready`, `empty`, `complete`, `denied`, `restricted`, `error`
- `notice`
- `isDeletingCurrentAsset`

The view model should depend on `PhotoLibraryServicing` so tests can use fakes and SwiftUI remains free of PhotoKit side effects.

Alternative considered: keep the foundation grid as the primary state owner and add deck gestures there. That would mix two different workflows and make later duplicate review harder to isolate.

### Decision: Select an Original Batch Without Replenishment

When the user starts or refreshes the review session, shuffle accessible assets and take `min(10, count)`. This becomes the original batch for the session. If the user deletes cards, the deck shrinks. It does not silently fetch replacement cards.

This matches the product requirement that the original selected photos are shown as a stack and avoids surprising the user with newly introduced photos after deletion.

Alternative considered: replenish deleted cards to keep 10 active cards. That can be useful later, but it changes the mental model from a fixed review batch to an endless review queue.

### Decision: Non-Wrapping Horizontal Navigation

Horizontal swipes move between adjacent cards and stop at the first or last card. The UI can show a counter such as `3/10` so the user understands progress.

Alternative considered: wrap around at the ends. Wrapping risks making the batch feel endless and can hide completion.

### Decision: Gesture Thresholds Are Directional

Use a single drag gesture on the top card and classify the gesture by dominant translation:

- Horizontal swipe if `abs(width)` is greater than `abs(height)` and passes a horizontal threshold.
- Upward delete if `height` is negative, its absolute value is dominant enough, and it passes an upward threshold.
- Otherwise snap the card back.

Upward delete should request deletion only for the current card and should not advance or remove the card until deletion succeeds.

### Decision: Card Images Use Stable Framing

The deck should request a larger preview image than the grid thumbnail and render it inside a stable card frame. Portrait and landscape photos should be contained or cropped consistently according to the chosen card presentation. The card frame should not resize based on image aspect ratio.

Use native SwiftUI image rendering with explicit frames and clipping. No third-party image library is needed.

### Decision: Library Changes Refresh Safely

If Photos library changes while a session is active, refresh authorization and accessible assets. If the current deck contains assets that are no longer accessible, remove those unavailable assets and preserve the current index when possible. If no cards remain, show completion or empty state depending on the reason.

## Risks / Trade-offs

- [Risk] Gesture classification feels too sensitive -> Mitigation: define thresholds and keep snap-back behavior for ambiguous drags.
- [Risk] Deletion confirmation cancellation is confused with success -> Mitigation: remove cards only after the deletion service returns success.
- [Risk] Large preview loading causes scrolling or animation jank -> Mitigation: load only visible/top cards at higher quality and keep background cards lightweight.
- [Risk] Random batch changes unexpectedly after refresh -> Mitigation: only create a new random batch from explicit start/refresh actions or permission/library refresh states.
- [Risk] Limited access provides fewer than 10 photos -> Mitigation: show the accessible count and create a smaller valid deck.

## Migration Plan

1. Add deck models/state and random selection helper.
2. Add `RandomPhotoReviewViewModel` backed by `PhotoLibraryServicing`.
3. Add stable card image view and stacked deck SwiftUI view.
4. Replace or front-load the current grid experience with the random review deck as the first screen.
5. Add tests for selection, navigation, deletion success/cancellation/failure, empty/insufficient states, and permission states.
6. Build and manually validate gestures on simulator or device.

Rollback can restore the current foundation grid `ContentView` and remove the new deck files without changing the archived `photo-library-foundation` spec.

## Open Questions

- Should the app keep a secondary grid/debug view available during early development?
- Should the top card use full containment to preserve the entire photo, or aspect-fill cropping for a more card-like experience?
