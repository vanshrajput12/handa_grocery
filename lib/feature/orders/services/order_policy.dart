/// Business rules for cancelling an order. One place to change them.
class OrderPolicy {
  const OrderPolicy._();

  /// A customer can cancel only while the order is in one of these statuses.
  /// Once the store starts preparing the order, it is past the cutoff.
  ///
  /// If you change this list, change customerCanCancel() in the Firestore
  /// rules too, or the server will keep refusing the new statuses.
  static const List<String> customerCancellable = [
    'Order Placed',
    'Confirmed',
  ];

  static bool canCustomerCancel(String status) =>
      customerCancellable.contains(status.trim());

  static const String other = 'Other';

  static const List<String> cancelReasons = [
    'Ordered by mistake',
    'Wrong product selected',
    'Delivery taking too long',
    'No longer needed',
    other,
  ];

  /// Why an order can no longer be cancelled.
  static String tooLateMessage(String status) {
    switch (status.trim()) {
      case 'Preparing':
      case 'Ready for Pickup':
        return 'Your order is already being prepared, so it can no longer '
            'be cancelled.';
      case 'Out for Delivery':
        return 'Your order is on its way, so it can no longer be cancelled.';
      case 'Delivered':
        return 'This order has already been delivered.';
      default:
        return 'This order is already $status and can no longer be cancelled.';
    }
  }
}