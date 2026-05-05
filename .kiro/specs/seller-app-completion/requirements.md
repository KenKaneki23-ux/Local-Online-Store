# Requirements Document

## Introduction

This document defines the requirements for completing the seller app of the Local Store Delivery System. The seller app is a Flutter application backed by a Node.js/Express API with a PostgreSQL/Prisma database. Several SRS-mandated features are partially or entirely unimplemented. This spec organises those gaps into three delivery phases:

- **Phase 1 — Foundation**: Items that affect basic usability and session continuity (auth guard, splash screen).
- **Phase 2 — Core Feature Completions**: Items directly mandated by the SRS (FR-S-03, FR-S-04, FR-S-05, FR-S-08).
- **Phase 3 — Enhanced UX**: Items that improve the seller's operational experience (FR-S-07 preparation timer).

OTP verification is explicitly out of scope for this spec.

---

## Glossary

- **Seller_App**: The Flutter mobile application used by shop owners (sellers).
- **Auth_Guard**: The splash-screen component that checks for a persisted JWT token and redirects the user to either the home screen or the login screen.
- **Secure_Storage**: The `flutter_secure_storage` package used to persist the JWT token on the device.
- **GPS_Service**: The `geolocator` package integration that resolves the device's current latitude and longitude.
- **Coordinates**: A string value in the format `"latitude,longitude"` (e.g., `"12.9716,77.5946"`) stored alongside a text address.
- **Product_List_Screen**: The Flutter screen (`product_list_screen.dart`) that displays the seller's product catalogue.
- **Backend**: The Node.js/Express API server located in `/backend`.
- **Prisma_Schema**: The Prisma ORM schema file at `backend/prisma/schema.prisma` that defines the database models.
- **Seller_Model**: The `Seller` model in the Prisma_Schema representing a registered shop owner.
- **FCM**: Firebase Cloud Messaging, the push notification service used by the app.
- **Foreground_Notification_Banner**: An in-app overlay (SnackBar or Material Banner) shown when a new order push notification arrives while the app is open.
- **Preparation_Timer**: A 10-minute countdown widget displayed on the order details screen after the seller accepts an order.
- **Bank_Details_Form**: A UI section and associated backend fields for capturing the seller's payout bank account information.
- **Order_Details_Screen**: The Flutter screen (`order_details_screen.dart`) that shows full order information and action buttons.
- **Shop_Profile_Screen**: The Flutter screen (`shop_profile_screen.dart`) that displays the seller's shop and contact information.

---

## Requirements

---

## Phase 1 — Foundation

### Requirement 1: Splash Screen and Session Persistence (Auth Guard)

**User Story:** As a seller, I want the app to remember my login session, so that I do not have to re-enter my credentials every time I open the app.

#### Acceptance Criteria

1. THE Seller_App SHALL display a branded splash screen as the initial route (`/`) on every cold start.
2. WHILE the splash screen is displayed, THE Auth_Guard SHALL read the JWT token from Secure_Storage.
3. WHEN a valid JWT token is found in Secure_Storage, THE Auth_Guard SHALL navigate the user to `/home` without showing the login screen.
4. WHEN no JWT token is found in Secure_Storage, THE Auth_Guard SHALL navigate the user to `/login`.
5. THE Seller_App SHALL set the GoRouter `initialLocation` to `/` (the splash route) instead of `/login`.
6. WHEN the seller logs out, THE Auth_Guard SHALL clear the JWT token from Secure_Storage and navigate to `/login`.

---

## Phase 2 — Core Feature Completions

### Requirement 2: Shop Location with GPS Coordinates (FR-S-03)

**User Story:** As a seller, I want to capture my shop's GPS coordinates during registration, so that customers can locate my shop accurately on a map.

#### Acceptance Criteria

1. WHEN the seller opens the registration screen, THE Seller_App SHALL display a "Use Current Location" button alongside the text address field.
2. WHEN the seller taps "Use Current Location", THE GPS_Service SHALL request device location permission if not already granted.
3. WHEN location permission is granted, THE GPS_Service SHALL resolve the device's current latitude and longitude and populate the Coordinates field.
4. IF location permission is denied, THEN THE Seller_App SHALL display an error message stating "Location permission is required to capture GPS coordinates" and allow the seller to enter the address manually.
5. WHEN the seller submits the registration form, THE Seller_App SHALL send both the text address and the Coordinates value to the Backend signup endpoint.
6. THE Backend SHALL store the Coordinates value in the `coordinates` field of the Seller_Model in the Prisma_Schema.
7. THE Prisma_Schema SHALL include a nullable `coordinates` field of type `String` on the Seller_Model.
8. WHEN the seller views the Shop_Profile_Screen, THE Seller_App SHALL display the stored Coordinates alongside the text address.

### Requirement 3: Delete Product (FR-S-04)

