# Tasks

## Phase 1 — Foundation ✅ Complete

- [x] 1. Create SplashScreen widget
  - [x] 1.1 Create `seller_app/lib/features/auth/presentation/screens/splash_screen.dart`
- [x] 2. Update GoRouter configuration
  - [x] 2.1 Modify `seller_app/lib/core/routing/app_router.dart`
- [x] 3. Verify logout navigation
  - [x] 3.1 Audit existing logout call sites in the seller_app

---

## Phase 2 — Core Feature Completions ✅ Complete

> Note: Tasks 4 and 14 originally referenced Prisma migrations. The project was migrated to Supabase — schema changes were applied directly via Supabase MCP migrations instead.

### Req 2: GPS Coordinates on Registration (FR-S-03)

- [x] 4. Add coordinates column to Supabase shops table
  - [x] 4.1 Applied Supabase migration: added `coordinates text` column to `public.shops`

- [x] 5. Update backend signup and shop routes to handle coordinates
  - [x] 5.1 `backend/routes/authRoutes.js` — extracts `coordinates` from SELLER signup body, passes to `shops` insert
  - [x] 5.2 `backend/routes/shopRoutes.js` — includes `coordinates` in `GET /` shop listing response

- [x] 6. Update Flutter auth layer to pass coordinates
  - [x] 6.1 Added `coordinates` optional param to `AuthRepository.signUp()`
  - [x] 6.2 Threaded `coordinates` through `AuthNotifier.signUp()`

- [x] 7. Update RegistrationScreen with GPS capture UI
  - [x] 7.1 Added "Use Current Location" button, `_isLocating` state, green chip on capture, passes `coordinates` to `signUp()`

- [x] 8. Display coordinates in ShopProfileScreen
  - [x] 8.1 Added GPS Coordinates row in Shop Location card (only shown when non-null)

---

### Req 3: Delete Product (FR-S-04)

- [x] 9. Add DELETE /products/:id backend endpoint
  - [x] 9.1 Added `router.delete('/:id', requireAuth, ...)` in `backend/routes/productRoutes.js` with ownership check

- [x] 10. Add deleteProduct to Flutter product layer
  - [x] 10.1 Added `deleteProduct(String id)` to `ProductRepository`
  - [x] 10.2 Added `deleteProduct(String id)` to `ProductListNotifier`

- [x] 11. Add delete UI to ProductListScreen
  - [x] 11.1 Added red delete `IconButton` with confirmation `AlertDialog` to each product card

---

### Req 4: Foreground Push Notification UI (FR-S-05)

- [x] 12. Export navigatorKey from app_router.dart
  - [x] 12.1 Renamed `_rootNavigatorKey` → `rootNavigatorKey` (public)

- [x] 13. Update PushNotificationService to show foreground banner
  - [x] 13.1 Replaced `debugPrint` with `_showForegroundBanner()` — shows `MaterialBanner` with 4s auto-dismiss and "View Orders" tap navigation

---

### Req 5: Bank Details for Payouts (FR-S-08)

- [x] 14. Add bank detail columns to Supabase shops table
  - [x] 14.1 Applied Supabase migration: added `bank_holder_name text`, `account_number text` to `public.shops`

- [x] 15. Add PUT /shops/bank-details backend endpoint
  - [x] 15.1 Added `router.put('/bank-details', requireAuth, ...)` in `backend/routes/shopRoutes.js`

- [x] 16. Add bank details UI to ShopProfileScreen
  - [x] 16.1 Added Bank Details card with read-only display + "Edit" bottom sheet form (`_BankDetailsForm`)

---

## Phase 3 — Enhanced UX

### Req 6: 10-Minute Preparation Timer (FR-S-07)

- [x] 17. Add preparation timer to OrderDetailsScreen
  - [x] 17.1 Create a `_PreparationTimer` private `StatefulWidget` in `seller_app/lib/features/orders/presentation/screens/order_details_screen.dart`
    - Uses `dart:async` `Timer.periodic` ticking every second
    - Accepts `String orderId` and `VoidCallback onPrepared`
    - Stores start time in a `static final Map<String, DateTime> _startTimes` so timer persists across navigations within the same session
    - On first mount for an orderId, records `DateTime.now()` as start time
    - Computes `remaining = 600 - elapsed.inSeconds`, clamped to 0
    - Displays remaining time as `MM:SS`
    - Color: green when > 120s, amber when ≤ 120s, red when 0s
    - At 0s shows message "Time is up! Please mark the order as prepared."
    - Cancels timer on dispose
  - [x] 17.2 Insert `_PreparationTimer` into `OrderDetailsScreen` above the "Mark as Prepared" button
    - Only shown when `order.status` is `SELLER_ACCEPTED`, `ACCEPTED_BY_SELLER`, `RIDER_ASSIGNED`, or `ACCEPTED`
    - When "Mark as Prepared" is tapped, remove the timer start time entry from `_startTimes` so it doesn't reappear
