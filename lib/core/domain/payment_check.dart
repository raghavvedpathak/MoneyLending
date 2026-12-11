import 'date_only.dart';
import 'money.dart';

/// Check codes returned by `checkPaymentInsert` (Step 3, J.3).
enum PaymentCheck {
  ok,
  notPositive,
  tooManyDecimals,
  tooLarge,
  beforeStart,
  inFuture,
  overpays,
  refundTooLarge,
  refundBeforePayment;

  bool get isOk => this == PaymentCheck.ok;
}

/// Result returned by `checkPaymentInsert`.
class PaymentCheckResult {
  const PaymentCheckResult(this.check, {this.onDate, this.excess});

  final PaymentCheck check;
  final DateOnly? onDate;
  final Money? excess;

  /// For [PaymentCheck.refundTooLarge], exposes the current overpaid limit (`over`).
  Money? get over => excess;

  static const PaymentCheckResult ok = PaymentCheckResult(PaymentCheck.ok);
}

/// Check codes returned by `checkPaymentDelete` (D58).
enum PaymentDeleteCheck {
  ok,
  refundDependsOnIt;

  bool get isOk => this == PaymentDeleteCheck.ok;
}

/// Result returned by `checkPaymentDelete` (D58).
class PaymentDeleteResult {
  const PaymentDeleteResult(this.check, {this.onDate});

  final PaymentDeleteCheck check;
  final DateOnly? onDate;

  static const PaymentDeleteResult ok =
      PaymentDeleteResult(PaymentDeleteCheck.ok);
}
