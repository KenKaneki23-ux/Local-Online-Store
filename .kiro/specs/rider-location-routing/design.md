# Design Document — Rider Location & OSRM Routing

## Overview

This feature adds map-based navigation to the rider app. When a rider has an active delivery assignment, they can open a Map Screen that shows:

- A **Pickup Marker** at the shop's GPS coordinates
- A **Dropoff Marker** at the customer's delivery address (geocoded via Nominatim)
- A **Route Polyline** connecting the two, fetched from a self-hosted OSRM instance via a new backend endpoint
- A **"You are here" marker** tracking the rider's live GPS position

The work spans three layers:

1. **Backend** — a new `GET /api/routing/route` endpoint, enrichment of the rider's `GET /api/orders` response with `shopCoordinates` and `deliveryCoordinates`, and a Nominatim geocoding service with in-memory caching.
2. **Flutter Rider App** (`lib/`) — a new Map Screen, a routing service, and a geocoding-aware assignment model.
3. **Infrastructure** — a self-hosted OSRM instance whose URL is injected via `OSRM_BASE_URL` environment variable.

---

## Architecture

### System Context

```mermaid
graph TD
    RiderApp["Rider App (Flutter)"]
    Backend["Backend (Node.js/Express)"]
    OSRM["OSRM Server (self-hosted)"]
    Nominatim["Nominatim API (OSM)"]
    Supabase["Supabase / Postgres"]
    OSMTiles["OSM Tile Server"]

    RiderApp -- "GET /api/orders (JWT)" --> Backend
    RiderApp -- "GET /api/routing/route (JWT)" --> Backend
    Backend -- "/route/v1/driving/..." --> OSRM
    Backend -- "/search?q=..." --> Nominatim
    Backend -- "Supabase client" --> Supabase
    RiderApp -- "tile.openstreetmap.org" --> OSMTiles
```

### Request Flow — Opening the Map Screen

```mermaid
sequenceDiagram
    participant Rider as Rider App
    participant Backend
    participant OSRM
    participant Nominatim

    Rider->>Backend: GET /api/orders (JWT)
    Backend->>Supabase: fetch delivery_assignments + orders + shops
    Backend->>Nominatim: GET /search?q=<delivery_address>&format=json&limit=1
    Note over Backend: Cache hit? Skip Nominatim call
    Nominatim-->>Backend: [{lat, lon}]
    Backend-->>Rider: assignments[]{..., shopCoordinates, deliveryCoordinates}

    Rider->>Rider: Rider taps "View Map"
    Rider->>Backend: GET /api/routing/route?origin=<lat,lng>&destination=<lat,lng>
    Backend->>OSRM: GET /route/v1/driving/<lon1,lat1>;<lon2,lat2>?overview=full&geometries=polyline
    OSRM-->>Backend: {routes:[{geometry, legs:[{distance, duration}]}]}
    Backend-->>Rider: {distance, duration, polyline}

    Rider->>Rider: Decode polyline → render on flutter_map
```

---

## Components and Interfaces

### Backend Components

#### 1. Routing Route — `backend/routes/routingRoutes.js` (new)

Exposes `GET /api/routing/route`.

```
GET /api/routing/route
  Query params:
    origin      — "latitude,longitude"  (required)
    destination — "latitude,longitude"  (required)
  Auth: requireAuth (JWT Bearer)

  Success 200:
    { distance: number, duration: number, polyline: string }

  Errors:
    400 — missing params: "Both origin and destination coordinates are required."
    400 — bad format:     "Invalid coordinate format. Expected: latitude,longitude."
    502 — OSRM failure:   "Routing service unavailable. Please try again."
```

Coordinate conversion: the route handler swaps `lat,lng` → `lng,lat` before forwarding to OSRM, because OSRM uses longitude-first ordering.

OSRM base URL is read from `process.env.OSRM_BASE_URL` (e.g. `http://router.project-osrm.org`).

#### 2. Geocoding Service — `backend/lib/geocodingService.js` (new)

Encapsulates all Nominatim interaction and the in-memory cache.

```javascript
// Public API
async function geocodeAddress(address: string): Promise<string | null>
  // Returns "lat,lng" string or null on failure / empty result

// Internal
const geocodingCache = new Map<string, string | null>()
```

