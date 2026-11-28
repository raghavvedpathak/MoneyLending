import '../engine/ledger_engine.dart';

/// §1.1 Hard caps & limits validated in the UI, the repositories, and the importer.
abstract final class LedgerCaps {
  /// Maximum principal for a loan: ₹100 crore = 100 * 10^7 rupees = 10^9 rupees = 10^11 paise.
  static const int maxPrincipalPaise = 100000000000;
  static const Money maxPrincipal = Money(maxPrincipalPaise);

  /// Maximum payment amount: ₹100 crore (10^11 paise).
  static const int maxPaymentPaise = 100000000000;
  static const Money maxPayment = Money(maxPaymentPaise);

  /// Maximum interest rate: 100% per month = 10,000 basis points (bp).
  static const int maxInterestRateBp = 10000;

  /// Maximum loan or accrual span: 600 months (1,200 half-months).
  static const int maxLoanMonths = 600;
  static const int maxLoanHalfMonths = 1200;

  /// Maximum collateral item weight: 10 kg = 10,000 g = 10,000,000 mg.
  static const int maxItemWeightMg = 10000000;

  /// Maximum collateral item rate: ₹1,00,000 per gram = 10,000,000 paise per gram.
  static const int maxItemRatePerGramPaise = 10000000;
  static const Money maxItemRatePerGram = Money(maxItemRatePerGramPaise);

  /// Worst case interest numerator:
  /// principalPaise (10^11) * rateBp (10,000) * halfMonths (1,200) = 1.2 * 10^18.
  static const int worstCaseInterestNumerator = 1200000000000000000;

  /// Worst case item value numerator:
  /// weightMg (10^7) * ratePaisePerGram (10^7) * purity/lendBp (10,000) = 10^18.
  static const int worstCaseItemValueNumerator = 1000000000000000000;
}

/// §1.1 Photo and media caps (D32, R63-5, D40, R61-3).
abstract final class PhotoCaps {
  /// At most 1 photo per borrower.
  static const int maxPhotosPerBorrower = 1;

  /// Up to 5 photos per collateral item.
  static const int maxPhotosPerCollateralItem = 5;

  /// A picked file at most 25 MB.
  static const int maxFileSizeBytes = 25 * 1024 * 1024; // 26,214,400 bytes

  /// Stored image is a JPEG of at most 1,600 px on the long edge.
  static const int maxStoredImageLongEdge = 1600;

  /// Stored image thumbnail is 256 px.
  static const int thumbnailSize = 256;

  /// Refused when width * height exceeds 40 megapixels (40,000,000).
  static const int maxPixelCount = 40000000;

  static const String errorPixelCapExceeded =
      'Photo is too large (over 40 megapixels). Use a smaller photo.';

  static const String errorUnsupportedFormat =
      'Unsupported photo format. Use JPEG or PNG.';

  static const String errorMaxPhotosPerItem = 'At most 5 photos per item';
}
