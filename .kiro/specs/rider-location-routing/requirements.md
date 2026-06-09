# Requirements Document

## Introduction

This document defines the requirements for the **Rider Location & OSRM Routing** feature of the Local Store Delivery System. When a rider accepts a delivery assignment, they need to see both the shop (pickup point) and the customer's address (drop-off point) on a map, along with a turn-by-turn route between the two. Routing and navigation are powered by OSRM (Open Source Routing Machine).

The feature spans three layers of the system:

- **Rider App** (`rider_app/`) — Flutter mobile app that displays the map, markers, and route polyline
- **Backend** (`backend/`) — Node.js/Express API that proxies OSRM route requests and enriches order data with shop coordinates
- **Database** — Supabase/Postgres, where shop coordinates already exist in the `shops.coordinates` column and customer delivery addresses are stored in `orders.delivery_address`

Out of scope for this spec: customer-facing live tracking and seller-facing map views.

---

## Glossary

- **Rider_App**: The Flutter mobile application used by delivery riders (`rider_app/`).
- **Map_Screen**: A new Flutter screen in the Rider_App that displays the interactive map with pickup and drop-off markers and the route polyline.
- **Pickup_Marker**: A map pin representing the shop's GPS location (the order pickup point).
- **Dropoff_Marker**: A map pin representing the customer's delivery GPS location (the order drop-off point).
- **Route_Polyline**: The visual line drawn on the map connecting the Pickup_Marker to the Dropoff_Marker, derived from the OSRM route response.
- **OSRM**: Open Source Routing Machine — the open-source routing engine used to compute road-network routes between two coordinates.
- **OSRM_Service**: The backend component (route in `backend/routes/`) that proxies requests to the OSRM HTTP API and returns a route response to the Rider_App.
- **OSRM_Route_Response**: The JSON object returned by OSRM containing `routes[0].geometry` (encoded polyline or GeoJSON) and `routes[0].legs[0]` with `distance` (metres) and `duration` (seconds).
- **Coordinates**: A string in the format `"latitude,longitude"` (e.g., `"12.9716,77.5946"`) used throughout the system to store GPS positions.
- **Shop_Coordinates**: The `coordinates` field on the `shops` table in Supabase, already populated during seller registration.
- **Delivery_Coordinates**: The GPS coordinates of the customer's delivery address, derived by geocoding the `delivery_address` text field on the `orders` table via the Nominatim API.
- **Nominatim**: The OpenStreetMap geocoding API (`https://nominatim.openstreetmap.org/search`) used to convert a free-text delivery address into a `latitude,longitude` coordinate pair.
- **Geocoding_Cache**: An in-memory or persistent store that maps a delivery address string to its resolved `Delivery_Coordinates`, used to avoid redundant Nominatim API calls for the same address.
- **Backend**: The Node.js/Express API server located in `backend/`.
- **Assignment_Repository**: The Flutter data layer class (`assignment_repository.dart`) responsible for fetching and updating delivery assignments.
- **Active_Assignment**: A delivery assignment with status `ACCEPTED`, `PICKED`, or `IN_TRANSIT` that the rider is currently working on.
- **Location_Tracker_Service**: The existing Flutter service (`location_tracker_service.dart`) that periodically sends the rider's GPS position to the Backend.
- **Geolocator**: The `geolocator` Flutter package (already a dependency) used to obtain the device's current GPS position.
- **flutter_map**: The Flutter mapping package used to render the interactive map widget with OpenStreetMap tiles.
- **polyline_codec**: A Flutter/Dart package used to decode the OSRM-encoded polyline string into a list of `LatLng` points for rendering.

---

## Requirements

---

### Requirement 1: Display Shop and Customer Locations on Map

**User Story:** As a rider, I want to see both the shop (pickup) and the customer (drop-off) locations on a map when I have an active delivery, so that I know exactly where to go.

#### Acceptance Criteria

