import '../domain/caps.dart';
import '../domain/date_only.dart';
import '../domain/money.dart';
import '../domain/payment_check.dart';
import '../domain/record_type.dart';
import '../format/format.dart';

/// Central wording and text table for the entire application (§1.7, D57, D61).
///
/// Pure Dart (no Flutter imports), isolate-safe for PDF compute() and AndroidAlarmManager isolates.
/// Every user-visible string in the application is declared here.
abstract final class AppText {
  // App Identity & Common Symbols
  static const String appName = 'Money Lending';
  static const String currencySymbol = '₹';
  static const String dateInputPlaceholder = 'DD/MM/YYYY';

  // Navigation Tabs
  static const String tabDashboard = 'Dashboard';
  static const String tabCompactDashboard = 'Home';
  static const String tabLedger = 'Ledger';
  static const String tabBorrowersAndLenders = 'Borrowers & Lenders';
  static const String tabCompactParties = 'Parties';
  static const String tabBorrowers = 'Borrowers';
  static const String tabLenders = 'Lenders';
  static const String tabReports = 'Reports';
  static const String tabSettings = 'Settings';

  // Actions
  static const String actionSave = 'Save';
  static const String actionCancel = 'Cancel';
  static const String actionDelete = 'Delete';
  static const String actionDiscard = 'Discard';
  static const String actionKeepEditing = 'Keep editing';
  static const String actionSettle = 'Settle';
  static const String actionAddPayment = 'Add Payment';
  static const String actionNewRecord = 'New Record';
  static const String actionExportPdf = 'Export PDF';
  static const String actionRestore = 'Restore';
  static const String actionConfirm = 'Confirm';

  // Shared UI Controls
  static const String statusActive = 'Active';
  static const String statusSettled = 'Settled';
  static const String selectAnOption = 'Select an option';
  static const String searchOptionsHint = 'Search options';
  static const String noMatchingOptions = 'No matching options found.';
  static String formatTypeWordToConfirm(String word) => 'Type $word to confirm';

  // Dialogs & Confirmations
  static const String dialogDiscardChangesTitle = 'Discard changes?';
  static const String dialogDiscardChangesMessage =
      'You have unsaved changes. Are you sure you want to discard them?';
  static const String dialogDeleteRecordTitle = 'Delete Record';
  static const String dialogDeleteRecordMessage =
      'Are you sure you want to delete this record? This action cannot be undone.';
  static const String dialogWriteOffTitle = 'Write Off Record';
  static const String dialogWriteOffMessage =
      'Are you sure you want to write off this record?';

  // Validation & Error Messages
  static const String errorInvalidDate = 'Invalid date';
  static const String errorFutureDate = 'Date cannot be in the future';
  static const String errorUnsupportedPhotoFormat =
      'Unsupported photo format. Use JPEG or PNG.';
  static const String errorPhotoTooLarge =
      'Photo is too large (over 40 megapixels). Use a smaller photo.';
  static const String errorPhotoSizeLimit =
      'Photo exceeds 25 MB limit. Use a smaller photo.';
  static const String errorRequiredField = 'This field is required';

  static String errorDateAfter(String maxDate) => 'Date cannot be after $maxDate';
  static String errorDateBefore(String minDate) => 'Date cannot be before $minDate';

  // Empty States
  static const String emptyDashboard = 'No active records';
  static const String emptyLedger = 'No records found';
  static const String emptyBorrowers = 'No borrowers found';
  static const String emptyLenders = 'No lenders found';
  static const String emptyReports = 'No report data available';

  // J.3 Payment Messages & Banners
  static const String bannerFullySettled = 'Fully settled by existing payments';
  static const String bannerRefundIssued = 'Refund issued to borrower';
  static const String bannerBackupReminder =
      'Backup recommended: you have unbacked-up records.';
  static const String badgeWrittenOffAtSettlement = 'Written off at settlement';
  static const String emptyValueDash = '—';

  static String displayOptionalValue(String? value) {
    if (value == null || value.trim().isEmpty) return emptyValueDash;
    return value.trim();
  }

  static String formatRefundBeforePayment(DateOnly firstNegativeDate) =>
      'This refund would leave the total paid below zero on ${formatDate(firstNegativeDate)}. Choose a date on or after the payment it refunds.';