- Calls `https://nominatim.openstreetmap.org/search?q=<address>&format=json&limit=1`
- Sets `User-Agent: LocalStoreDeliveryApp/1.0` header (Nominatim policy requirement)
- Caches result keyed by exact address string (including `null` for unresolvable addresses)
- Logs errors; never throws — returns `null` on any failure

#### 3. Order Route enrichment — `backend/routes/orderRoutes.js` (modified)

The rider branch of `GET /api/orders` is extended to include `shopCoordinates` and `deliveryCoordinates` on each assignment's order object.

```
Current rider response shape:
  delivery_assignments[] {
    ...,
    orders { ..., order_items, users }
  }

New rider response shape:
  delivery_assignments[] {
    ...,
    orders {
      ...,
      order_items,
      users,
      shopCoordinates: string | null,   // from shops.coordinates
      deliveryCoordinates: string | null // geocoded from orders.delivery_address
    }
  }
```

The enrichment logic:
1. After fetching assignments, collect all unique `shop_id` values from the nested orders.
2. Batch-fetch `shops` rows for those IDs to get `coordinates`.
3. For each order, call `geocodingService.geocodeAddress(order.delivery_address)`.
4. Attach both fields to the order object before returning.

#### 4. `backend/index.js` (modified)

Register the new routing router:

```javascript
const routingRoutes = require('./routes/routingRoutes');
app.use('/api/routing', routingRoutes);
```

Add `OSRM_BASE_URL` to `.env`.

---

### Flutter Components

The rider app (`lib/`) is currently a bare Flutter scaffold. This feature builds the full rider app structure from scratch, following the same feature-based architecture used in `customer_app/` and `seller_app/`.

#### Directory Structure

```
lib/
├── main.dart                          (updated — wire providers, router)
├── core/
│   ├── api_client.dart                (new — HTTP client with JWT injection)
│   ├── routing/
│   │   └── app_router.dart            (new — GoRouter config)
│   └── services/
│       └── location_tracker_service.dart  (new — 30s background location push)
└── features/
    ├── auth/
    │   ├── data/
    │   │   └── auth_repository.dart   (new)
    │   └── presentation/
    │       ├── providers/
    │       │   └── auth_provider.dart (new)
    │       └── screens/
    │           ├── login_screen.dart  (new)
    │           └── splash_screen.dart (new)
    ├── assignments/
    │   ├── data/
    │   │   └── assignment_repository.dart  (new)
    │   ├── models/
    │   │   └── assignment_model.dart       (new)
    │   └── presentation/
    │       ├── providers/
    │       │   └── assignment_provider.dart (new)
    │       └── screens/
    │           └── home_screen.dart         (new)
    └── map/
        ├── data/
        │   └── routing_service.dart         (new)
        ├── models/
        │   └── route_result.dart            (new)
        └── presentation/
            ├── providers/
            │   └── map_provider.dart        (new)
            ├── screens/
            │   └── map_screen.dart          (new)
            └── widgets/
                ├── route_summary_panel.dart (new)
                └── map_markers.dart         (new)
```

#### Key Component Interfaces

**`assignment_model.dart`**

```dart
class AssignmentModel {
  final String assignmentId;
  final String orderId;
  final String status;           // assigned | accepted | picked | in_transit | delivered
  final String deliveryAddress;
  final String shopName;
  final String? shopCoordinates;      // "lat,lng" or null
  final String? deliveryCoordinates;  // "lat,lng" or null
  final List<OrderItemModel> items;
  final double totalAmount;

  LatLng? get shopLatLng => _parseCoords(shopCoordinates);
  LatLng? get deliveryLatLng => _parseCoords(deliveryCoordinates);

  static LatLng? _parseCoords(String? coords) { ... }
}
```

**`routing_service.dart`**

```dart
class RoutingService {
  final ApiClient _apiClient;

  Future<RouteResult> fetchRoute({
    required LatLng origin,
    required LatLng destination,
  });
}
```

**`route_result.dart`**

```dart
class RouteResult {
  final double distanceMetres;
  final double durationSeconds;
  final String encodedPolyline;

  double get distanceKm => (distanceMetres / 1000);
  int get durationMinutes => (durationSeconds / 60).ceil();

  List<LatLng> get decodedPolyline => PolylineCodec.decode(encodedPolyline);
}
```

**`map_provider.dart`** (Riverpod `AsyncNotifier`)

```dart
class MapNotifier extends AsyncNotifier<MapState> {
  Future<void> loadRoute(LatLng origin, LatLng destination);
  void updateRiderPosition(LatLng position);
}

class MapState {
  final RouteResult? route;
  final LatLng? riderPosition;
  final bool isLoadingRoute;
  final String? errorMessage;
}
```