1. WHEN a rider has an Active_Assignment, THE Rider_App SHALL display a "View Map" button or navigation entry point on the active delivery card in the home screen.
2. WHEN the rider taps "View Map", THE Map_Screen SHALL open and display an interactive map centred to show both the Pickup_Marker and the Dropoff_Marker within the visible viewport.
3. THE Map_Screen SHALL render a Pickup_Marker at the Shop_Coordinates of the order's associated shop.
4. THE Map_Screen SHALL render a Dropoff_Marker at the Delivery_Coordinates of the order's delivery address.
5. THE Pickup_Marker SHALL be visually distinct from the Dropoff_Marker (different icon or colour) so the rider can distinguish pickup from drop-off at a glance.
6. THE Map_Screen SHALL display a label or bottom sheet showing the shop name alongside the Pickup_Marker and the delivery address alongside the Dropoff_Marker.
7. IF Shop_Coordinates are not available for an order, THEN THE Rider_App SHALL display an error message "Shop location is not available for this order" and SHALL NOT open the Map_Screen.
8. IF Delivery_Coordinates are not available for an order, THEN THE Rider_App SHALL display an error message "Customer delivery location is not available for this order" and SHALL NOT open the Map_Screen.

---

### Requirement 2: Fetch Route from OSRM via Backend

**User Story:** As a rider, I want the app to calculate and display the road-network route between the shop and the customer, so that I can follow an accurate path rather than a straight line.

#### Acceptance Criteria

1. WHEN the Map_Screen opens with valid Shop_Coordinates and Delivery_Coordinates, THE Rider_App SHALL request a route from the OSRM_Service by calling `GET /api/routing/route?origin=<lat,lng>&destination=<lat,lng>`.
2. THE OSRM_Service SHALL forward the request to the OSRM HTTP API using the `/route/v1/driving/{lon1},{lat1};{lon2},{lat2}` endpoint format with `overview=full&geometries=polyline` query parameters.
3. WHEN the OSRM HTTP API returns a successful response, THE OSRM_Service SHALL return to the Rider_App a JSON object containing: `distance` (metres, numeric), `duration` (seconds, numeric), and `polyline` (encoded polyline string).
4. WHEN the Rider_App receives the route response, THE Map_Screen SHALL decode the `polyline` field and render the Route_Polyline on the map connecting the Pickup_Marker to the Dropoff_Marker.
5. THE Map_Screen SHALL display the total route `distance` in kilometres (rounded to one decimal place) and the estimated `duration` in minutes (rounded up to the nearest whole minute) in a summary panel visible without scrolling.
6. IF the OSRM HTTP API returns an error or is unreachable, THEN THE OSRM_Service SHALL return HTTP 502 with the error message "Routing service unavailable. Please try again."
7. IF the OSRM_Service returns an error, THEN THE Rider_App SHALL display the error message to the rider and SHALL render the map with only the Pickup_Marker and Dropoff_Marker (no Route_Polyline).
8. THE OSRM_Service SHALL be protected by the `requireAuth` middleware so that only authenticated riders can request routes.

---

### Requirement 3: Enrich Order Data with Shop and Delivery Coordinates

**User Story:** As a rider, I want the order data I receive to include the GPS coordinates of both the shop and the delivery address, so that the app can display them on the map without additional lookups.

#### Acceptance Criteria