  // Step 5 — Dashboard, Ledger, Borrowers, Item Rates
  static const String dashboardRateManagementTitle = 'Rate Management';
  static const String dashboardCollectionsTitle = 'Collection Alerts';
  static const String dashboardBorrowersTitle = 'Borrowers';
  static const String dashboardLendersTitle = 'Lenders';
  static const String dashboardBorrowersSubtitle = 'Money lent';
  static const String dashboardLendersSubtitle = 'Money borrowed';
  static const String dashboardNetInterestLabel = 'Net interest (accrued)';
  static const String allRecordsSafeToday = 'All records safe today';
  static const String contactBorrowerNow = 'Contact borrower now.';
  static const String noCollateralChip = 'No collateral';
  static const String lendToBorrower = 'Lend to a Borrower';
  static const String borrowFromLender = 'Borrow from a Lender';
  static const String selectARecord = 'Select a record';
  static const String errorRateMustBePositive = 'Rate must be greater than zero';
  static const String errorCategoryNameBlank = 'Category name cannot be blank';
  static const String errorCategoryAlreadyExists = 'Category already exists';
  static const String emptyItemCategories = 'No item categories yet';
  static const String addFirstRatePrompt = 'Add an item rate in Settings';
  static const String photoTake = 'Take photo';
  static const String photoChooseFromStorage = 'Choose from storage';
  static const String photoRemove = 'Remove photo';
  static const String borrowerPhotoConsentNotice =
      'Borrower photos are personal data. Tell the borrower and get consent before taking one.';
  static const String errorMaxItemPhotos = 'At most 5 photos per item';
  static const String dialogRemovePaidItemPhotoTitle = 'Remove item photo?';
  static const String dialogRemovePaidItemPhotoMessage =
      'This record already has payments. Collateral photos are evidence of the item’s condition at lending. Remove this photo?';
  static const String photoCannotBeShown = 'Photo cannot be shown';
  static const String photoViewerLockedMessage =
      'App locked — unlock to view photo';

  static String formatRiskSummary(int count, Money totalExposure) {
    final unit = count == 1 ? 'record' : 'records';
    return '$count $unit at risk today · ${formatCurrency(totalExposure)} total exposure';
  }

  static String formatRateMissingChip(String category) =>
      'Rate missing for $category';

  static String formatStaleRatesBanner(DateOnly oldestDate) =>
      "Some rates were last updated on ${formatDate(oldestDate)}. Update today's rates for accurate alerts.";

  static String formatOverdueBanner(int count) => count == 1
      ? '1 overdue record · View Overdue report'
      : '$count overdue records · View Overdue report';

  // Step 6 — Add / Edit Record (Entry) & FIX-ITEM-FORM-1
  static const String partyLockedHint =
      'The party cannot be changed once payments exist. Delete the payments first, or delete the record.';
  static const String dateLockedHint = 'Date is locked once payments are recorded';
  static const String noEndDateLabel = 'No end date';
  static const String errorEndDateBeforeStart =
      'End date cannot be before start date';
  static const String errorSpanExceeds600Months = 'Span cannot exceed 600 months';
  static const String errorInterestRateRange =
      'Rate must be between 0 and 100% a month';
  static const String errorUseAtMost2Decimals = 'Use at most 2 decimals';
  static const String errorUseAtMost3Decimals = 'Use at most 3 decimals';
  static const String errorWeightMustBePositive =
      'Weight must be greater than zero';
  static const String errorWeightExceedsCap = 'Weight cannot exceed 10,000 g';
  static const String errorPurityRange = 'Purity must be between 0 and 100';
  static const String errorLendPercentRange =
      'Lend % must be between 0 and 100';
  static const String emptyRatesLinkLabel = 'Add a rate first';
  static const String chipCurrentlyPledgedOut = 'Currently pledged out';
  static const String chipOutOnPledge = 'Out on pledge';
  static const String actionNewBorrower = '+ New borrower';
  static const String actionNewLender = '+ New lender';
  static const String emptyLinkedActiveBorrowerRecords =
      'No active Borrower records available to link';
  static const String errorRecordChangedConcurrently =
      'This record was updated elsewhere. Reload and try again.';

  static String get errorPrincipalExceedsCap =>
      'Amount cannot exceed ${formatCurrency(LedgerCaps.maxPrincipal)}';
  static String get errorItemRateExceedsCap =>
      'Rate cannot exceed ${formatCurrency(LedgerCaps.maxItemRatePerGram)} per gram';
  static String get errorPaymentExceedsCap =>
      'Amount cannot exceed ${formatCurrency(LedgerCaps.maxPayment)}';

