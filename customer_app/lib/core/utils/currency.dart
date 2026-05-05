/// App-level currency formatter. Use this everywhere instead of ad-hoc string interpolation.
String formatCurrency(double amount) => '\$${amount.toStringAsFixed(2)}';
