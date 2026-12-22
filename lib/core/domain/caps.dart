import 'money.dart';

/// Built-in item categories always listed first even before a rate is set (Step 4, D81).
const List<String> builtInItemCategories = <String>['Gold', 'Silver'];

/// Default item category on a fresh install or fallback when an imported category is unknown (D81).
const String defaultBuiltInItemCategory = 'Gold';

/// §1.1 Hard caps & limits validated in the UI, repositories, and importer (D10, D68).
abstract final class LedgerCaps {
  /// Maximum principal for a loan: ₹100 crore (10^11 paise).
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

  /// Maximum collateral item rate: ₹1,00,000 per gram = 10,000,000 paise/g (D68).
  static const int maxItemRatePerGramPaise = 10000000;
  static const Money maxItemRatePerGram = Money(maxItemRatePerGramPaise);

  /// Worst-case interest numerator: 10^11 * 10,000 * 1,200 = 1.2 * 10^18.
  static const int worstCaseInterestNumerator = 1200000000000000000;

  /// Worst-case item value numerator: 10^7 * 10^7 * 10,000 = 10^18.
  static const int worstCaseItemValueNumerator = 1000000000000000000;

  /// D105: Max audit rows purged per transaction (exempt from Test 5's `20000` ban).
  static const int auditPurgeBatchSize = 20000;

  /// D92: Single advance and cumulative principal cap (₹100 crore).
  static const int maxAdvancePaise = maxPrincipalPaise;

  /// D107: Max file size for legacy/non-streamed whole-file backup reads (32 MB).
  static const int maxLegacyImportFileBytes = 32 * 1024 * 1024;
}

/// §1.1 Photo and media caps (D32, D40).
/// User-visible error messages live exclusively in `AppText`.
abstract final class PhotoCaps {
  /// At most 1 photo per borrower.
  static const int maxPhotosPerBorrower = 1;

  /// Up to 5 photos per collateral item.
  static const int maxPhotosPerCollateralItem = 5;

  /// A picked file at most 25 MB.
  static const int maxFileSizeBytes = 25 * 1024 * 1024;

  /// Stored image is a JPEG of at most 1,600 px on the long edge.
  static const int maxStoredImageLongEdge = 1600;

  /// Restored backup photo long edge cap (header-only check, D40).
  static const int maxRestoredImageLongEdge = 2048;

  /// Stored image thumbnail is 256 px.
  static const int thumbnailSize = 256;

  /// Refused when width * height exceeds 40 megapixels (40,000,000).
  static const int maxPixelCount = 40000000;
}