  static String formatCannotBeBefore(DateOnly d) =>
      'Cannot be before ${formatDate(d)}';
  static String formatCannotBeAfter(DateOnly d) =>
      'Cannot be after ${formatDate(d)}';
  static String formatNoRateRecordedFallback(DateOnly start) =>
      'No rate recorded for ${formatDate(start)} — today’s rate was used; change it if it was different';
  static String formatInterestStopsOn(DateOnly date) =>
      'Interest stops on ${formatDate(date)}';
  static String formatRecalculatesSplits(int count) {
    final unit = count == 1 ? 'payment split' : 'payment splits';
    return 'This recalculates $count $unit. Statements already issued will no longer match.';
  }

  static String formatRepledgedFrom(String source, String borrower) =>
      'Re-pledged from $source ($borrower)';

  // Step 7 — Borrowers, Lenders, Financials Breakdown, Payments, Settle, Reopen, Delete
  static const String profitInterim = 'Interim Profit';
  static const String profitNet = 'Net Profit';
  static const String financialsTotalLifetime = 'Total (amount + interest)';
  static const String financialsTotalCollateralToday =
      'Total collateral value today';
  static const String exportStatementPdf = 'Export statement (PDF)';
  static const String actionDeleteBorrower = 'Delete borrower';
  static const String actionDeleteLender = 'Delete lender';
  static const String actionReopen = 'Reopen';
  static const String paymentNotPositive = 'Enter an amount greater than zero.';
  static const String paymentTooManyDecimals =
      'Amount can have at most 2 decimal places.';
  static const String paymentInFuture = 'Cannot be in the future.';

  static String get paymentTooLarge =>
      'Amount cannot exceed ${formatCurrency(LedgerCaps.maxPayment)}.';

  static String formatPaymentBeforeStart(DateOnly startDate) =>
      'Cannot be before ${formatDate(startDate)}.';

  static String formatPaymentRefundTooLarge(Money over) =>
      'Refund cannot exceed the overpaid amount (${formatCurrency(over)}).';

  static String formatPaymentOverpays(Money excess, DateOnly onDate) =>
      'Payments in date order would exceed the amount owed on ${formatDate(onDate)} by ${formatCurrency(excess)}. Reduce the amount or check the date.';

  static String? paymentCheckMessage(
    PaymentCheckResult result, {
    required DateOnly startDate,
  }) {
    switch (result.check) {
      case PaymentCheck.ok:
        return null;
      case PaymentCheck.notPositive:
        return paymentNotPositive;
      case PaymentCheck.tooManyDecimals:
        return paymentTooManyDecimals;
      case PaymentCheck.tooLarge:
        return paymentTooLarge;
      case PaymentCheck.beforeStart:
        return formatPaymentBeforeStart(startDate);
      case PaymentCheck.inFuture:
        return paymentInFuture;
      case PaymentCheck.overpays:
        final excess = result.excess ?? Money.zero;
        final onDate = result.onDate ?? startDate;
        return formatPaymentOverpays(excess, onDate);
      case PaymentCheck.refundTooLarge:
        return formatPaymentRefundTooLarge(result.over ?? Money.zero);
      case PaymentCheck.refundBeforePayment:
        return formatRefundBeforePayment(result.onDate ?? startDate);
    }
  }

  static String formatSettleWriteOffConfirmation(Money unpaidAmount) =>
      '${formatCurrency(unpaidAmount)} is still unpaid. Settling closes this record and writes that amount off. Settle anyway?';

  static String formatInterestPerMonth(
    int interestRateBp,
    Money monthlyInterest,
  ) =>
      'Interest: ${formatRate(interestRateBp)}%/month (${formatCurrency(monthlyInterest)} per month)';

  static String formatHalfMonthsDuration(int halfMonths) {
    final safe = halfMonths < 0 ? 0 : halfMonths;
    final wholeMonths = safe ~/ 2;
    final hasHalf = safe.isOdd;
    final numLabel = hasHalf ? '$wholeMonths.5' : '$wholeMonths';
    final isOne = !hasHalf && wholeMonths == 1;
    return '$numLabel ${isOne ? 'month' : 'months'}';
  }

  static String formatRecordInterestSummary({
    required int interestRateBp,
    required Money monthlyInterest,
    required String interestLabel,
    required Money totalInterest,
  }) =>
      '${formatRate(interestRateBp)}%/month (${formatCurrency(monthlyInterest)}/mo) · $interestLabel: ${formatCurrency(totalInterest)}';

