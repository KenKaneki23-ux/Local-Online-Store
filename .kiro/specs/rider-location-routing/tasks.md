# Implementation Plan: Rider Location & OSRM Routing

## Overview

Build the rider app map navigation feature end-to-end: backend geocoding service, OSRM routing endpoint, enriched order response, and a full Flutter rider app with map screen, live location tracking, and route polyline rendering.

## Tasks

- [x] 1. Backend — Geocoding Service
  - [x] 1.1 Create `backend/lib/geocodingService.js` with in-memory cache
    - Implement `geocodeAddress(address)` that calls Nominatim `/search?q=<address>&format=json&limit=1`
    - Set `User-Agent: LocalStoreDeliveryApp/1.0` header on every Nominatim request
    - Return `"lat,lng"` string on success, `null` on empty result or any error
    - Log errors without propagating them to callers
    - Cache results (including `null`) keyed by exact address string
    - _Requirements: 3a.1, 3a.2, 3a.3, 3a.6, 3a.7_

  - [ ]* 1.2 Write Jest integration test for geocodingService
    - Mock Nominatim with `nock`; verify correct URL and `User-Agent` header are used
    - Verify `null` is returned for empty Nominatim result array
    - Verify `null` is returned on network error without throwing
    - **Property 6: Geocoding cache prevents duplicate Nominatim calls**
    - **Validates: Requirements 3a.4, 3a.5**
    - _Requirements: 3a.4, 3a.5, 3a.6, 3a.7_

- [x] 2. Backend — Routing Endpoint
  - [x] 2.1 Create `backend/routes/routingRoutes.js` with `GET /api/routing/route`
    - Validate that both `origin` and `destination` query params are present; return HTTP 400 with `"Both origin and destination coordinates are required."` if missing
    - Validate each param matches `<decimal>,<decimal>` pattern; return HTTP 400 with `"Invalid coordinate format. Expected: latitude,longitude."` if malformed
    - Swap `lat,lng` → `lng,lat` before forwarding to OSRM
    - Read OSRM base URL from `process.env.OSRM_BASE_URL`
    - Call OSRM `/route/v1/driving/<lon1,lat1>;<lon2,lat2>?overview=full&geometries=polyline`
    - Return `{ distance, duration, polyline }` on success; HTTP 502 with `"Routing service unavailable. Please try again."` on OSRM error
    - Protect with `requireAuth` middleware
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 2.2, 2.3, 2.6, 2.8_

  - [ ]* 2.2 Write Jest integration tests for `GET /api/routing/route`
    - Mock OSRM with `nock`; verify 200 response with `distance`, `duration`, `polyline`
    - Verify HTTP 400 when `origin` is missing
    - Verify HTTP 400 when `destination` is missing
    - Verify HTTP 400 when coordinate format is invalid
    - Verify HTTP 401 when JWT is absent
    - Verify HTTP 502 when OSRM returns 500
    - **Property 7: Invalid coordinate format is rejected**
    - **Property 8: Missing parameters are rejected**
    - **Validates: Requirements 5.2, 5.3**
    - _Requirements: 5.1, 5.2, 5.3, 5.7, 2.6, 2.8_

- [x] 3. Backend — Register Routing Router and Add Env Var
  - Require and mount `routingRoutes` in `backend/index.js` at `/api/routing`
  - Add `OSRM_BASE_URL=http://router.project-osrm.org` to `backend/.env`
  - _Requirements: 5.6_

