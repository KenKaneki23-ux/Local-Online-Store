# Design Document

## Phase 1 — Splash Screen and Session Persistence (Auth Guard)
*(Completed — see git history)*

---

## Phase 2 — Core Feature Completions

### Overview

Phase 2 implements four SRS-mandated features across both the Flutter seller app and the Node.js backend:

1. **GPS Coordinates on Registration** (FR-S-03) — capture lat/lng via `geolocator` and store on the Seller model
2. **Delete Product** (FR-S-04) — delete icon + confirmation dialog in the UI, new `DELETE /products/:id` backend endpoint
3. **Foreground Push Notification UI** (FR-S-05) — in-app `MaterialBanner` when FCM arrives while app is open
4. **Bank Details for Payouts** (FR-S-08) — bank details section on profile screen, new backend fields + endpoint

---

### Req 2 — GPS Coordinates on Registration

#### Architecture

```
RegistrationScreen
  └─ "Use Current Location" button
       └─ Geolocator.requestPermission()
            ├─ GRANTED → Geolocator.getCurrentPosition() → populate _coordinatesValue
            └─ DENIED  → show SnackBar error, allow manual address entry

  └─ Register button
       └─ AuthRepository.signUp(..., coordinates: _coordinatesValue)
            └─ POST /api/auth/signup  { ..., coordinates: "lat,lng" }
                 └─ prisma.seller.create({ ..., coordinates })
```

#### Backend changes

- `backend/prisma/schema.prisma` — add `coordinates String?` to `Seller` model
- Run `prisma migrate dev --name add_seller_coordinates`
- `backend/routes/authRoutes.js` — extract `coordinates` from signup body and pass to `prisma.seller.create`
- `backend/routes/shopRoutes.js` — include `coordinates` in the `GET /` shop listing response

#### Flutter changes

- `seller_app/lib/features/auth/data/auth_repository.dart` — add `coordinates` param to `signUp()`
- `seller_app/lib/features/auth/presentation/providers/auth_provider.dart` — thread `coordinates` through `signUp()`
- `seller_app/lib/features/auth/presentation/screens/registration_screen.dart`:
  - Add `String? _coordinates` state variable
  - Add `bool _isLocating` state variable
  - Add "Use Current Location" `OutlinedButton` below the address field
  - On tap: call `Geolocator.requestPermission()`, then `Geolocator.getCurrentPosition()`, store `"${pos.latitude},${pos.longitude}"` in `_coordinates`
  - Show a green "Location captured" chip when `_coordinates` is non-null
  - Pass `coordinates: _coordinates` to `signUp()`
- `seller_app/lib/features/profile/presentation/screens/shop_profile_screen.dart` — display `coordinates` in the Shop Location card if non-null

---

### Req 3 — Delete Product

#### Architecture

```
ProductListScreen
  └─ Each product card → delete IconButton (Icons.delete_outline, red)
       └─ showDialog (confirmation)
            ├─ Cancel → dismiss
            └─ Delete → productListProvider.notifier.deleteProduct(product.id)
                 └─ ProductRepository.deleteProduct(id)
                      └─ DELETE /api/products/:id
                           └─ verify sellerId ownership → prisma.product.delete()
```

#### Backend changes

- `backend/routes/productRoutes.js` — add `DELETE /:id` route:
  - `requireAuth` middleware
  - Find product by `productId`; return 404 if not found
  - Check `product.sellerId === seller.sellerId`; return 403 if mismatch
  - `prisma.product.delete({ where: { productId } })`
  - Return 200 `{ message: 'Product deleted successfully' }`

#### Flutter changes

- `seller_app/lib/features/products/data/product_repository.dart` — add `deleteProduct(String id)` method calling `_apiClient.delete('/products/$id')`
- `seller_app/lib/features/products/presentation/providers/product_provider.dart` — add `deleteProduct(String id)` method that calls repo then `refresh()`
- `seller_app/lib/features/products/presentation/screens/product_list_screen.dart` — add `IconButton(icon: Icon(Icons.delete_outline), color: Colors.red)` after the edit button; on tap show confirmation `AlertDialog`

---

### Req 4 — Foreground Push Notification UI