  static String formatDeleteRecordConfirmation(
    int paymentCount,
    int linkedCount,
  ) {
    final pUnit = paymentCount == 1 ? 'payment' : 'payments';
    final lUnit = linkedCount == 1 ? 'linked record' : 'linked records';
    return 'This record has $paymentCount $pUnit and $linkedCount $lUnit. Deleting it permanently removes them, and their numbers will not be reused.';
  }

  static String formatConfirmDeleteParty(String name, String displayId) =>
      'Delete $name ($displayId)? This cannot be undone.';

  static String formatBorrowerHasRecords(int count) =>
      'This borrower still has $count ${count == 1 ? 'record' : 'records'}. Delete them first.';

  static String formatLenderHasRecords(int count) =>
      'This lender still has $count ${count == 1 ? 'record' : 'records'}. Delete them first.';

  // D67 — Payment optional note & D70 — Settlement receipt CTA
  static const String paymentNoteLabel = 'Note (optional)';
  static const String paymentNoteHint = 'Optional note (up to 200 characters)';
  static const String errorPaymentNoteTooLong =
      'Note cannot exceed 200 characters';
  static const String recordSettledMessage = 'Record settled';
  static const String actionPrintReceipt = 'Print receipt';
  static const String actionSettlementReceiptPdf = 'Settlement receipt (PDF)';

  static String formatReopenRecordDialog(String transactionId) =>
      'Reopen $transactionId? Interest will run again from the start date until you settle it again.';

  static String formatPaymentRefundDependency(DateOnly onDate) =>
      'This payment cannot be deleted: the refund dated ${formatDate(onDate)} depends on it. Delete the refund first.';

  // Step 8 — Reports Screen (5 sub-tabs, R66-10, R66-13, D22, D51)
  static const String reportTabOverview = 'Overview';
  static const String reportTabMonthly = 'Monthly';
  static const String reportTabOverdue = 'Overdue';
  static const String reportTabBorrowers = 'Borrowers';
  static const String reportTabLenders = 'Lenders';
  static const String reportMonthlyInterestReceived = 'Interest Received';
  static const String reportMonthlyInterestPaid = 'Interest Paid';
  static const String reportMonthlyNetInterestCash = 'Net interest (cash)';
  static const String overdueBadgeNoActivity = 'No payment activity in 30+ days';
  static const String overdueBadgeCollateralBreached =
      'Collateral value below amount owed';
  static const String overdueBadgeCollateralProjected =
      'Projected overdue within 2 months';
  static const String emptyOverdue = 'No overdue records';
  static const String reportExportAllBorrowersPdf =
      'Export all Borrowers (PDF)';
  static const String reportExportAllLendersPdf = 'Export all Lenders (PDF)';
  static const String lenderTypeIndividual = 'Individual';
  static const String lenderTypeInstitution = 'Institution';

  static String formatCollateralNotChecked(Iterable<String> categories) =>
      'Collateral not checked for ${categories.join(', ')}';