**`map_screen.dart`**

Receives an `AssignmentModel` via constructor or route argument. On `initState`:
1. Requests location permission via `Geolocator`.
2. Starts a `StreamSubscription` on `Geolocator.getPositionStream(distanceFilter: 10)`.
3. Calls `mapProvider.loadRoute(shopLatLng, deliveryLatLng)`.

Renders:
- `FlutterMap` with OSM tile layer, marker layer, polyline layer
- `RouteSummaryPanel` pinned at the bottom showing distance and duration
- Attribution text overlay (OSM requirement)

---

## Data Models

### Backend Response — Enriched Assignment (rider)

```json
{
  "assignmentId": "uuid",
  "orderId": "uuid",
  "status": "accepted",
  "assignedAt": "2025-01-01T10:00:00Z",
  "orders": {
    "id": "uuid",
    "delivery_address": "123 Main St, Bangalore",
    "total_amount": 450.00,
    "status": "rider_assigned",
    "shopCoordinates": "12.9716,77.5946",
    "deliveryCoordinates": "12.9352,77.6245",
    "order_items": [
      {
        "product_id": "uuid",
        "quantity": 2,
        "unit_price": 225.00,
        "products": { "name": "Samosa", "price": 225.00 }
      }
    ],
    "users": { "full_name": "Priya Sharma", "phone": "9876543210" }
  }
}
```

### Backend Response — Route

```json
{
  "distance": 4320.5,
  "duration": 780.0,
  "polyline": "yskmA{xvuMdBiA..."
}
```

### Flutter `AssignmentModel` (Dart)

```dart
AssignmentModel(
  assignmentId: 'uuid',
  orderId: 'uuid',
  status: 'accepted',
  deliveryAddress: '123 Main St, Bangalore',
  shopName: 'Sharma Sweets',
  shopCoordinates: '12.9716,77.5946',
  deliveryCoordinates: '12.9352,77.6245',
  items: [...],
  totalAmount: 450.0,
)
```

### Flutter `RouteResult` (Dart)

```dart
RouteResult(
  distanceMetres: 4320.5,
  durationSeconds: 780.0,
  encodedPolyline: 'yskmA{xvuMdBiA...',
)
// Computed:
// distanceKm → 4.3
// durationMinutes → 13
// decodedPolyline → [LatLng(12.9716, 77.5946), LatLng(12.9720, 77.5950), ...]
```

### Geocoding Cache (in-memory, backend)

```
Map<string, string | null>
  key:   exact delivery_address string (e.g. "123 Main St, Bangalore")
  value: "lat,lng" string, or null if unresolvable
```

Cache is process-scoped (lives for the lifetime of the Node.js process). No TTL in v1 — addresses are treated as stable. A future iteration can add TTL or a persistent Redis cache.

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Coordinate parse round-trip

*For any* string in `"latitude,longitude"` format with valid decimal values, parsing it into a `LatLng` and formatting it back should produce a string that represents the same coordinate pair (within floating-point precision).

**Validates: Requirements 3.3, 5.1, 5.3**

---

### Property 2: Route distance and duration are positive

*For any* valid OSRM route response, the extracted `distance` and `duration` values SHALL both be strictly positive numbers.

**Validates: Requirements 2.3, 2.5**

---

### Property 3: Polyline decode is non-empty for valid routes

*For any* non-empty encoded polyline string returned by OSRM, decoding it SHALL produce a list of at least two `LatLng` points.

**Validates: Requirements 2.4**

---

### Property 4: Duration display rounds up

*For any* duration in seconds, the displayed minutes value SHALL equal `ceil(durationSeconds / 60)` — never truncated or rounded down.

**Validates: Requirements 2.5**

---

### Property 5: Distance display rounds to one decimal

*For any* distance in metres, the displayed kilometres value SHALL equal `(distanceMetres / 1000)` rounded to exactly one decimal place.

**Validates: Requirements 2.5**

---

### Property 6: Geocoding cache prevents duplicate Nominatim calls

*For any* delivery address that has already been geocoded, a second call to `geocodeAddress` with the same address string SHALL return the cached value without making a new HTTP request to Nominatim.

**Validates: Requirements 3a.4, 3a.5**

---

### Property 7: Invalid coordinate format is rejected

