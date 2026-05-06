## 1. Project Configuration

- [x] 1.1 Add required photo library privacy usage descriptions to the generated Info.plist build settings.
- [x] 1.2 Confirm the app target can import and use the Photos framework without adding third-party dependencies.

## 2. Photo Library Models and Service

- [x] 2.1 Add photo authorization status and error models covering authorized, limited, denied, restricted, notDetermined, cancellation, fetch failure, thumbnail failure, and deletion failure.
- [x] 2.2 Add a lightweight photo asset model based on Photos local identifiers and metadata.
- [x] 2.3 Implement a PhotoKit-backed service for reading current authorization status and requesting authorization.
- [x] 2.4 Implement user-accessible photo asset fetching for authorized and limited access states.
- [x] 2.5 Implement thumbnail loading for accessible assets using Photos framework image request APIs.
- [x] 2.6 Implement deletion requests through `PHPhotoLibrary.performChanges` and keep non-success results non-destructive.
- [x] 2.7 Implement library change observation or foreground refresh so authorization and asset state can be updated after external changes.

## 3. State Management and UI

- [x] 3.1 Add a photo library view model that translates service results into permission, loading, loaded, empty, limited, denied, restricted, and error states.
- [x] 3.2 Replace the default placeholder `ContentView` with a minimal usable foundation UI for requesting access and displaying accessible photo thumbnails.
- [x] 3.3 Ensure UI deletion flows remove assets from visible state only after the Photos deletion request succeeds.
- [x] 3.4 Show recoverable UI states for denied permission, restricted permission, limited access, empty accessible library, thumbnail failure, deletion cancellation, and deletion failure.

## 4. Tests

- [x] 4.1 Add unit tests for authorization state mapping.
- [x] 4.2 Add unit tests for view model transitions after access grant, denial, limited access, empty fetch, fetch failure, thumbnail failure, deletion success, deletion cancellation, and deletion failure.
- [x] 4.3 Add service-boundary tests using mocks or fakes so core state behavior does not require SwiftUI rendering or a real photo library.

## 5. Validation

- [x] 5.1 Run an iOS simulator build for the PhotoCleaner target.
- [x] 5.2 Manually validate first-run authorization request, full access, denied access, and limited access flows.
- [x] 5.3 Manually validate accessible asset fetching and thumbnail rendering with zero photos, fewer photos, and multiple photos when possible.
- [x] 5.4 Manually validate deletion success, system confirmation cancellation, and deletion failure behavior when possible.
- [x] 5.5 Run `openspec validate add-photo-library-foundation --strict` and resolve any proposal/spec/task issues.