  // Step 9 — PDF Generation (R63-10, R66-5, R66-13, R69-5, FIX-TIMESTAMP-PDF-1)
  static const String pdfBorrowerStatementTitle = 'Borrower Statement';
  static const String pdfLenderStatementTitle = 'Lender Statement';
  static const String pdfAllBorrowersReportTitle = 'All Borrowers Report';
  static const String pdfAllLendersReportTitle = 'All Lenders Report';
  static const String pdfGeneratedOnLabel = 'Generated on';
  static const String pdfBorrowerInfoTitle = 'Borrower info';
  static const String pdfLenderInfoTitle = 'Lender info';
  static const String pdfNameLabel = 'Name';
  static const String pdfPhoneLabel = 'Phone';
  static const String pdfAddressLabel = 'Address';
  static const String pdfBorrowerIdLabel = 'Borrower ID';
  static const String pdfLenderIdLabel = 'Lender ID';
  static const String pdfLenderTypeLabel = 'Lender Type';
  static const String pdfInstitutionDetailsLabel = 'Institution Details';
  static const String pdfActiveRecordsSection = 'Active Records';
  static const String pdfSettledRecordsSection = 'Settled Records';
  static const String pdfNoActiveRecords = 'No active records';
  static const String pdfNoSettledRecords = 'No settled records';
  static const String pdfRecordIdLabel = 'Transaction ID';
  static const String pdfInterestRateLabel = 'Interest Rate';
  static const String pdfRatePerMonthSuffix = '%/month';
  static const String pdfEndDateLabel = 'End Date';
  static const String pdfSettledDateLabel = 'Settled Date';
  static const String pdfWrittenOffLabel = 'Written Off';
  static const String pdfCollateralItemsLabel = 'Collateral Items';
  static const String pdfPaymentsLabel = 'Payments';
  static const String pdfNoPayments = 'No payments recorded';
  static const String pdfColItem = 'Item';
  static const String pdfColCategory = 'Category';
  static const String pdfColDetails = 'Details';
  static const String pdfColDate = 'Date';
  static const String pdfColPaymentId = 'Payment ID';
  static const String pdfColAmount = 'Amount';
  static const String pdfColInterestPortion = 'Interest Portion';
  static const String pdfColPrincipalPortion = 'Principal Portion';
  static const String pdfColBorrowerName = 'Borrower Name';
  static const String pdfColBorrowerId = 'Borrower ID';
  static const String pdfColLenderName = 'Lender Name';
  static const String pdfColLenderId = 'Lender ID';
  static const String pdfColLenderType = 'Lender Type';
  static const String pdfColActiveRecords = 'Active Records';
  static const String pdfColTotalPrincipalLent = 'Total Principal Lent';
  static const String pdfColTotalInterestAccrued = 'Total Interest Accrued';
  static const String pdfColTotalDueToYou = 'Total Due to You';
  static const String pdfColTotalPrincipalBorrowed = 'Total Principal Borrowed';
  static const String pdfColTotalInterestPayable = 'Total Interest Payable';
  static const String pdfColTotalDueToLender = 'Total Due to Lender';
  static const String pdfColOverdueFlag = 'Overdue Flag';
  static const String pdfOverdueYes = 'Yes';
  static const String pdfSummaryFooterTitle = 'Summary (Active Records Only)';
  static const String pdfGrandTotalLabel = 'Grand Total';
  static const String pdfFooterPartiesLabel = 'Parties';
  static const String pdfFooterActiveRecordsLabel = 'Active records';
  static const String pdfSubjectStatementPrefix = 'Statement';
  static const String pdfGeneratingLabel = 'Generating PDF...';
  static const String pdfSavedTitle = 'PDF Saved';
  static const String pdfOpenAction = 'Open';
  static const String pdfCloseAction = 'Close';
  static const String pdfShareUnsupportedError =
      'Unable to open PDF viewer on this device.';

  static String formatPdfStatementSubject(String name) =>
      '$pdfSubjectStatementPrefix — $name';

  static String formatPdfSavedMessage(String path) => 'Saved to $path';

  // D70 — Settlement and Collateral Return Receipt
  static const String pdfBorrowerReceiptTitle =
      'Settlement and Collateral Return Receipt';
  static const String pdfLenderReceiptTitle =
      'Settlement and Collateral Return Acknowledgement';
  static const String pdfSettledOnLabel = 'Settled on';
  static const String pdfColNo = 'No.';
  static const String pdfColDescription = 'Description';
  static const String pdfColWeight = 'Weight';
  static const String pdfColPurity = 'Purity';
  static const String pdfItemsCountLabel = 'Total items';
  static const String pdfSignatureBorrower = 'Signature of Borrower';
  static const String pdfSignatureLender = 'Signature of Lender';
  static const String pdfSignatureDateLabel = 'Date';
  static const String pdfSubjectReceiptPrefix = 'Settlement receipt';

  static String formatPdfAuthorisedSignature(String businessName) =>
      'Authorised signature — $businessName';

  static String formatPdfReceiptSubject(String name) =>
      '$pdfSubjectReceiptPrefix — $name';

  static String formatSettlementReceiptDeclaration({
    required RecordType recordType,
    required String partyName,
    required String partyDisplayId,
    required String transactionId,
    required String businessName,
    required bool hasItems,
  }) {
    final biz = businessName.trim().isEmpty ? appName : businessName.trim();
    if (recordType == RecordType.borrower) {
      final itemsClause = hasItems
          ? ' and that I have received back, in full and in good condition, all the items listed above'
          : '';
      return 'I, $partyName ($partyDisplayId), confirm that record $transactionId with $biz is settled as shown above$itemsClause. '
          'I have no further claim against $biz in respect of this record.';
    }
    final itemsClause = hasItems
        ? ' and that I have returned to $biz, in full and in good condition, all the items listed above'
        : '';
    return 'I, $partyName ($partyDisplayId), confirm that record $transactionId with $biz is settled as shown above$itemsClause. '
        'I have no further claim against $biz in respect of this record.';
  }