- [x] 4. Backend — Enrich Order Response with Coordinates
  - [x] 4.1 Modify the rider branch of `GET /api/orders` in `backend/routes/orderRoutes.js`
    - After fetching assignments, collect unique shop IDs from nested orders
    - Batch-fetch `shops` rows for those IDs to retrieve `coordinates`
    - For each order, call `geocodingService.geocodeAddress(order.delivery_address)`
    - Attach `shopCoordinates` (from shop row, or `null`) and `deliveryCoordinates` (from geocoding, or `null`) to each order object before returning
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5_

  - [ ]* 4.2 Write Jest integration test for enriched `GET /api/orders` (rider role)
    - Mock Supabase and Nominatim; verify response includes `shopCoordinates` and `deliveryCoordinates` fields
    - Verify `shopCoordinates: null` when shop has no coordinates
    - Verify `deliveryCoordinates: null` when Nominatim returns empty result
    - _Requirements: 3.1, 3.2, 3.4, 3.5_

- [x] 5. Checkpoint — Backend tests pass
  - Ensure all backend tests pass, ask the user if questions arise.

- [x] 6. Flutter Rider App — Project Structure and Core Setup
  - [x] 6.1 Create the feature-based directory structure under `lib/`
    - Create directories: `lib/core/routing/`, `lib/core/services/`, `lib/features/auth/data/`, `lib/features/auth/presentation/providers/`, `lib/features/auth/presentation/screens/`, `lib/features/assignments/data/`, `lib/features/assignments/models/`, `lib/features/assignments/presentation/providers/`, `lib/features/assignments/presentation/screens/`, `lib/features/map/data/`, `lib/features/map/models/`, `lib/features/map/presentation/providers/`, `lib/features/map/presentation/screens/`, `lib/features/map/presentation/widgets/`
    - _Requirements: 1.1_

  - [x] 6.2 Create `lib/core/api_client.dart`
    - HTTP client that injects JWT Bearer token from secure storage into every request
    - Expose `get(path, {queryParams})` and `post(path, body)` methods
    - _Requirements: 2.1, 5.7_

  - [x] 6.3 Add required Flutter dependencies to `pubspec.yaml`
    - Add `flutter_map`, `latlong2`, `geolocator`, `riverpod` (or `flutter_riverpod`), `go_router`, `polyline_codec` (or equivalent), `http`
    - Run `flutter pub get`
    - _Requirements: 6.1, 2.4, 4.1_

- [x] 7. Flutter Rider App — Auth Feature
  - [x] 7.1 Create `lib/features/auth/data/auth_repository.dart`
    - Implement login (POST `/api/auth/login`) and logout; persist JWT to secure storage
    - _Requirements: 2.8, 5.7_

  - [x] 7.2 Create `lib/features/auth/presentation/providers/auth_provider.dart`
    - Riverpod `AsyncNotifier` wrapping `AuthRepository`; expose `login`, `logout`, and `currentUser` state
    - _Requirements: 2.8_

  - [x] 7.3 Create `lib/features/auth/presentation/screens/login_screen.dart` and `splash_screen.dart`
    - Login screen with email/password fields; splash screen that checks stored JWT and redirects
    - _Requirements: 2.8_

