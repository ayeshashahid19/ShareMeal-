import '../models/enums.dart';

/// Thrown when an action breaks a business rule. The message is shown as is.
class WorkflowException implements Exception {
  const WorkflowException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The quantities of one donation. Always: available + reserved + delivered
/// equals the donation's total.
///
/// Pure Dart, so it can be tested without Firebase. firestore.rules checks the
/// same arithmetic again on the server.
class FoodStock {
  const FoodStock({
    required this.available,
    required this.reserved,
    required this.delivered,
    required this.status,
  });

  final int available;
  final int reserved;
  final int delivered;
  final DonationStatus status;

  int get total => available + reserved + delivered;

  /// Restaurant approves a request: available -> reserved.
  FoodStock reserve(int quantity) {
    _requirePositive(quantity);
    if (status != DonationStatus.available) {
      throw const WorkflowException('This donation is no longer available.');
    }
    if (quantity > available) {
      throw WorkflowException(
        'Only $available left. This request needs $quantity.',
      );
    }
    final left = available - quantity;
    return FoodStock(
      available: left,
      reserved: reserved + quantity,
      delivered: delivered,
      status: left == 0 ? DonationStatus.reserved : DonationStatus.available,
    );
  }

  /// NGO cancels an approved request: reserved -> available.
  FoodStock release(int quantity) {
    _requireReserved(quantity);
    return FoodStock(
      available: available + quantity,
      reserved: reserved - quantity,
      delivered: delivered,
      status: status == DonationStatus.closed
          ? DonationStatus.closed
          : DonationStatus.available,
    );
  }

  /// NGO confirms receipt: reserved -> delivered.
  FoodStock complete(int quantity) {
    _requireReserved(quantity);
    final stillReserved = reserved - quantity;
    final finished =
        stillReserved == 0 &&
        (available == 0 || status == DonationStatus.closed);
    return FoodStock(
      available: available,
      reserved: stillReserved,
      delivered: delivered + quantity,
      status: finished ? DonationStatus.completed : status,
    );
  }

  void _requirePositive(int quantity) {
    if (quantity <= 0) {
      throw const WorkflowException('Quantity must be more than zero.');
    }
  }

  void _requireReserved(int quantity) {
    _requirePositive(quantity);
    if (quantity > reserved) {
      throw const WorkflowException('This quantity is not reserved.');
    }
  }
}

/// Which status may follow which.
class Workflow {
  const Workflow._();

  static const _request = {
    RequestStatus.pending: {
      RequestStatus.approved,
      RequestStatus.rejected,
      RequestStatus.cancelled,
    },
    RequestStatus.approved: {
      RequestStatus.scheduled,
      RequestStatus.delivery,
      RequestStatus.cancelled,
    },
    RequestStatus.scheduled: {RequestStatus.completed, RequestStatus.cancelled},
    RequestStatus.delivery: {RequestStatus.completed, RequestStatus.cancelled},
    // A withdrawn request may be sent again.
    RequestStatus.cancelled: {RequestStatus.pending},
  };

  static const _delivery = {
    DeliveryStatus.open: {DeliveryStatus.accepted, DeliveryStatus.cancelled},
    DeliveryStatus.accepted: {DeliveryStatus.pickedUp, DeliveryStatus.open},
    DeliveryStatus.pickedUp: {DeliveryStatus.delivered},
    DeliveryStatus.delivered: {DeliveryStatus.verified},
    DeliveryStatus.cancelled: {DeliveryStatus.open},
  };

  static bool canMoveRequest(RequestStatus from, RequestStatus to) =>
      _request[from]?.contains(to) ?? false;

  static bool canMoveDelivery(DeliveryStatus from, DeliveryStatus to) =>
      _delivery[from]?.contains(to) ?? false;

  static void requireRequestMove(RequestStatus from, RequestStatus to) {
    if (!canMoveRequest(from, to)) {
      throw WorkflowException(
        'This request is already "${from.label}". Refresh and try again.',
      );
    }
  }

  static void requireDeliveryMove(DeliveryStatus from, DeliveryStatus to) {
    if (!canMoveDelivery(from, to)) {
      throw WorkflowException('This task is now "${from.label}".');
    }
  }

  static bool isCertificateEligible(
    CertificateKind kind,
    int verifiedDeliveries,
  ) => verifiedDeliveries >= kind.target;
}