  // Step 11 — Overdue & Overshoot Notifications (counts-only default vs detailed)
  static const String notifChannelAlertsName = 'Overdue & Collateral Alerts';
  static const String notifChannelOvershootName = 'Collateral Overshoot Alerts';
  static const String notifChannelBackupName = 'Automatic Backups';
  static const String notifChannelBackupFailedName = 'Backup Failures';

  static const String notifOverdueTitle = 'Overdue records';
  static const String notifOvershootTitle = 'Collateral overshoot alert';
  static const String notifBackupTitle = 'Money Lending Backup';

  static const String exactAlarmDialogTitle = 'Allow exact 10:00 AM reminders';
  static const String exactAlarmDialogMessage =
      'Precise 10:00 AM daily overdue reminders need the exact-alarm permission. '
      'Without it, Android may delay reminders.';
  static const String exactAlarmOpenSettings = 'Open settings';

  static String formatNotifOverdueCountsBody(int count) =>
      count == 1 ? '1 overdue record' : '$count overdue records';

  static String formatNotifOvershootCountsBody(int count) => count == 1
      ? '1 record projected to exceed collateral value'
      : '$count records projected to exceed collateral value';

  static String formatNotifOverdueDetailBody({
    required String partyName,
    required String transactionId,
    required Money totalDue,
  }) =>
      '$partyName ($transactionId) · Due ${formatCurrency(totalDue)}';

  static String formatNotifOvershootDetailBody({
    required String partyName,
    required String transactionId,
    required Money projectedOutstanding,
  }) =>
      '$partyName ($transactionId) · Projected due ${formatCurrency(projectedOutstanding)}';

  // D65 — Automatic backup notifications
  static String formatBackupSavedNotification(String dateTimeText) =>
      'Backup saved · $dateTimeText · Documents/MoneyLending';
  static String formatBackupFailedNotification(String reason) =>
      'Backup failed: $reason. Tap to fix.';

  // Step 10 — Settings, JSON Backup/Restore, App Lock & Notifications (R67-8, R67-9, R612-4)
  static const String noBackupFolderSet = 'No backup folder set';
  static const String backupFolderInsideAppError =
      'Choose a folder outside the app: uninstalling the app would delete it.';
  static const String backupUnencryptedJsonNotice =
      'This file contains all borrower and loan data and is not encrypted. Store it somewhere safe.';
  static const String backupFolderFirstTimeNotice =
      'Backups include borrower and collateral photos and are not encrypted. If you choose a cloud-synced folder, unencrypted data and photos will be uploaded to that cloud.';
  static const String futureBackupVersionError =
      'This backup was created by a newer version of MoneyLending. Please update the app before importing.';
  static const String importReplacesAllWarning =
      'This replaces all data on this device';
  static const String crossDeviceTransferNote =
      'Cross-device transfer (Android ↔ Windows) works by exporting a backup and importing it here as replace-all. There is no merge or live sync — the last import wins.';
  static const String clearAllDataTitle = 'Clear all data';
  static const String clearAllDataConfirmMessage =
      'This permanently deletes all borrowers, lenders, records, payments, audit log entries, retired IDs, and local photos. '
      'Your business info and settings, item rates, app lock (PIN), and your backup folder (MoneyLending) and its files are kept. '
      'Numbering restarts at 01, all safety copies are deleted, and the last restore can no longer be undone. '
      'Type DELETE to confirm.';
  static const String resetAppTitle = 'Reset app';
  static const String resetAppConfirmMessage =
      'This erases everything on this device: ledger data, audit log, retired IDs, business info and settings, item rates, the PIN, safety copies, last backup time, and all local photos, returning the app to first run. '
      'Your backup folder (MoneyLending) and its files are kept. Numbering restarts at 01. '
      'Type RESET to confirm.';
  static const String notificationDetailCountsOnly = 'Counts only';
  static const String notificationDetailNamesAmounts =
      'Show names and amounts';
  static const String actionBackUpNow = 'Back up now';
  static const String actionExportDataOnly =
      'Data only (.json, no photos)';
  static const String actionRestoreFromFolder = 'Restore from backup folder';
  static const String actionImportBackupFile = 'Import JSON backup file';
  static const String actionUndoLastRestore = 'Undo last restore';
  static const String appLockEnterPinToTurnOff =
      'Enter current PIN to turn off app lock';
  static const String appLockPinLengthError =
      'PIN must be 4 to 8 digits.';