#### Architecture

```
PushNotificationService.init()
  └─ FirebaseMessaging.onMessage.listen(...)
       └─ _showForegroundBanner(message)
            └─ ScaffoldMessenger.of(_navigatorKey.currentContext!)
                 .showMaterialBanner(MaterialBanner(...))
                      └─ auto-dismiss after 4 seconds
                      └─ onTap → navigate to '/home' (orders tab index 0)
```

The key challenge is showing a banner from a service class that has no `BuildContext`. The solution is to pass the app's `GlobalKey<NavigatorState>` (already defined in `app_router.dart`) into `PushNotificationService` so it can access the current context.

#### Changes

- `seller_app/lib/core/routing/app_router.dart` — export `rootNavigatorKey` (change from `final` private to public)
- `seller_app/lib/core/services/push_notification_service.dart`:
  - Accept `GlobalKey<NavigatorState> navigatorKey` in constructor
  - Replace `debugPrint` in `onMessage` listener with `_showForegroundBanner(message)`
  - `_showForegroundBanner` uses `navigatorKey.currentContext` to call `ScaffoldMessenger.of(ctx).showMaterialBanner(...)`
  - Banner has title, body, a "View Orders" action button, and `Icons.notifications` leading icon
  - Schedule `ScaffoldMessenger.of(ctx).hideCurrentMaterialBanner()` after 4 seconds via `Future.delayed`
  - Tapping "View Orders" action calls `navigatorKey.currentState?.go('/home')` and hides the banner
- `seller_app/lib/features/orders/presentation/screens/order_dashboard_screen.dart` — update `pushNotificationServiceProvider` instantiation to pass `rootNavigatorKey`

---

### Req 5 — Bank Details for Payouts

#### Architecture

```
ShopProfileScreen
  └─ "Bank Details" card (read-only display)
       └─ "Edit Bank Details" button
            └─ showModalBottomSheet → BankDetailsForm
                 └─ validate (all fields required)
                 └─ PUT /api/shops/bank-details { bankName, accountNumber, accountHolderName }
                      └─ prisma.seller.update({ bankName, accountNumber, accountHolderName })
                 └─ on success → invalidate userProfileProvider → refresh ShopProfileScreen
```

#### Backend changes

- `backend/prisma/schema.prisma` — add three nullable fields to `Seller`:
  ```
  bankName            String?
  accountNumber       String?
  accountHolderName   String?
  ```
- Run `prisma migrate dev --name add_seller_bank_details`
- `backend/routes/shopRoutes.js` — add `PUT /bank-details` route:
  - `requireAuth` middleware
  - Validate all three fields present; return 400 if any missing
  - `prisma.seller.update({ where: { email }, data: { bankName, accountNumber, accountHolderName } })`
  - Return 200 `{ message: 'Bank details saved successfully' }`

#### Flutter changes

- `seller_app/lib/features/profile/presentation/screens/shop_profile_screen.dart`:
  - Add a "Bank Details" `_buildInfoCard` section after the Shop Location card
  - Display `accountHolderName`, `accountNumber`, `bankName` from `user` map (show "Not set" if null)
  - Add "Edit Bank Details" `ElevatedButton` inside the card
  - On tap: show `showModalBottomSheet` with a `BankDetailsForm` stateful widget (defined in the same file or a separate file)
  - `BankDetailsForm` has three `TextFormField`s and a submit button
  - On submit: call `_apiClient.put('/shops/bank-details', {...})` directly (no separate provider needed for this simple update)
  - On success: show SnackBar "Bank details saved successfully" and call `ref.invalidate(userProfileProvider)`

---

### Error Handling

| Scenario | Handling |
|---|---|
| Location permission denied | SnackBar: "Location permission is required to capture GPS coordinates" |
| Location service disabled | Catch `LocationServiceDisabledException`; SnackBar: "Please enable location services" |
| Product delete fails (403/404) | SnackBar with server error message |
| FCM context unavailable for banner | Guard with `navigatorKey.currentContext != null` check |
| Bank details PUT fails | SnackBar with server error message; form stays open |
| Prisma migration fails | Manual rollback; no app-level handling needed |
