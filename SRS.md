Project Name: Local Store Delivery System
Requirements:
1. Introduction
1.1 Purpose
This document describes the functional and non-functional requirements of the Local Store Delivery System.
The system enables customers to order products from nearby local stores, allows sellers to manage orders, and assigns riders for delivery.
1.2 Scope
•	The system will provide:
•	Customer registration and ordering
•	Seller shop and product management
•	Rider order delivery handling
•	In-app payment processing
•	Real-time order tracking
•	The system will initially be developed as a mobile application 

1.3 Intended Users
•	Customers
•	Local store owners (Sellers)
•	Riders (Delivery personnel)
•	System Administrator (future scope)

2. Overall Description
2.1 Product Perspective
•	The system consists of:
•	Mobile Application (Customer, Seller, Rider roles)
•	Backend API Server
•	Database
•	Payment Gateway Integration
•	GPS/Location Services
2.2 User Classes
Customer
•	Registers and logs in
•	Browses products
•	Places orders
•	Makes payments
•	Tracks delivery
Seller
•	Registers shop
•	Manages products
•	Accepts or rejects orders
•	Prepares orders
Rider
•	Goes online/offline
•	Accepts delivery tasks
•	Updates delivery status





3. Functional Requirements
3.1 Customer Requirements
•	FR-C-01: The system shall allow customers to register using email and phone number.
•	FR-C-02: The system shall verify customer identity via OTP verification.
•	FR-C-03: The system shall request GPS/location permission for delivery services.
•	FR-C-04: The system shall allow customers to browse products.
•	FR-C-05: The system shall allow customers to add products to cart.
•	FR-C-06: The system shall allow customers to update or remove items from cart.
•	FR-C-07: The system shall allow customers to place an order.
•	FR-C-08: The system shall allow customers to pay via integrated payment gateway.
•	FR-C-09: The system shall allow customers to track order status.
•	FR-C-10: The system shall send notifications for order updates.

3.2 Seller Requirements
•	FR-S-01: The system shall allow sellers to register as merchants.
•	FR-S-02: The system shall verify seller identity via email and mobile OTP.
•	FR-S-03: The system shall allow sellers to register their shop location.
•	FR-S-04: The system shall allow sellers to add, update, and remove products.
•	FR-S-05: The system shall notify sellers of new incoming orders.
•	FR-S-06: The system shall allow sellers to accept or reject orders.
•	FR-S-07: The seller shall prepare accepted orders within 10 minutes.
•	FR-S-08: The system shall allow sellers to provide bank details for payouts.


3.3 Rider Requirements
•	FR-R-01: The system shall allow riders to register.
•	FR-R-02: The system shall verify rider identity via email and mobile OTP.
•	FR-R-03: The system shall request GPS permission for real-time tracking.
•	FR-R-04: The system shall notify riders of delivery assignments.
•	FR-R-05: The rider shall accept delivery within 10–20 seconds.
•	FR-R-06: The rider shall update delivery status (Picked, In Transit, Delivered).
•	FR-R-07: The system shall allow riders to provide bank details for payouts.

3.4 Order Management Requirements
•	FR-O-01: The system shall create an order after successful checkout.
•	FR-O-02: The system shall assign orders to sellers.
•	FR-O-03: If seller accepts, the system shall assign a rider.
•	FR-O-04: If seller rejects, the system shall notify the customer.
•	FR-O-05: If rider does not accept within defined time, the system shall reassign.
•	FR-O-06: The system shall maintain order history.

3.5 Payment Requirements
•	FR-P-01: The system shall integrate with a secure payment gateway.
•	FR-P-02: The system shall record payment status.
•	FR-P-03: The system shall allow refund processing in case of cancellation.



4. Non-Functional Requirements
4.1 Performance
•	NFR-01: The system shall respond to user actions within 3 seconds under normal load.
•	NFR-02: Order confirmation shall be processed within 5 seconds.
4.2 Security
•	NFR-03: User passwords shall be encrypted.
•	NFR-04: Payment transactions shall use secure HTTPS connections.
•	NFR-05: OTP verification shall expire within 5 minutes.
4.3 Availability
•	NFR-06: The system shall maintain 99% uptime.
4.4 Scalability
•	NFR-07: The system shall support scaling to 10,000+ concurrent users.
4.5 Usability
•	NFR-08: The system shall provide a simple and intuitive user interface.

5. Constraints
•	Internet connection required.
•	GPS permission required for delivery tracking.
•	Payment gateway compliance required.




6. Assumptions
•	Users have smartphones.
•	Sellers maintain product inventory offline.
•	Riders have active internet during delivery.

7. Future Enhancements
•	Admin dashboard
•	Ratings & reviews
•	AI-based rider assignment
•	Multi-store ordering
•	Wallet integration
