/// One product that cannot be ordered in the requested quantity.
class StockIssue {
  final String name;
  final int requested;
  final int available;

  /// true when the product no longer exists in the store.
  final bool removed;

  const StockIssue({
    required this.name,
    required this.requested,
    required this.available,
    this.removed = false,
  });

  bool get soldOut => removed || available <= 0;

  String get text {
    if (removed) return '$name is no longer available';
    if (available <= 0) return '$name is out of stock';
    return '$name: only $available left';
  }
}

/// Thrown when an order cannot be placed because of stock. The message is
/// safe to show to the customer.
class StockException implements Exception {
  final String message;
  final List<StockIssue> issues;

  const StockException(this.message, [this.issues = const []]);

  factory StockException.fromIssues(List<StockIssue> issues) {
    final String lines = issues.map((i) => i.text).join('\n');
    return StockException('$lines\nWe updated your cart.', issues);
  }

  @override
  String toString() => message;
}