1. WHEN the Backend returns the list of delivery assignments to the Rider_App via `GET /api/orders`, THE Backend SHALL include `shopCoordinates` (the `coordinates` field from the `shops` table for the order's shop) in each order object.
2. WHEN the Backend returns the list of delivery assignments to the Rider_App via `GET /api/orders`, THE Backend SHALL include `deliveryCoordinates` (the GPS coordinates resolved by geocoding the order's `delivery_address` text field) in each order object.
3. THE Backend SHALL parse `shopCoordinates` and `deliveryCoordinates` as strings in `"latitude,longitude"` format before including them in the response.
4. IF a shop has no `coordinates` value in the database, THEN THE Backend SHALL include `shopCoordinates: null` in the order response.
5. IF an order's `delivery_address` cannot be geocoded to coordinates, THEN THE Backend SHALL include `deliveryCoordinates: null` in the order response.

---

### Requirement 3a: Geocode Delivery Address via Nominatim

**User Story:** As a system, I need to convert the free-text delivery address stored on an order into GPS coordinates, so that the rider app can display the drop-off location on the map.

#### Acceptance Criteria

1. WHEN the Backend needs `deliveryCoordinates` for an order, THE Backend SHALL call the Nominatim API at `https://nominatim.openstreetmap.org/search` with the order's `delivery_address` text as the `q` parameter and `format=json&limit=1` to retrieve a coordinate pair.
2. WHEN Nominatim returns one or more results, THE Backend SHALL use the `lat` and `lon` fields from the first result and format them as a `"latitude,longitude"` string for `deliveryCoordinates`.
3. THE Backend SHALL include a `User-Agent` HTTP header identifying the application when calling the Nominatim API, as required by the Nominatim usage policy.
4. WHEN the Backend has successfully geocoded a `delivery_address`, THE Backend SHALL cache the resulting `"latitude,longitude"` string in the Geocoding_Cache keyed by the exact `delivery_address` string, so that subsequent requests for the same address do not trigger a new Nominatim API call.
5. WHEN the Backend needs `deliveryCoordinates` for an address that is already present in the Geocoding_Cache, THE Backend SHALL return the cached value without calling the Nominatim API.
6. IF the Nominatim API returns an empty result array for a given address, THEN THE Backend SHALL treat `deliveryCoordinates` as unresolvable and return `deliveryCoordinates: null` for that order.
7. IF the Nominatim API call fails due to a network error or returns a non-200 HTTP status, THEN THE Backend SHALL log the error and return `deliveryCoordinates: null` for that order without propagating the error to the client.

---

### Requirement 4: Rider's Live Location Displayed on Map

**User Story:** As a rider, I want to see my own current position on the map alongside the route, so that I can orient myself and track my progress toward the pickup and drop-off points.

#### Acceptance Criteria

1. WHILE the Map_Screen is open, THE Map_Screen SHALL display the rider's current GPS position as a distinct "You are here" marker on the map.
2. WHILE the Map_Screen is open, THE Location_Tracker_Service SHALL continue sending the rider's GPS position to the Backend at its existing 30-second interval (no change to the tracking interval).
3. WHEN the rider's GPS position changes by more than 10 metres, THE Map_Screen SHALL update the "You are here" marker position without requiring a manual refresh.
4. IF location permission is not granted when the Map_Screen opens, THEN THE Rider_App SHALL prompt the rider to grant location permission using the Geolocator permission request flow.
5. IF the rider denies location permission, THEN THE Map_Screen SHALL display the map with the Pickup_Marker and Dropoff_Marker only, without the "You are here" marker, and SHALL display the message "Enable location permission to see your position on the map."

---

### Requirement 5: Backend Routing Endpoint

**User Story:** As a system, I need a dedicated backend routing endpoint that proxies OSRM requests to a self-hosted OSRM instance, so that the OSRM server URL and configuration are not exposed to the mobile client.

#### Acceptance Criteria

1. THE Backend SHALL expose a `GET /api/routing/route` endpoint accepting `origin` and `destination` query parameters, each in `"latitude,longitude"` format.
2. IF the `origin` or `destination` query parameter is missing, THEN THE Backend SHALL return HTTP 400 with the error message "Both origin and destination coordinates are required."
3. IF the `origin` or `destination` query parameter does not match the pattern `<decimal>,<decimal>`, THEN THE Backend SHALL return HTTP 400 with the error message "Invalid coordinate format. Expected: latitude,longitude."
4. THE Backend SHALL convert the `"latitude,longitude"` format to the `"longitude,latitude"` order required by the OSRM API before forwarding the request.
5. WHEN the OSRM API returns a valid route, THE Backend SHALL extract and return only `distance`, `duration`, and `polyline` fields, discarding raw OSRM response fields not needed by the client.
6. THE Backend SHALL read the OSRM base URL from the environment variable `OSRM_BASE_URL` and SHALL forward routing requests to the self-hosted OSRM instance at that URL, so that the OSRM server can be changed without code modifications.
7. THE `GET /api/routing/route` endpoint SHALL be protected by the `requireAuth` middleware.

---

### Requirement 6: Map Tile Rendering with OpenStreetMap

**User Story:** As a rider, I want the map to load and display correctly using free, open-source map tiles, so that the app does not incur costs from commercial map providers.

#### Acceptance Criteria

1. THE Map_Screen SHALL render map tiles using the OpenStreetMap tile server (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`) via the `flutter_map` package.
2. THE Map_Screen SHALL display an OpenStreetMap attribution notice as required by the OSM tile usage policy.
3. WHEN the device has no internet connection, THE Map_Screen SHALL display a message "Map tiles unavailable offline. Route information is still shown below." and SHALL still display the distance and duration summary if a route was previously loaded.
4. THE Map_Screen SHALL support pinch-to-zoom and drag-to-pan gestures for map navigation.
5. THE Map_Screen SHALL set the initial zoom level to fit both the Pickup_Marker and the Dropoff_Marker within the visible viewport with at least 10% padding on each edge.
