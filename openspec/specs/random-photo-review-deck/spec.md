# random-photo-review-deck Specification

## Purpose
TBD - created by archiving change add-random-photo-review-deck. Update Purpose after archive.
## Requirements
### Requirement: Create random review window

The app SHALL create a random review window from user-accessible photo assets after photo library access allows asset loading.

#### Scenario: Library has at least ten accessible photos
- **WHEN** the user starts a random review session with at least 10 accessible photos
- **THEN** the app creates a deck window containing exactly 10 randomly selected assets

#### Scenario: Library has fewer than ten accessible photos
- **WHEN** the user starts a random review session with 1 to 9 accessible photos
- **THEN** the app creates a deck window containing all accessible assets in randomized order

#### Scenario: Library has no accessible photos
- **WHEN** the user starts a random review session with no accessible photo assets
- **THEN** the app shows an empty deck state without treating it as a deletion or loading failure

#### Scenario: Permission does not allow loading
- **WHEN** the app has denied, restricted, or not determined photo library access
- **THEN** the app does not create a random review batch and shows the relevant permission state

### Requirement: Present stacked photo deck

The app SHALL present the selected review window as a stacked deck with one current card and visible depth from remaining cards.

#### Scenario: Deck is ready
- **WHEN** a random review batch contains one or more assets
- **THEN** the app shows the current photo as the top card and represents remaining photos as a stack behind it

#### Scenario: Current card is portrait or landscape
- **WHEN** the current card image has any aspect ratio
- **THEN** the app renders it within a stable card frame that does not resize or overlap other UI

#### Scenario: Review progress is visible
- **WHEN** the deck is ready
- **THEN** the app shows progress for the current card within the accessible review session

### Requirement: Navigate deck with horizontal swipes

The app SHALL allow horizontal swipe gestures to navigate through the selected review session.

#### Scenario: Swipe to next photo
- **WHEN** the user swipes left on the current card and another card exists after it
- **THEN** the app advances to the next card
- **AND** when unseen accessible assets remain, the app replenishes the forward review window up to 10 cards

#### Scenario: Swipe to previous photo
- **WHEN** the user swipes right on the current card and another card exists before it
- **THEN** the app returns to the previous card

#### Scenario: Swipe past deck boundary
- **WHEN** the user swipes horizontally at the first or last card with no adjacent card in that direction
- **THEN** the app keeps the current card visible and does not wrap around

#### Scenario: Ambiguous horizontal gesture
- **WHEN** a drag gesture does not pass the horizontal navigation threshold
- **THEN** the app snaps the current card back without changing the current index

### Requirement: Delete current card with upward swipe

The app SHALL treat an upward swipe on the current card as an explicit request to delete that photo through the photo library foundation.

#### Scenario: Upward swipe requests deletion
- **WHEN** the user swipes upward on the current card past the delete threshold
- **THEN** the app requests deletion for the current asset through Photos framework deletion behavior

#### Scenario: Deletion succeeds
- **WHEN** deletion of the current card succeeds
- **THEN** the app removes that card from the deck and advances to a valid remaining card when one exists
- **AND** when unseen accessible assets remain, the app replenishes the forward review window up to 10 cards

#### Scenario: User cancels deletion
- **WHEN** the user cancels the iOS system deletion confirmation
- **THEN** the app keeps the current card visible and does not mark it as deleted

#### Scenario: Deletion fails
- **WHEN** the Photos deletion request fails
- **THEN** the app keeps the current card visible and shows a recoverable deletion error

#### Scenario: Ambiguous upward gesture
- **WHEN** a drag gesture does not pass the upward delete threshold
- **THEN** the app snaps the current card back without requesting deletion

### Requirement: Preserve rolling window semantics

The app SHALL keep the forward review window at up to 10 cards while unseen accessible photos remain.

#### Scenario: Card is kept from full window
- **WHEN** the user keeps a card from a 10-card review window and unseen accessible photos remain
- **THEN** the app advances and adds another unseen asset so the forward review window remains 10 cards

#### Scenario: Card is deleted from full window
- **WHEN** a card is deleted from a 10-card review window and unseen accessible photos remain
- **THEN** the app removes the deleted card and adds another unseen asset so the forward review window remains 10 cards

#### Scenario: No unseen replacements remain
- **WHEN** the user keeps or deletes a card and fewer than 10 current-or-future accessible assets remain
- **THEN** the app shows the remaining accessible assets without inventing replacement cards

#### Scenario: User refreshes review session
- **WHEN** the user explicitly starts or refreshes the review session
- **THEN** the app may create a new random window from currently accessible assets

### Requirement: Handle deck completion and library changes

The app SHALL handle completion and photo library changes without showing stale or inaccessible cards.

#### Scenario: Last card is deleted
- **WHEN** deletion succeeds for the last remaining card in the deck
- **THEN** the app shows a review complete state

#### Scenario: Library removes a selected asset
- **WHEN** a library change makes a selected deck asset inaccessible
- **THEN** the app removes that asset from the deck and keeps the current index valid

#### Scenario: Permission changes during review
- **WHEN** photo library permission changes during a review session
- **THEN** the app refreshes authorization and shows the appropriate permission or deck state before allowing further review actions

#### Scenario: Limited access changes during review
- **WHEN** the user's limited library selection changes during a review session
- **THEN** the app refreshes accessible assets and removes deck cards that are no longer accessible