- [x] 8. Flutter Rider App — Assignment Feature
  - [x] 8.1 Create `lib/features/assignments/models/assignment_model.dart`
    - Define `AssignmentModel` with fields: `assignmentId`, `orderId`, `status`, `deliveryAddress`, `shopName`, `shopCoordinates`, `deliveryCoordinates`, `items`, `totalAmount`
    - Implement `shopLatLng` and `deliveryLatLng` computed getters that parse `"lat,lng"` strings into `LatLng`; return `null` for null or malformed input
    - Implement `fromJson` factory constructor
    - _Requirements: 3.1, 3.2, 3.3, 1.3, 1.4_

  - [ ]* 8.2 Write property test for `AssignmentModel` coordinate parsing
    - **Property 1: Coordinate parse round-trip**
    - **Validates: Requirements 3.3, 5.1, 5.3**
    - Use `package:glados` or `package:fast_check`; generate random valid `"lat,lng"` strings; parse → format → assert equivalence within floating-point precision
    - _Requirements: 3.3_

  - [ ]* 8.3 Write unit tests for `AssignmentModel`
    - Test `shopLatLng` and `deliveryLatLng` return `null` for null input
    - Test `shopLatLng` and `deliveryLatLng` return `null` for malformed strings
    - Test `fromJson` correctly maps all fields
    - _Requirements: 3.3, 1.7, 1.8_

  - [x] 8.4 Create `lib/features/assignments/data/assignment_repository.dart`
    - Fetch delivery assignments from `GET /api/orders` using `ApiClient`
    - Parse response into `List<AssignmentModel>`
    - _Requirements: 3.1, 3.2_

  - [x] 8.5 Create `lib/features/assignments/presentation/providers/assignment_provider.dart`
    - Riverpod `AsyncNotifier` that fetches and holds the list of assignments
    - _Requirements: 1.1_

  - [x] 8.6 Create `lib/features/assignments/presentation/screens/home_screen.dart`
    - Display list of active assignments
    - Show "View Map" button on each assignment card
    - Guard: if `shopCoordinates` is null, show SnackBar "Shop location is not available for this order" and do not navigate
    - Guard: if `deliveryCoordinates` is null, show SnackBar "Customer delivery location is not available for this order" and do not navigate
    - _Requirements: 1.1, 1.7, 1.8_

- [x] 9. Flutter Rider App — Map Data Layer
  - [x] 9.1 Create `lib/features/map/models/route_result.dart`
    - Define `RouteResult` with fields: `distanceMetres`, `durationSeconds`, `encodedPolyline`
    - Implement `distanceKm` getter: `(distanceMetres / 1000)` rounded to one decimal place
    - Implement `durationMinutes` getter: `(durationSeconds / 60).ceil()`
    - Implement `decodedPolyline` getter: decode `encodedPolyline` into `List<LatLng>`
    - _Requirements: 2.3, 2.4, 2.5_

  - [ ]* 9.2 Write property tests for `RouteResult`
    - **Property 2: Route distance and duration are positive**
    - **Validates: Requirements 2.3, 2.5**
    - **Property 3: Polyline decode is non-empty for valid routes**
    - **Validates: Requirements 2.4**
    - **Property 4: Duration display rounds up**
    - **Validates: Requirements 2.5**
    - **Property 5: Distance display rounds to one decimal**
    - **Validates: Requirements 2.5**
    - Generate random positive `distanceMetres` and `durationSeconds` values; assert `distanceKm` rounds to one decimal and `durationMinutes` always uses `ceil`
    - Use known valid encoded polyline strings; assert `decodedPolyline.length >= 2`
    - _Requirements: 2.3, 2.4, 2.5_

  - [ ]* 9.3 Write unit tests for `RouteResult`
    - Test `distanceKm` rounding for boundary values (e.g. 1000m → 1.0km, 1050m → 1.1km)
    - Test `durationMinutes` ceil for exact multiples and non-multiples of 60
    - Test `decodedPolyline` returns non-empty list for a known encoded polyline
    - _Requirements: 2.4, 2.5_

  - [x] 9.4 Create `lib/features/map/data/routing_service.dart`
    - Implement `fetchRoute({required LatLng origin, required LatLng destination})` calling `GET /api/routing/route`
    - Pass `origin` and `destination` as `"lat,lng"` query params
    - Parse response JSON into `RouteResult`
    - _Requirements: 2.1, 2.3_

  - [ ]* 9.5 Write unit tests for `RoutingService`
    - Mock `ApiClient`; verify correct query params are sent
    - Verify `RouteResult` is correctly constructed from response JSON
    - _Requirements: 2.1, 2.3_