  // Canonical message table for architecture check
  static const List<String> messageTable = [
    appName,
    tabBorrowersAndLenders,
    dialogDiscardChangesTitle,
    dialogDiscardChangesMessage,
    dialogDeleteRecordTitle,
    dialogDeleteRecordMessage,
    dialogWriteOffTitle,
    dialogWriteOffMessage,
    errorInvalidDate,
    errorFutureDate,
    errorUnsupportedPhotoFormat,
    errorPhotoTooLarge,
    errorPhotoSizeLimit,
    errorRequiredField,
    bannerFullySettled,
    bannerRefundIssued,
    bannerBackupReminder,
    badgeWrittenOffAtSettlement,
    allRecordsSafeToday,
    contactBorrowerNow,
    noCollateralChip,
    lendToBorrower,
    borrowFromLender,
    selectARecord,
    errorRateMustBePositive,
    errorCategoryNameBlank,
    errorCategoryAlreadyExists,
    photoTake,
    photoChooseFromStorage,
    photoRemove,
    borrowerPhotoConsentNotice,
    errorMaxItemPhotos,
    dialogRemovePaidItemPhotoTitle,
    dialogRemovePaidItemPhotoMessage,
    partyLockedHint,
    dateLockedHint,
    noEndDateLabel,
    errorEndDateBeforeStart,
    errorSpanExceeds600Months,
    errorInterestRateRange,
    errorUseAtMost2Decimals,
    errorUseAtMost3Decimals,
    errorWeightMustBePositive,
    errorWeightExceedsCap,
    errorPurityRange,
    errorLendPercentRange,
    emptyRatesLinkLabel,
    chipCurrentlyPledgedOut,
    chipOutOnPledge,
    actionNewBorrower,
    actionNewLender,
    emptyLinkedActiveBorrowerRecords,
    errorRecordChangedConcurrently,
    profitInterim,
    profitNet,
    financialsTotalLifetime,
    financialsTotalCollateralToday,
    exportStatementPdf,
    actionDeleteBorrower,
    actionDeleteLender,
    actionReopen,
    paymentNotPositive,
    paymentTooManyDecimals,
    paymentInFuture,
    reportTabOverview,
    reportTabMonthly,
    reportTabOverdue,
    reportTabBorrowers,
    reportTabLenders,
    reportMonthlyInterestReceived,
    reportMonthlyInterestPaid,
    reportMonthlyNetInterestCash,
    overdueBadgeNoActivity,
    overdueBadgeCollateralBreached,
    overdueBadgeCollateralProjected,
    emptyOverdue,
    reportExportAllBorrowersPdf,
    reportExportAllLendersPdf,
    lenderTypeIndividual,
    lenderTypeInstitution,
    pdfBorrowerStatementTitle,
    pdfLenderStatementTitle,
    pdfAllBorrowersReportTitle,
    pdfAllLendersReportTitle,
    pdfGeneratedOnLabel,
    pdfBorrowerInfoTitle,
    pdfLenderInfoTitle,
    pdfNameLabel,
    pdfPhoneLabel,
    pdfAddressLabel,
    pdfBorrowerIdLabel,
    pdfLenderIdLabel,
    pdfLenderTypeLabel,
    pdfInstitutionDetailsLabel,
    pdfActiveRecordsSection,
    pdfSettledRecordsSection,
    pdfNoActiveRecords,
    pdfNoSettledRecords,
    pdfRecordIdLabel,
    pdfInterestRateLabel,
    pdfRatePerMonthSuffix,
    pdfEndDateLabel,
    pdfSettledDateLabel,
    pdfWrittenOffLabel,
    pdfCollateralItemsLabel,
    pdfPaymentsLabel,
    pdfNoPayments,
    pdfColItem,
    pdfColCategory,
    pdfColDetails,
    pdfColDate,
    pdfColPaymentId,
    pdfColAmount,
    pdfColInterestPortion,
    pdfColPrincipalPortion,
    pdfColBorrowerName,
    pdfColBorrowerId,
    pdfColLenderName,
    pdfColLenderId,
    pdfColLenderType,
    pdfColActiveRecords,
    pdfColTotalPrincipalLent,
    pdfColTotalInterestAccrued,
    pdfColTotalDueToYou,
    pdfColTotalPrincipalBorrowed,
    pdfColTotalInterestPayable,
    pdfColTotalDueToLender,
    pdfColOverdueFlag,
    pdfOverdueYes,
    pdfSummaryFooterTitle,
    pdfGrandTotalLabel,
    pdfFooterPartiesLabel,
    pdfFooterActiveRecordsLabel,
    pdfSubjectStatementPrefix,
    pdfGeneratingLabel,
    pdfSavedTitle,
    pdfOpenAction,
    pdfCloseAction,
    pdfShareUnsupportedError,
    noBackupFolderSet,
    backupFolderInsideAppError,
    backupUnencryptedJsonNotice,
    backupFolderFirstTimeNotice,
    futureBackupVersionError,
    importReplacesAllWarning,
    crossDeviceTransferNote,
    clearAllDataTitle,
    clearAllDataConfirmMessage,
    resetAppTitle,
    resetAppConfirmMessage,
    notificationDetailCountsOnly,
    notificationDetailNamesAmounts,
    actionBackUpNow,
    actionExportDataOnly,
    actionRestoreFromFolder,
    actionImportBackupFile,
    actionUndoLastRestore,
    appLockEnterPinToTurnOff,
    appLockPinLengthError,
    recordSettledMessage,
    actionPrintReceipt,
    actionSettlementReceiptPdf,
    pdfBorrowerReceiptTitle,
    pdfLenderReceiptTitle,
    pdfSignatureBorrower,
    pdfSignatureLender,
    errorPaymentNoteTooLong,
    photoCannotBeShown,
    notifChannelAlertsName,
    notifChannelOvershootName,
    notifChannelBackupName,
    notifChannelBackupFailedName,
    notifOverdueTitle,
    notifOvershootTitle,
    notifBackupTitle,
    exactAlarmDialogTitle,
    exactAlarmDialogMessage,
    exactAlarmOpenSettings,
  ];
}

