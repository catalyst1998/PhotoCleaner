## Why

PhotoCleaner now has a working photo library foundation, but users still need a fast cleanup workflow. A random photo review deck turns the foundation into the app's first focused cleanup experience: review a small batch, move through photos with simple gestures, and delete only after explicit user confirmation.

## What Changes

- Add a random photo review deck that selects up to 10 photos from the user's accessible photo library.
- Display the selected photos as a stacked card deck rather than a full thumbnail grid.
- Allow horizontal swipe gestures to move through the selected batch.
- Allow upward swipe gestures to request deletion of the current photo.
- Use the existing Photos deletion foundation so iOS system confirmation is preserved.
- Remove a card from the deck only after Photos reports deletion success.
- Keep the current card visible when deletion is cancelled or fails.
- Handle authorized, limited, denied, restricted, insufficient photos, empty accessible library, permission changes, and library changes.

### Scope

- Random batch selection from already accessible photo assets.
- Deck state and SwiftUI card interaction.
- Full-card photo loading or high-quality preview loading suitable for review.
- Deletion request integration with the existing photo library service.
- Minimal empty, complete, error, and permission states for the deck workflow.

### Non-goals

- No duplicate or near-duplicate detection in this change.
- No batch deletion workflow.
- No machine learning or ranking of photos.
- No permanent cache of selected photos.
- No advanced onboarding or marketing screen.

### Risks

- Random selection from a very large library must stay responsive.
- Limited access may produce fewer than 10 available photos.
- Gesture conflicts can make horizontal navigation and upward deletion feel unreliable if thresholds are unclear.
- Deletion cancellation or failure must not accidentally advance or remove a card.
- Photo library changes during a review session can make a selected asset unavailable.

### Open Questions

- Should the deck replenish deleted cards to keep 10 active photos, or should the original selected batch shrink as photos are deleted?
- Should horizontal swipes wrap around the batch or stop at the first/last card?
- Should the deck show a small counter such as `3/10` while reviewing?

## Capabilities

### New Capabilities

- `random-photo-review-deck`: Random batch selection, stacked card deck presentation, horizontal navigation, upward delete gesture, deletion state handling, and completion/edge states for photo review.

### Modified Capabilities

- None.

## Impact

- Affected code: SwiftUI content flow, new deck view model/state types, random selection helper, deck card views, gesture handling, and tests.
- Existing specs used: `photo-library-foundation` for authorization, accessible asset fetching, thumbnail/image loading, deletion, and library refresh semantics.
- APIs: Photos framework remains accessed through the existing service layer.
- Dependencies: No third-party dependencies.
- Systems: iOS photo library permission, limited access, and system deletion confirmation.
