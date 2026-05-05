import 'package:flutter_test/flutter_test.dart';
import 'package:customer_app/core/utils/order_status.dart';

void main() {
  group('orderStatusLabel', () {
    test('PENDING', () => expect(orderStatusLabel('PENDING'), 'Order placed'));
    test('ACCEPTED_BY_SELLER', () => expect(orderStatusLabel('ACCEPTED_BY_SELLER'), 'Accepted by store'));
    test('PREPARED_BY_SELLER', () => expect(orderStatusLabel('PREPARED_BY_SELLER'), 'Prepared by store'));
    test('ASSIGNED_TO_RIDER', () => expect(orderStatusLabel('ASSIGNED_TO_RIDER'), 'Rider assigned'));
    test('PICKED_UP', () => expect(orderStatusLabel('PICKED_UP'), 'Picked up'));
    test('IN_TRANSIT', () => expect(orderStatusLabel('IN_TRANSIT'), 'In transit'));
    test('DELIVERED', () => expect(orderStatusLabel('DELIVERED'), 'Delivered'));
    test('REJECTED_BY_SELLER', () => expect(orderStatusLabel('REJECTED_BY_SELLER'), 'Rejected by store'));
    test('NO_RIDER_AVAILABLE', () => expect(orderStatusLabel('NO_RIDER_AVAILABLE'), 'No rider available'));
    test('lowercase input is normalized', () => expect(orderStatusLabel('delivered'), 'Delivered'));
    test('unknown status returns humanized form', () => expect(orderStatusLabel('SOME_STATUS'), 'SOME STATUS'));
  });

  group('isTerminalOrderStatus', () {
    test('DELIVERED is terminal', () => expect(isTerminalOrderStatus('DELIVERED'), isTrue));
    test('REJECTED_BY_SELLER is terminal', () => expect(isTerminalOrderStatus('REJECTED_BY_SELLER'), isTrue));
    test('NO_RIDER_AVAILABLE is terminal', () => expect(isTerminalOrderStatus('NO_RIDER_AVAILABLE'), isTrue));
    test('IN_TRANSIT is not terminal', () => expect(isTerminalOrderStatus('IN_TRANSIT'), isFalse));
    test('PENDING is not terminal', () => expect(isTerminalOrderStatus('PENDING'), isFalse));
  });

  group('stepForStatus', () {
    test('PENDING → step 0', () => expect(stepForStatus('PENDING'), 0));
    test('ACCEPTED_BY_SELLER → step 1', () => expect(stepForStatus('ACCEPTED_BY_SELLER'), 1));
    test('PREPARED_BY_SELLER → step 1', () => expect(stepForStatus('PREPARED_BY_SELLER'), 1));
    test('ASSIGNED_TO_RIDER → step 2', () => expect(stepForStatus('ASSIGNED_TO_RIDER'), 2));
    test('PICKED_UP → step 2', () => expect(stepForStatus('PICKED_UP'), 2));
    test('IN_TRANSIT → step 2', () => expect(stepForStatus('IN_TRANSIT'), 2));
    test('DELIVERED → step 3', () => expect(stepForStatus('DELIVERED'), 3));
  });
}
