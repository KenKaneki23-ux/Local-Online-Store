// Shared order status utilities — used by OrderHistory, OrderTracking, and tests.

bool isTerminalOrderStatus(String status) {
  return status == 'DELIVERED' ||
      status == 'REJECTED_BY_SELLER' ||
      status == 'NO_RIDER_AVAILABLE';
}

String orderStatusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'PENDING':
      return 'Order placed';
    case 'ACCEPTED_BY_SELLER':
      return 'Accepted by store';
    case 'PREPARED_BY_SELLER':
      return 'Prepared by store';
    case 'ASSIGNED_TO_RIDER':
      return 'Rider assigned';
    case 'PICKED_UP':
      return 'Picked up';
    case 'IN_TRANSIT':
      return 'In transit';
    case 'DELIVERED':
      return 'Delivered';
    case 'REJECTED_BY_SELLER':
      return 'Rejected by store';
    case 'NO_RIDER_AVAILABLE':
      return 'No rider available';
    default:
      return status.isEmpty ? 'Unknown' : status.replaceAll('_', ' ');
  }
}

int stepForStatus(String status) {
  switch (status.toUpperCase()) {
    case 'ACCEPTED_BY_SELLER':
    case 'PREPARED_BY_SELLER':
      return 1;
    case 'ASSIGNED_TO_RIDER':
    case 'PICKED_UP':
    case 'IN_TRANSIT':
      return 2;
    case 'DELIVERED':
      return 3;
    default:
      return 0;
  }
}
