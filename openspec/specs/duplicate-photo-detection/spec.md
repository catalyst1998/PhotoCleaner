# duplicate-photo-detection Specification

## Purpose
TBD - created by archiving change add-duplicate-photo-detection. Update Purpose after archive.
## Requirements
### Requirement: Scan accessible photos for duplicate candidates

The app SHALL scan only user-accessible photo assets for conservative duplicate or near-duplicate candidates.

#### Scenario: Authorized library scan starts
- **WHEN** the app has authorized or limited photo library access and the user starts duplicate detection
- **THEN** the app scans the currently accessible photo assets

#### Scenario: Permission does not allow scanning
- **WHEN** the app has denied, restricted, or not determined photo library access
- **THEN** the app does not scan photos and shows the relevant permission state

#### Scenario: Empty accessible library
- **WHEN** the accessible photo library contains no photo assets
- **THEN** the app shows an empty duplicate scan state without treating it as an error

#### Scenario: Limited access scan
- **WHEN** the user has limited photo library access
- **THEN** duplicate results are based only on the user's accessible limited selection

### Requirement: Group exact or near-exact duplicate photos conservatively

The app SHALL group photos only when available metadata and lightweight image analysis indicate exact or near-exact duplicates with a conservative threshold.

#### Scenario: Exact duplicate candidates are found
- **WHEN** multiple accessible assets have near-matching pixel dimensions, compatible media subtype, compatible creation time when available, and matching image fingerprints
- **THEN** the app presents them as one duplicate group

#### Scenario: Near-exact duplicate candidates are found
- **WHEN** multiple accessible assets have near-matching pixel dimensions, compatible media subtype, compatible creation time when available, and image fingerprints within the strict near-duplicate threshold
- **THEN** the app presents them as one duplicate group

#### Scenario: Photos were created far apart
- **WHEN** two assets both have creation dates and the dates are outside the duplicate time tolerance
- **THEN** the app does not group them as duplicates

#### Scenario: Photos have different pixel sizes
- **WHEN** two assets differ beyond the duplicate pixel dimension tolerance
- **THEN** the app does not group them as duplicates

#### Scenario: Photos are visually different
- **WHEN** assets do not meet the duplicate metadata and fingerprint threshold
- **THEN** the app does not group them as duplicates

#### Scenario: No duplicate groups are found
- **WHEN** scanning completes without duplicate groups
- **THEN** the app shows a no-duplicates-found state

### Requirement: Present duplicate groups for review

The app SHALL present detected duplicate groups so the user can inspect candidates and choose which assets to keep or delete.

#### Scenario: Duplicate groups are available
- **WHEN** duplicate detection finds one or more groups
- **THEN** the app shows each group with stable thumbnails for all candidate assets

#### Scenario: Candidate aspect ratios differ
- **WHEN** duplicate candidates include portrait and landscape photos
- **THEN** the app renders thumbnails in stable cells that do not overlap or resize the surrounding UI unexpectedly

#### Scenario: User changes keep selection
- **WHEN** the user selects a different asset to keep within a duplicate group
- **THEN** the app updates the group's delete candidates without deleting anything

#### Scenario: User clears keep selection
- **WHEN** the user removes the keep selection from a duplicate group
- **THEN** the app allows every asset in that group to be selected for deletion without deleting anything

#### Scenario: User deselects a delete candidate
- **WHEN** the user removes an asset from the delete selection
- **THEN** the app excludes that asset from the next batch deletion request

#### Scenario: User taps a candidate thumbnail
- **WHEN** the user taps a duplicate candidate thumbnail
- **THEN** the app toggles whether that asset is selected for deletion without deleting anything

#### Scenario: User selects all candidates in a group
- **WHEN** the user selects all candidates in one duplicate group for deletion
- **THEN** every asset in that group becomes selected for deletion without deleting anything

#### Scenario: User clears all delete selections in a group
- **WHEN** the user clears all delete selections in one duplicate group
- **THEN** no asset in that group is selected for deletion without deleting anything
- **AND** no asset in that group is marked as the keep selection

#### Scenario: User selects all candidates globally
- **WHEN** the user selects all duplicate candidates for deletion
- **THEN** every asset in every duplicate group becomes selected for deletion without deleting anything

#### Scenario: User clears all delete selections globally
- **WHEN** the user clears all duplicate delete selections
- **THEN** no asset in any duplicate group is selected for deletion without deleting anything
- **AND** no asset in any duplicate group is marked as the keep selection

### Requirement: Delete selected duplicate candidates safely

The app SHALL delete duplicate candidates only after explicit user action and Photos framework system confirmation.

#### Scenario: User requests duplicate deletion
- **WHEN** the user explicitly requests deletion for selected duplicate candidates
- **THEN** the app requests deletion through Photos framework deletion behavior

#### Scenario: User requests group deletion
- **WHEN** the user explicitly requests deletion for selected candidates in one duplicate group
- **THEN** the app requests deletion only for that group's selected candidates through one Photos framework deletion operation

#### Scenario: Batch deletion succeeds
- **WHEN** Photos reports the selected duplicate candidates were deleted successfully
- **THEN** the app removes those assets from visible duplicate groups
- **AND** the app keeps the remaining duplicate review position visible without forcing a full rescan

#### Scenario: User cancels batch deletion
- **WHEN** the user cancels the iOS system deletion confirmation
- **THEN** the app keeps selected assets visible and does not mark them as deleted

#### Scenario: Batch deletion fails
- **WHEN** Photos reports deletion failure
- **THEN** the app keeps selected assets visible and shows a recoverable deletion error

#### Scenario: No delete candidates selected
- **WHEN** no duplicate candidates are selected for deletion
- **THEN** the app does not request Photos deletion and keeps the current review state visible

### Requirement: Handle duplicate scan invalidation

The app SHALL avoid acting on stale duplicate groups when photo permissions or library contents change.

#### Scenario: Library changes during duplicate review
- **WHEN** the Photos framework reports a library change affecting scanned assets
- **THEN** the app invalidates or refreshes duplicate groups before allowing further deletion actions

#### Scenario: Permission changes during duplicate review
- **WHEN** photo library permission changes during duplicate review
- **THEN** the app refreshes authorization and shows the appropriate permission or scan state before allowing further duplicate actions

#### Scenario: Asset becomes inaccessible before deletion
- **WHEN** a selected duplicate candidate is no longer accessible before deletion
- **THEN** the app excludes or refreshes that asset and reports a recoverable state instead of treating it as deleted