*For any* string that does not match the pattern `<decimal>,<decimal>`, the routing endpoint SHALL return HTTP 400 with the prescribed error message.

**Validates: Requirements 5.3**

---

### Property 8: Missing parameters are rejected

*For any* request to `GET /api/routing/route` that omits `origin` or `destination`, the endpoint SHALL return HTTP 400 with the prescribed error message.

**Validates: Requirements 5.2**

---

## Error Handling

| Scenario | Layer | Handling |
|---|---|---|
| `shopCoordinates` is null | Flutter | Show SnackBar "Shop location is not available for this order"; do not open Map Screen |
| `deliveryCoordinates` is null | Flutter | Show SnackBar "Customer delivery location is not available for this order"; do not open Map Screen |
| OSRM unreachable / non-200 | Backend | Return HTTP 502 `{ error: "Routing service unavailable. Please try again." }` |
| OSRM returns error | Flutter | Show error message in Map Screen; render map with markers only (no polyline) |
| Nominatim returns empty array | Backend | `geocodeAddress` returns `null`; order response includes `deliveryCoordinates: null` |
| Nominatim network error | Backend | Log error; `geocodeAddress` returns `null`; never propagates to client |
| Location permission denied | Flutter | Map Screen renders without "You are here" marker; show message "Enable location permission to see your position on the map." |
| No internet (map tiles) | Flutter | `flutter_map` shows blank tile areas; display message "Map tiles unavailable offline. Route information is still shown below." |
| Missing `origin`/`destination` params | Backend | HTTP 400 "Both origin and destination coordinates are required." |
| Malformed coordinate string | Backend | HTTP 400 "Invalid coordinate format. Expected: latitude,longitude." |
| Unauthenticated routing request | Backend | HTTP 401 from `requireAuth` middleware |

---

## Testing Strategy

### Unit Tests (Dart)

Focus on pure logic that does not require a running device or network:

- `AssignmentModel.shopLatLng` and `deliveryLatLng` — parse valid strings, return null for null/malformed input
- `RouteResult.distanceKm` — correct rounding to one decimal place
- `RouteResult.durationMinutes` — always rounds up (ceil), never down
- `RouteResult.decodedPolyline` — non-empty list for a known encoded polyline string
- `RoutingService.fetchRoute` — mock `ApiClient`; verify correct query params are sent; verify `RouteResult` is constructed from response JSON
- `MapNotifier` state transitions — loading → success, loading → error

### Property-Based Tests (Dart — `package:fast_check` or `package:glados`)

Each property test runs a minimum of 100 iterations.

- **Property 1** — Generate random valid `"lat,lng"` strings; parse → format → assert equivalence
- **Property 2** — Generate random positive `distance` and `duration` values; assert both > 0 after extraction
- **Property 3** — Use a known set of valid encoded polylines; assert decoded length ≥ 2
- **Property 4** — Generate random `durationSeconds` values; assert `ceil(s/60)` matches display value
- **Property 5** — Generate random `distanceMetres` values; assert one-decimal rounding is correct
- **Property 7** — Generate random strings that do not match `<decimal>,<decimal>`; assert validation rejects them

Tag format: `// Feature: rider-location-routing, Property N: <property_text>`

### Integration Tests (Node.js — Jest)

- `GET /api/routing/route` with valid params → 200 with `distance`, `duration`, `polyline` (mock OSRM with `nock`)
- `GET /api/routing/route` missing params → 400
- `GET /api/routing/route` bad coordinate format → 400
- `GET /api/routing/route` without JWT → 401
- `GET /api/routing/route` when OSRM returns 500 → 502
- `GET /api/orders` (rider role) → response includes `shopCoordinates` and `deliveryCoordinates` fields
- `geocodingService.geocodeAddress` — mock Nominatim; verify cache prevents second HTTP call for same address

### Widget Tests (Flutter)

- `MapScreen` renders pickup and dropoff markers when both coordinates are present
- `MapScreen` shows error message when `shopCoordinates` is null (no map opened)
- `RouteSummaryPanel` displays formatted distance and duration from a `RouteResult`
- `MapScreen` shows "Enable location permission" message when permission is denied

### Manual / Smoke Tests

- End-to-end: rider logs in, accepts assignment, taps "View Map", route polyline renders on device
- OSM attribution notice is visible on the map
- Pinch-to-zoom and drag-to-pan work on a physical device
- Map tiles load correctly on a real network connection