/// Dynamic record labels based on party type and financial figures (§1.6, §1.7, §3, FIX-RECORDLABELS-DEF-1).
///
/// Contains nine fields with Borrower vs Lender record wording.
class RecordLabels {
  final String amountLabel;
  final String receivedLabel;
  final String totalDueLabel;
  final String interestLabel;
  final String refundBannerLabel;
  final String refundToggleLabel;
  final String settleRefundLabel;
  final String typeLabel;
  final String dateLabel;

  const RecordLabels({
    required this.amountLabel,
    required this.receivedLabel,
    required this.totalDueLabel,
    required this.interestLabel,
    required this.refundBannerLabel,
    required this.refundToggleLabel,
    required this.settleRefundLabel,
    required this.typeLabel,
    required this.dateLabel,
  });

  /// Factory constructing labels for [RecordType.borrower] vs [RecordType.lender].
  factory RecordLabels.forType(RecordType type) {
    if (type == RecordType.borrower) {
      return const RecordLabels(
        amountLabel: 'Amount lent',
        receivedLabel: 'Amount received',
        totalDueLabel: 'Total due today',
        interestLabel: 'Total interest accrued',
        refundBannerLabel: 'Refund due to borrower',
        refundToggleLabel: 'Refund',
        settleRefundLabel: 'A refund of {amount} is due to the borrower. Record the refund first.',
        typeLabel: 'Lent to Borrower',
        dateLabel: 'Date lent',
      );
    } else {
      return const RecordLabels(
        amountLabel: 'Amount borrowed',
        receivedLabel: 'Amount paid',
        totalDueLabel: 'Total due to lender today',
        interestLabel: 'Interest payable',
        refundBannerLabel: 'Refund due from lender',
        refundToggleLabel: 'Refund received',
        settleRefundLabel: 'A refund of {amount} is due from the lender. Record the refund first.',
        typeLabel: 'Borrowed from Lender',
        dateLabel: 'Date borrowed',
      );
    }
  }

  /// Helper to replace `{amount}` placeholder in [settleRefundLabel] using formatted currency.
  String formatSettleRefund(Money amount) =>
      settleRefundLabel.replaceAll('{amount}', formatCurrency(amount));

  static String formattedMoney(Money amount) => formatCurrency(amount);
  static String formattedDate(Object date) => formatDate(date);
}
