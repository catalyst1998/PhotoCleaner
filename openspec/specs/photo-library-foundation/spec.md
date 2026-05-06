# photo-library-foundation Specification

## Purpose
TBD - created by archiving change add-photo-library-foundation. Update Purpose after archive.
## Requirements
### Requirement: Photo library authorization status

The app SHALL represent the current photo library authorization status before attempting to read or delete photo assets.

#### Scenario: Status is not determined
- **WHEN** the Photos framework reports `notDetermined`
- **THEN** the app represents the state as needing an authorization request

#### Scenario: Status is authorized
- **WHEN** the Photos framework reports full photo library authorization
- **THEN** the app represents the state as authorized and allows loading user-accessible photo assets

#### Scenario: Status is limited
- **WHEN** the Photos framework reports limited photo library authorization
- **THEN** the app represents the state as limited and allows loading only user-accessible photo assets

#### Scenario: Status is denied
- **WHEN** the Photos framework reports denied authorization
- **THEN** the app represents the state as denied and does not attempt to fetch photo assets

#### Scenario: Status is restricted
- **WHEN** the Photos framework reports restricted authorization
- **THEN** the app represents the state as restricted and does not attempt to fetch photo assets

### Requirement: Request photo library authorization

The app SHALL request photo library authorization through the Photos framework before loading user photos when authorization has not been determined.

#### Scenario: User grants access
- **WHEN** the user grants photo library access from the system authorization prompt
- **THEN** the app updates authorization state and may load user-accessible photo assets

#### Scenario: User denies access
- **WHEN** the user denies photo library access from the system authorization prompt
- **THEN** the app updates authorization state to denied and does not load photo assets

#### Scenario: User grants limited access
- **WHEN** the user grants limited photo library access from the system authorization prompt
- **THEN** the app updates authorization state to limited and loads only the selected accessible assets

### Requirement: Fetch user-accessible photo assets

The app SHALL fetch photo assets only from the library scope that the user has authorized.

#### Scenario: Full access fetch
- **WHEN** the app has full photo library authorization
- **THEN** it fetches photo assets available through the Photos framework

#### Scenario: Limited access fetch
- **WHEN** the app has limited photo library authorization
- **THEN** it fetches only assets included in the user's limited selection

#### Scenario: No accessible photos
- **WHEN** the authorized library scope contains no accessible photo assets
- **THEN** the app reports an empty asset state without treating it as an error

#### Scenario: Permission is denied during fetch
- **WHEN** the app does not have authorized or limited access
- **THEN** it does not attempt to fetch photo assets and reports the current authorization state

### Requirement: Load photo thumbnails

The app SHALL load lightweight thumbnail images for fetched photo assets using Photos framework image request APIs.

#### Scenario: Thumbnail loads successfully
- **WHEN** a thumbnail request succeeds for an accessible asset
- **THEN** the app provides the thumbnail to the UI without copying the full-size photo into persistent app storage

#### Scenario: Thumbnail load fails
- **WHEN** a thumbnail request fails for an accessible asset
- **THEN** the app reports a recoverable thumbnail loading error for that asset

#### Scenario: Asset is no longer accessible
- **WHEN** a thumbnail is requested for an asset that is no longer accessible
- **THEN** the app reports a recoverable error and refreshes asset state when appropriate

### Requirement: Delete photos through system Photos confirmation

The app SHALL request photo deletion through Photos framework change APIs so iOS can present the required system confirmation behavior.

#### Scenario: Deletion succeeds
- **WHEN** the user explicitly requests deletion for a selected asset and the Photos deletion request succeeds
- **THEN** the app removes the asset from visible app state

#### Scenario: User cancels deletion
- **WHEN** the user explicitly requests deletion but cancels the system confirmation
- **THEN** the app keeps the asset visible and does not mark it as deleted

#### Scenario: Deletion fails
- **WHEN** the Photos deletion request fails
- **THEN** the app keeps the asset visible and exposes a recoverable deletion error

#### Scenario: Delete without access
- **WHEN** the app does not have sufficient photo library access to delete an asset
- **THEN** the app does not remove the asset from visible state and reports an authorization-related error

### Requirement: Observe photo library changes

The app SHALL refresh authorization and accessible asset state when the photo library or app permission state changes.

#### Scenario: Library changes after load
- **WHEN** the Photos framework reports a library change affecting previously loaded assets
- **THEN** the app refreshes its accessible asset state

#### Scenario: App returns to foreground
- **WHEN** the app becomes active after the user may have changed Photos permissions in Settings
- **THEN** the app refreshes authorization status before relying on existing photo state

### Requirement: Configure photo privacy usage descriptions

The app SHALL include required iOS photo library privacy usage descriptions before requesting photo access or deletion.

#### Scenario: App requests photo access
- **WHEN** the app presents the system photo library authorization prompt
- **THEN** iOS has an app-provided privacy usage description explaining why PhotoCleaner needs photo access

#### Scenario: App requests photo deletion
- **WHEN** the app requests deletion through Photos framework APIs
- **THEN** iOS has the required app privacy usage configuration for the photo library operation