- [x] 10. Flutter Rider App — Map Presentation Layer
  - [x] 10.1 Create `lib/features/map/presentation/providers/map_provider.dart`
    - Implement `MapNotifier extends AsyncNotifier<MapState>` with `loadRoute` and `updateRiderPosition` methods
    - `MapState` holds: `route`, `riderPosition`, `isLoadingRoute`, `errorMessage`
    - _Requirements: 2.1, 2.7, 4.1, 4.3_

  - [ ]* 10.2 Write unit tests for `MapNotifier` state transitions
    - Test loading → success transition when `loadRoute` completes
    - Test loading → error transition when `RoutingService` throws
    - Test `updateRiderPosition` updates `riderPosition` in state
    - _Requirements: 2.1, 2.7, 4.3_

  - [x] 10.3 Create `lib/features/map/presentation/widgets/route_summary_panel.dart`
    - Display formatted `distanceKm` (e.g. "4.3 km") and `durationMinutes` (e.g. "13 min") from a `RouteResult`
    - Panel must be visible without scrolling
    - _Requirements: 2.5_

  - [x] 10.4 Create `lib/features/map/presentation/widgets/map_markers.dart`
    - Define `PickupMarker` and `DropoffMarker` widgets with visually distinct icons/colours
    - Define `RiderMarker` ("You are here") widget
    - _Requirements: 1.3, 1.4, 1.5, 4.1_

  - [x] 10.5 Create `lib/features/map/presentation/screens/map_screen.dart`
    - Accept `AssignmentModel` via constructor or route argument
    - On `initState`: request location permission via `Geolocator`; start `StreamSubscription` on `Geolocator.getPositionStream(distanceFilter: 10)`; call `mapProvider.loadRoute(shopLatLng, deliveryLatLng)`
    - Render `FlutterMap` with OSM tile layer (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`), marker layer (pickup, dropoff, rider), and polyline layer
    - Set initial camera bounds to fit both markers with ≥10% padding
    - Show `RouteSummaryPanel` pinned at the bottom
    - Display OSM attribution notice
    - Support pinch-to-zoom and drag-to-pan
    - If OSRM error: show error message; render map with markers only (no polyline)
    - If location permission denied: render map without rider marker; show "Enable location permission to see your position on the map."
    - If no internet (tile load failure): show "Map tiles unavailable offline. Route information is still shown below."
    - _Requirements: 1.2, 1.3, 1.4, 1.5, 1.6, 2.4, 2.5, 2.7, 4.1, 4.3, 4.4, 4.5, 6.1, 6.2, 6.3, 6.4, 6.5_

  - [ ]* 10.6 Write widget tests for `MapScreen` and `RouteSummaryPanel`
    - Test `MapScreen` renders pickup and dropoff markers when both coordinates are present
    - Test `MapScreen` does not open and shows SnackBar when `shopCoordinates` is null (tested via `HomeScreen`)
    - Test `RouteSummaryPanel` displays correctly formatted distance and duration from a `RouteResult`
    - Test `MapScreen` shows "Enable location permission" message when permission is denied
    - _Requirements: 1.3, 1.4, 1.7, 1.8, 2.5, 4.5_

- [x] 11. Flutter Rider App — Location Tracker Service and App Wiring
  - [x] 11.1 Create `lib/core/services/location_tracker_service.dart`
    - Periodically (every 30 seconds) send rider's GPS position to the backend
    - _Requirements: 4.2_

  - [x] 11.2 Create `lib/core/routing/app_router.dart`
    - Configure `GoRouter` with routes for: splash, login, home (assignments), and map screen
    - Redirect unauthenticated users to login
    - _Requirements: 1.1, 1.2_

  - [x] 11.3 Update `lib/main.dart`
    - Wire Riverpod `ProviderScope`, `GoRouter`, and `LocationTrackerService`
    - _Requirements: 4.2_

- [x] 12. Checkpoint — All tests pass
  - Ensure all backend and Flutter tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP
- Each task references specific requirements for traceability
- Checkpoints ensure incremental validation at logical boundaries
- Property tests validate universal correctness properties (Properties 1–8 from the design)
- Unit tests validate specific examples and edge cases
- The rider app is built from scratch following the same feature-based architecture as `customer_app/` and `seller_app/`