**User Story:** As a seller, I want to delete products from my catalogue, so that I can remove items that are no longer offered.

#### Acceptance Criteria

1. THE Product_List_Screen SHALL display a delete icon button for each product in the list, alongside the existing edit button.
2. WHEN the seller taps the delete icon, THE Seller_App SHALL display a confirmation dialog with the message "Delete [product name]? This action cannot be undone." and "Cancel" / "Delete" actions.
3. WHEN the seller confirms deletion, THE Seller_App SHALL call the Backend DELETE `/products/:id` endpoint.
4. THE Backend SHALL expose a `DELETE /products/:id` endpoint protected by the `requireAuth` middleware.
5. WHEN the DELETE endpoint is called, THE Backend SHALL verify that the product belongs to the authenticated seller before deleting it.
6. IF the product does not belong to the authenticated seller, THEN THE Backend SHALL return HTTP 403 with the error message "You can only delete your own products".
7. IF the product is not found, THEN THE Backend SHALL return HTTP 404 with the error message "Product not found".
8. WHEN the Backend confirms deletion, THE Seller_App SHALL remove the product from the Product_List_Screen without requiring a full page reload.

### Requirement 4: Foreground Push Notification UI (FR-S-05)

**User Story:** As a seller, I want to see a visible in-app alert when a new order arrives while I have the app open, so that I do not miss incoming orders.

#### Acceptance Criteria

1. WHEN a new order FCM message is received while the Seller_App is in the foreground, THE Foreground_Notification_Banner SHALL be displayed at the top of the current screen.
2. THE Foreground_Notification_Banner SHALL show the notification title and body text from the FCM message payload.
3. THE Foreground_Notification_Banner SHALL remain visible for at least 4 seconds before auto-dismissing.
4. WHEN the seller taps the Foreground_Notification_Banner, THE Seller_App SHALL navigate to the order dashboard screen.
5. THE Foreground_Notification_Banner SHALL be displayed regardless of which screen the seller is currently viewing.
6. WHILE the Seller_App is in the background or terminated, THE Seller_App SHALL continue to rely on the existing FCM background handler for notification delivery (no change required).

### Requirement 5: Bank Details for Payouts (FR-S-08)

**User Story:** As a seller, I want to enter and update my bank account details, so that I can receive payouts for completed orders.

#### Acceptance Criteria

1. THE Shop_Profile_Screen SHALL display a "Bank Details" section showing the stored bank account holder name, account number, and bank name.
2. WHEN the seller taps an "Edit Bank Details" button, THE Seller_App SHALL display a form with fields for account holder name, account number, and bank name.
3. WHEN the seller submits the bank details form, THE Seller_App SHALL call the Backend `PUT /shop/bank-details` endpoint with the provided values.
4. THE Backend SHALL expose a `PUT /shop/bank-details` endpoint protected by the `requireAuth` middleware.
5. WHEN the `PUT /shop/bank-details` endpoint is called, THE Backend SHALL update the `bankName`, `accountNumber`, and `accountHolderName` fields on the Seller_Model.
6. THE Prisma_Schema SHALL include nullable `bankName`, `accountNumber`, and `accountHolderName` fields of type `String` on the Seller_Model.
7. IF any of the three bank detail fields are empty when the seller submits the form, THEN THE Seller_App SHALL display a validation error "All bank detail fields are required" and prevent submission.
8. WHEN the Backend confirms the update, THE Seller_App SHALL display a success message "Bank details saved successfully" and refresh the Shop_Profile_Screen.

---

## Phase 3 — Enhanced UX

### Requirement 6: 10-Minute Preparation Timer (FR-S-07)

**User Story:** As a seller, I want to see a countdown timer after I accept an order, so that I know how much time I have left to prepare the order before the rider arrives.

#### Acceptance Criteria

1. WHEN the seller accepts an order, THE Order_Details_Screen SHALL display a Preparation_Timer showing a 10-minute countdown.
2. THE Preparation_Timer SHALL display the remaining time in `MM:SS` format (e.g., `09:58`).
3. WHILE the Preparation_Timer is running, THE Order_Details_Screen SHALL display the timer prominently above the "Mark as Prepared" button.
4. WHEN the Preparation_Timer reaches 2 minutes remaining, THE Seller_App SHALL change the timer display colour to amber to indicate urgency.
5. WHEN the Preparation_Timer reaches 0 seconds, THE Seller_App SHALL change the timer display colour to red and display the message "Time is up! Please mark the order as prepared."
6. WHEN the seller taps "Mark as Prepared", THE Preparation_Timer SHALL stop and be removed from the screen.
7. THE Preparation_Timer SHALL persist its state if the seller navigates away from and returns to the Order_Details_Screen within the same app session.
8. IF the order status is not `SELLER_ACCEPTED`, `RIDER_ASSIGNED`, or `ACCEPTED`, THEN THE Seller_App SHALL not display the Preparation_Timer.
