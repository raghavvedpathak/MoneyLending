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
  static const String backupReminderNoFolderMessage =
      'No backup folder set. Choose a backup folder in Settings to keep your ledger and photos safe.';
  static const String actionSetUp = 'Set up';

  static String formatBackupReminderFailed(String reason) =>
      'Last backup failed: $reason';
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
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static const String dashboardCollectionsTitle = 'Collection Alerts';
  static const String dashboardBorrowersTitle = 'Borrowers';
  static const String dashboardLendersTitle = 'Lenders';
  static const String dashboardBorrowersSubtitle = 'Money lent';
  static const String dashboardLendersSubtitle = 'Money borrowed';
  static const String dashboardNetInterestLabel = 'Net interest (accrued)';
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static const String allRecordsSafeToday = 'All records safe today';
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static const String contactBorrowerNow = 'Contact borrower now.';
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static const String noCollateralChip = 'No collateral';
  static const String lendToBorrower = 'Lend to a Borrower';
  static const String borrowFromLender = 'Borrow from a Lender';
  static const String selectARecord = 'Select a record';
  static const String errorRateMustBePositive = 'Rate must be greater than zero';
  static const String errorCategoryNameBlank = 'Category name cannot be blank';
  static const String errorCategoryAlreadyExists = 'Category already exists';
  static const String emptyItemCategories = 'No item categories yet';
  static const String addFirstRatePrompt = 'Add an item rate in Settings';

  // D81 — Built-in categories & default item category
  static const String rateNotSet = 'Rate not set';
  static const String defaultCategoryForNewItems =
      'Default category for new items';
  static const String addCategoryLabel = 'Add category';

  static String formatNoRateForCategoryHint(String category) =>
      'No rate for $category: enter it on the Dashboard or in Settings, or type the rate here';

  // D71 — Unreadable database startup screen (Step 2)
  static const String unreadableDatabaseTitle =
      'The data on this device cannot be opened';
  static const String unreadableDatabaseDescription =
      'The encryption key for this database is missing or does not match the file on disk. '
      'No data or photos have been removed. Try again, or reset this device and restore from Documents/MoneyLending.';
  static const String actionTryAgain = 'Try again';

  // D73 — Rate history audit label
  static const String auditActionRateChange = 'Rate updated';

  // Step 5 — Dashboard & Item Rates labels (D80, D81, Test 12)
  static const String dashboardManageRates = 'Manage';
  static const String dashboardRateManagementSubtitle =
      'Update live market rates per gram';
  static const String ratePerGramLabel = 'Rate (₹/g)';
  static const String actionUpdate = 'Update';
  static const String dashboardBorrowersCaption = 'Money lent · To collect';
  static const String dashboardLendersCaption = 'Money borrowed · To pay';
  static const String dashboardTotalDueLabel = 'Total due';
  static const String dashboardPrincipalLentLabel = 'Principal lent';
  static const String dashboardInterestAccruedLabel = 'Interest accrued';
  static const String dashboardTotalDueLendersLabel = 'Total due to lenders';
  static const String dashboardPrincipalBorrowedLabel = 'Principal borrowed';
  static const String dashboardInterestPayableLabel = 'Interest payable';
  static const String dashboardNetInterestCaption =
      'Earned on lending minus owed on borrowing';
  static const String dashboardEarnedBorrowersLabel = 'Earned (Borrowers)';
  static const String dashboardOwedLendersLabel = 'Owed (Lenders)';
  static const String itemRatesScreenTitle = 'Item Market Rates';
  static const String itemRatesCurrentCategoriesHeading = 'Current Categories';
  static const String itemRatesCategoryNameLabel = 'Category name';
  static const String itemRatesEffectiveDateLabel = 'Effective Date';
  static const String itemRatesAddCategorySubtitle =
      'Create a new collateral item category with today’s per-gram rate';

  static String formatActiveRecordsCount(int count) =>
      'Active records: $count';
  static String formatEffectiveDate(DateOnly date) =>
      'Effective: ${formatDate(date)}';
  static String formatRatePerGram(Money rate) => '${formatCurrency(rate)}/g';
  static String formatUpdateCategoryRateTitle(String category) =>
      'Update $category Rate';

  // Step 5 — Ledger labels (Test 12)
  static const String actionNew = 'New';
  static const String ledgerSearchHint = 'Search party, ID, or TRAN ID';
  static const String sortNewest = 'Newest';
  static const String sortOldest = 'Oldest';
  static const String filterAllTypes = 'All types';
  static const String filterAllStatuses = 'All statuses';
  static const String emptyLedgerSubtitle =
      'No matching records found. Try another filter or add a new record.';
  static const String ledgerTagLent = 'Lent';
  static const String ledgerTagBorrowed = 'Borrowed';
  static const String ledgerSpanOngoing = '→ Ongoing';
  static const String ledgerSpanSettled = '→ Settled';

  static String formatRecordCount(int count) =>
      '$count ${count == 1 ? 'record' : 'records'}';
  static String formatLedgerSpanDate(DateOnly date) => '→ ${formatDate(date)}';
  static String formatLedgerSpanEnds(DateOnly date) =>
      '→ Ends ${formatDate(date)}';
  static String formatLinkedBorrowerSummary(String name, String transactionId) =>
      'Linked borrower: $name · $transactionId';
  static String formatPrincipalSummary(Money amount) =>
      'Principal: ${formatCurrency(amount)}';
  static String formatLedgerInterestLine({
    required int interestRateBp,
    required bool isBorrower,
    required Money totalInterest,
  }) =>
      '${formatRate(interestRateBp)}%/mo · ${isBorrower ? 'Interest' : 'Interest payable'}: ${formatCurrency(totalInterest)}';
  static String formatRecordPlaceholder(String recordId) => 'Record: $recordId';

  // Step 5 & Step 7 — Borrowers & Lenders UI labels (D63, D74, Test 12)
  static const String actionEdit = 'Edit';
  static const String actionOk = 'OK';
  static const String errorGenericTitle = 'Error';
  static const String sortNewestToOldest = 'Newest → Oldest';
  static const String sortOldestToNewest = 'Oldest → Newest';
  static const String borrowerSearchHint = 'Search borrowers or CUST ID';
  static const String lenderSearchHint = 'Search lenders or LEND ID';
  static const String emptyBorrowersSubtitle =
      'Add a borrower to start tracking money lent and collateral.';
  static const String emptyLendersSubtitle =
      'Add an individual or institution lender to track money borrowed.';
  static const String tooltipEditBorrower = 'Edit Borrower';
  static const String tooltipEditLender = 'Edit Lender';
  static const String borrowerDetailTitle = 'Borrower Detail';
  static const String lenderDetailTitle = 'Lender Detail';
  static const String cannotDeleteBorrowerTitle = 'Cannot delete borrower';
  static const String cannotDeleteLenderTitle = 'Cannot delete lender';
  static const String flowMoneyLent = 'MONEY LENT · TO COLLECT';
  static const String flowMoneyBorrowed = 'MONEY BORROWED · TO PAY';
  static const String newBorrowerTitle = 'New Borrower';
  static const String editBorrowerTitle = 'Edit Borrower';
  static const String newLenderTitle = 'New Lender';
  static const String editLenderTitle = 'Edit Lender';
  static const String fieldNameRequired = 'Name *';
  static const String fieldPhoneOptional = 'Phone (optional)';
  static const String fieldAddressOptional = 'Address (optional)';
  static const String fieldInstitutionDetailsRequired = 'Institution details *';
  static const String errorNameBlank = 'Name cannot be blank';
  static const String errorInstitutionDetailsRequired =
      'Institution details are required';

  static String formatBorrowerCount(int count) =>
      '$count ${count == 1 ? 'borrower' : 'borrowers'}';
  static String formatLenderCount(int count) =>
      '$count ${count == 1 ? 'lender' : 'lenders'}';
  static String formatNoBorrowersMatched(String query) =>
      'No borrowers matched "$query".';
  static String formatNoLendersMatched(String query) =>
      'No lenders matched "$query".';
  static String formatPartyDateSingle(DateOnly date) =>
      'Date: ${formatDate(date)}';
  static String formatPartyDateRange(DateOnly latest, DateOnly first) =>
      'Newest: ${formatDate(latest)} · First: ${formatDate(first)}';
  static String formatPartyAddedDate(DateOnly date) =>
      'Added: ${formatDate(date)}';
  static String formatPartyActiveDue(int activeCount, Money due) =>
      '$activeCount active · ${formatCurrency(due)}';
  static String formatBorrowerActiveInterest(Money interest) =>
      'Interest: ${formatCurrency(interest)}';
  static String formatLenderActiveInterest(Money interest) =>
      'Interest payable: ${formatCurrency(interest)}';
  static String formatRecordsHeading(int count) => 'Records ($count)';
  static String formatPartyIdWithPhone(String displayId, String? phone) =>
      phone == null || phone.trim().isEmpty
          ? displayId
          : '$displayId · ${phone.trim()}';
  static String formatPartyAndTransactionId(String name, String txId) =>
      '$name · $txId';
  static String formatBorrowerPlaceholder(String id) => 'Borrower: $id';
  static String formatLenderPlaceholder(String id) => 'Lender: $id';
  static String formatLinkedLenderLine(String summary) =>
      'Linked lender: $summary';
  static String formatLinkedBorrowerLine(String label) =>
      'Linked borrower: $label';
  static String formatRecordDateSpanPrincipal({
    required DateOnly startDate,
    required bool isActive,
    DateOnly? settledDate,
    DateOnly? endDate,
    required Money principal,
  }) {
    final String suffix;
    if (!isActive) {
      suffix = settledDate != null
          ? ' → $statusSettled ${formatDate(settledDate)}'
          : ' → $statusSettled';
    } else if (endDate != null) {
      suffix = ' → Ends ${formatDate(endDate)}';
    } else {
      suffix = ' → Ongoing';
    }
    return '${formatDate(startDate)}$suffix · Principal ${formatCurrency(principal)}';
  }

  static String formatLabelAmount(String label, Money amount) =>
      '$label: ${formatCurrency(amount)}';

  /// Step 7 / D74 deal-level profit badge text for LenderDetailScreen.
  static String formatLenderDealProfit({
    required String label,
    required Money amount,
    required int lenderRecordCount,
  }) {
    final base = '$label: ${formatCurrency(amount)}';
    if (lenderRecordCount > 1) {
      return '$base · ${formatWholeDealLenderCount(lenderRecordCount)}';
    }
    return base;
  }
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

  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static String formatRiskSummary(int count, Money totalExposure) {
    final unit = count == 1 ? 'record' : 'records';
    return '$count $unit at risk today · ${formatCurrency(totalExposure)} total exposure';
  }

  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 6 cleanup')
  static String formatRateMissingChip(String category) =>
      'Rate missing for $category';

  static String formatStaleRatesBanner(DateOnly oldestDate) =>
      'Some rates were last updated on ${formatDate(oldestDate)}. Update today’s rates for accurate overdue checks.';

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

  // D75 — Relink confirmation when changing or removing a Lender record's link
  static String formatRelinkRemoveCopiedItems(String transactionId) =>
      'Remove the items copied from $transactionId? Items you added yourself stay.';

  // Step 6 — Record Entry, Item Sub-Form & Party Picker labels (D75, D81, Test 12)
  static const String itemCategoryLabel = 'Item Category';
  static const String selectCategoryPlaceholder = 'Select category';
  static const String pickerBorrowerLabel = 'Borrower *';
  static const String pickerBorrowerSearchHint =
      'Search borrower name, CUST ID, or phone';
  static const String pickerLenderLabel = 'Lender *';
  static const String pickerLenderSearchHint =
      'Search lender name, LEND ID, or phone';
  static const String actionHide = 'Hide';
  static const String actionChange = 'Change';
  static const String actionSelect = 'Select';
  static const String errorAmountMustBePositive =
      'Amount must be greater than zero';
  static const String errorMax60Chars = 'Maximum 60 characters';
  static const String errorMax200Chars = 'Maximum 200 characters';
  static const String errorRecordNotFound = 'Record not found';

  static String formatCategoryWithRate(String category, Money? rate) =>
      rate != null && rate > Money.zero
          ? '$category (${formatCurrency(rate)}/g)'
          : '$category ($rateNotSet)';

  static String formatActiveCountShort(int count) => '$count active';

  static String formatLinkedRecordStatusError(
    String recordId,
    String actualStatus,
  ) =>
      'Linked record $recordId is $actualStatus and cannot be linked.';

  static String formatRecordStatusMismatchError(String actualStatus) =>
      'This record is $actualStatus and can no longer be edited.';

  // Step 6 — Add/Edit Record Sheet & Item Entry Sub-Form labels (D75, D81, Test 12)
  static const String relinkRemoveItemsTitle = 'Remove copied items?';
  static const String actionRemove = 'Remove';
  static const String actionClear = 'Clear';
  static const String actionAddItem = 'Add item';
  static const String actionUpdateItem = 'Update item';
  static const String recalculateSplitsTitle = 'Recalculate payment splits?';
  static const String actionUpdateAndRecalculate = 'Update & Recalculate';
  static const String recordBorrowerSubtitle =
      'Money you lend against collateral items';
  static const String recordLenderSubtitle = 'Money you borrow from a lender';
  static const String sectionBorrowerTitle = 'Borrower';
  static const String sectionBorrowerSubtitle =
      'Choose who is taking this loan';
  static const String sectionLenderAndLinkTitle = 'Lender & Link';
  static const String sectionLenderAndLinkSubtitle =
      'Choose lender and optionally link to a borrower record';
  static const String sectionLoanTermsTitle = 'Loan Terms & Dates';
  static const String sectionLoanTermsSubtitle =
      'Set amount, monthly interest rate, and duration';
  static const String sectionCollateralEmptySubtitle =
      'Add pledged gold, silver, or other collateral items';
  static const String fieldInterestRatePerMonth =
      'Interest rate (% per month) *';
  static const String percentSymbol = '%';
  static const String linkedRecordReadOnlySettledTitle =
      'Linked Borrower Record (read-only · Settled)';
  static const String linkedRecordLabelOptional =
      'Linked Borrower Record (optional)';
  static const String linkedRecordSearchHint =
      'Search borrower name, TRAN ID, or linked lender';
  static const String optionNone = 'None';
  static const String badgeLinked = 'Linked';
  static const String linkedItemsChecklistHeading =
      'Collateral items from linked Borrower record:';
  static const String tooltipEditItem = 'Edit item';
  static const String tooltipRemoveItem = 'Remove item';
  static const String addCollateralItemTitle = 'Add Collateral Item';
  static const String editCollateralItemTitle = 'Edit Collateral Item';
  static const String fieldItemNameRequired = 'Item Name *';
  static const String fieldWeightGramsRequired = 'Weight (g) *';
  static const String fieldPurityPercentRequired = 'Purity (%) *';
  static const String fieldRatePerGramRequired = 'Rate (₹/g) *';
  static const String fieldLendPercentRequired = 'Lend % *';
  static const String fieldDescriptionOptional = 'Description (optional)';

  static String formatEditRecordHeader(String typeLabel) =>
      'Edit Record — $typeLabel';
  static String formatNewRecordHeader(String typeLabel) =>
      'New Record — $typeLabel';
  static String formatPreviousTotalDue(Money amount) =>
      'Previous Total due: ${formatCurrency(amount)}';
  static String formatNewTotalDue(Money amount) =>
      'New Total due: ${formatCurrency(amount)}';
  static String formatRequiredLabel(String label) => '$label *';
  static String formatItemsAddedSubtitle(int count) =>
      '$count ${count == 1 ? 'item' : 'items'} added to this record';
  static String formatLinkedBorrowerRateHelper({
    required int rateBp,
    required Money principal,
    String? linkedSummary,
  }) {
    final base =
        'Borrower rate: ${formatRate(rateBp)}%/month · Principal ${formatCurrency(principal)}';
    return linkedSummary == null ? base : '$base · Linked to $linkedSummary';
  }

  static String formatLinkedBorrowerOptionLabel(
    String name,
    String txId,
    DateOnly startDate,
  ) =>
      '$name · $txId (${formatDate(startDate)})';

  static String formatLinkedBorrowerOptionSubtitle({
    required Money principal,
    required int rateBp,
    String? linkedSummary,
  }) {
    final base =
        'Principal ${formatCurrency(principal)} · ${formatRate(rateBp)}%/mo';
    return linkedSummary == null ? base : '$base\nLinked to $linkedSummary';
  }

  static String formatLinkedBadgeCount(int count) =>
      count == 1 ? badgeLinked : '$badgeLinked ($count)';
  static String formatPartyWithIdInParens(String name, String id) =>
      '$name ($id)';
  static String formatItemNameWithCategory(String name, String category) =>
      '$name ($category)';
  static String formatItemSummarySpecs({
    required int weightMg,
    required int purityBp,
    required Money itemValue,
  }) =>
      '${formatWeight(weightMg)} g · ${formatRate(purityBp)}% · ${formatCurrency(itemValue)}';
  static String formatItemWeightBadge(int weightMg) =>
      'Weight: ${formatWeight(weightMg)} g';
  static String formatItemPurityBadge(int purityBp) =>
      'Purity: ${formatRate(purityBp)}%';
  static String formatItemFineWeightBadge(int fineMg) =>
      'Fine: ${formatWeight(fineMg)} g';
  static String formatItemRateBadge(Money rate) =>
      'Rate: ${formatCurrency(rate)}/g';
  static String formatItemValueBadge(Money value) =>
      'Value: ${formatCurrency(value)}';
  static String formatItemLendableBadge(Money lendable, int lendBp) =>
      'Lendable: ${formatCurrency(lendable)} (${formatRate(lendBp)}%)';
  static String formatMonthlyInterestPreview(Money monthly) =>
      'Monthly interest: ${formatCurrency(monthly)}/month';
  static String formatEstimatedInterestPreview({
    required bool isBorrower,
    required int halfMonths,
    required Money estimatedInterest,
    required Money estimatedTotal,
  }) {
    final interestLabel =
        isBorrower ? 'interest accrued' : 'interest payable';
    return 'Estimated $interestLabel (${formatHalfMonthsDuration(halfMonths)}): '
        '${formatCurrency(estimatedInterest)} · Total ${formatCurrency(estimatedTotal)}';
  }

  static String formatFineWeightDisplay(int? fineWeightMg) =>
      'Fine weight: ${fineWeightMg != null ? '${formatWeight(fineWeightMg)} g' : emptyValueDash}';
  static String formatItemValueDisplay(Money? itemValue) =>
      'Item value: ${itemValue != null ? formatCurrency(itemValue) : emptyValueDash}';
  static String formatLendableDisplay(Money? lendable) =>
      'Lendable amount: ${lendable != null ? formatCurrency(lendable) : emptyValueDash}';
  static String formatItemPhotosHeading(int count, int maxCount) =>
      'Item photos ($count/$maxCount)';

  // Step 7 — Borrowers, Lenders, Financials Breakdown, Payments, Settle, Reopen, Delete
  static const String profitInterim = 'Interim Profit';
  static const String profitNet = 'Net Profit';

  static String formatWholeDealLenderCount(int count) =>
      'Whole deal, $count lender records';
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

  // Step 7 — Record Detail, Payment Modal, Payment Delete & Settle labels (Test 12)
  static const String recordDetailTitle = 'Record Detail';
  static const String cannotReopenRecordTitle = 'Cannot reopen record';
  static const String cannotDeleteRecordTitle = 'Cannot delete record';
  static const String cannotDeletePaymentTitle = 'Cannot delete payment';
  static const String recordChangedTitle = 'Record changed';
  static const String actionNotAllowedTitle = 'Action not allowed';
  static const String flowCollectFromBorrower = 'COLLECT FROM BORROWER';
  static const String flowPayToLender = 'PAY TO LENDER';
  static const String balanceAtSettlementLabel = 'Balance at Settlement';
  static const String currentBalanceLabel = 'Current Balance';
  static const String financialsSummaryTitle = 'Financials Summary';
  static const String repaymentProgressLabel = 'Repayment Progress';
  static const String noPaymentsYet = 'No payments recorded yet';
  static const String noHistoryYet = 'No history entries yet';
  static const String tooltipDeletePayment = 'Delete payment';
  static const String fieldAmountRequired = 'Amount *';
  static const String fieldPaymentDate = 'Payment date';
  static const String projectedAllocationTitle = 'Projected allocation';

  static String formatLabelDate(String label, DateOnly date) =>
      '$label: ${formatDate(date)}';
  static String formatSettledOnDate(DateOnly date) =>
      '$pdfSettledOnLabel ${formatDate(date)}';
  static String formatInterestPrincipalSplit(Money interest, Money principal) =>
      'Interest ${formatCurrency(interest)} · Principal ${formatCurrency(principal)}';
  static String formatOutstandingSplit(Money interest, Money principal) =>
      'Outstanding Interest: ${formatCurrency(interest)} · Principal: ${formatCurrency(principal)}';
  static String formatProjectedSplit(Money interest, Money principal) =>
      'Interest: ${formatCurrency(interest)} · Principal: ${formatCurrency(principal)}';
  static String formatCollateralItemsHeading(int count) =>
      '$pdfCollateralItemsLabel ($count)';
  static String formatPaymentsHeading(int count) => '$pdfPaymentsLabel ($count)';
  static String formatHistoryHeading(int count) => 'History ($count)';
  static String formatPaymentHistoryHeading(int count) =>
      'Payment history ($count)';
  static String formatWeightWithUnit(int weightMg) =>
      '${formatWeight(weightMg)} g';
  static String formatPercentWithSymbol(int bp) => '${formatRate(bp)}%';
  static String formatAtLendingValue(Money value) =>
      'At lending: ${formatCurrency(value)}';
  static String formatLendableValue(Money value) =>
      'Lendable: ${formatCurrency(value)}';
  static String formatValueToday(Money? value) =>
      'Value today: ${value != null ? formatCurrency(value) : emptyValueDash}';
  static String formatItemLiveRateMissing(String category) =>
      'Rate missing for $category';
  static String formatTotalCollateralToday(Money? total) =>
      '$financialsTotalCollateralToday: ${total != null ? formatCurrency(total) : emptyValueDash}';
  static String formatPaymentRowHeader(
    String paymentId,
    DateOnly date,
    Money amount,
  ) =>
      '$paymentId · ${formatDate(date)} · ${formatCurrency(amount)}';
  static String formatPercentInt(int pct) => '$pct%';
  static String formatPaymentHeaderSummary(
    String transactionId,
    String totalDueLabel,
    Money totalDue,
  ) =>
      '$transactionId · $totalDueLabel: ${formatCurrency(totalDue)}';
  static String formatRefundAmountRequired(String refundToggleLabel) =>
      '$refundToggleLabel Amount *';
  static String formatTotalDueAfter(String totalDueLabel, Money amount) =>
      '$totalDueLabel after: ${formatCurrency(amount)}';
  static String formatRecordCannotAcceptPayments(String actualStatus) =>
      'Record is $actualStatus and cannot accept payments.';
  static String formatSettleHeader(String transactionId) =>
      '$actionSettle $transactionId';
  static String formatRecordAlreadyStatus(String actualStatus) =>
      'Record is already $actualStatus.';
  static String formatUnpaidWriteOffPreview(Money unpaid) =>
      'Unpaid balance (write-off): ${formatCurrency(unpaid)}';
  static String formatBalanceDueZero() =>
      'Balance due: ${formatCurrency(Money.zero)}';
  static String formatDeletePaymentConfirmTitle(String paymentId) =>
      'Delete $paymentId?';
  static String formatDeletePaymentConfirmMessage(
    Money amount,
    DateOnly date,
  ) =>
      'Remove ${formatCurrency(amount)} on ${formatDate(date)}? Existing payment splits will be recalculated.';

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
  static const String reportTabProfit = 'Profit';
  static const String profitReportHeader = 'All records, active and settled';
  static const String profitAccruedLabel = 'Accrued profit';
  static const String profitCashLabel = 'Cash profit';
  static const String profitWrittenOffLabel = 'Written off';
  static const String profitSectionOwnMoney = 'Own money';
  static const String profitSectionLinked = 'Linked to borrowed money';
  static const String profitSectionUnlinked = 'Borrowing not linked';
  static const String profitColInterestEarned = 'Interest earned';
  static const String profitColInterestCost = 'Interest cost';
  static const String profitStatusInterim = 'Interim';
  static const String profitStatusFinal = 'Final';

  // D80 — Overdue row figures lines
  static String formatOverdueCollateralFigures({
    required Money totalDueToday,
    required Money collateralValueToday,
    required DateOnly dateIn2Months,
    required Money totalDueIn2Months,
  }) =>
      'Owed today ${formatCurrency(totalDueToday)} · Collateral today ${formatCurrency(collateralValueToday)} · Owed on ${formatDate(dateIn2Months)} ${formatCurrency(totalDueIn2Months)}';

  static String formatOverdueLastActivity(DateOnly date) =>
      'Last payment activity ${formatDate(date)}';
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
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static const String notifChannelOvershootName = 'Collateral Overshoot Alerts';
  static const String notifChannelBackupName = 'Automatic Backups';
  static const String notifChannelBackupFailedName = 'Backup Failures';

  static const String notifOverdueTitle = 'Overdue records';
  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static const String notifOvershootTitle = 'Collateral overshoot alert';
  static const String notifBackupTitle = 'Money Lending Backup';

  static const String exactAlarmDialogTitle = 'Allow exact 10:00 AM reminders';
  static const String exactAlarmDialogMessage =
      'Precise 10:00 AM daily overdue reminders need the exact-alarm permission. '
      'Without it, Android may delay reminders.';
  static const String exactAlarmOpenSettings = 'Open settings';

  static String formatNotifOverdueCountsBody(int count) =>
      count == 1 ? '1 overdue record' : '$count overdue records';

  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
  static String formatNotifOvershootCountsBody(int count) => count == 1
      ? '1 record projected to exceed collateral value'
      : '$count records projected to exceed collateral value';

  static String formatNotifOverdueDetailBody({
    required String partyName,
    required String transactionId,
    required Money totalDue,
  }) =>
      '$partyName ($transactionId) · Due ${formatCurrency(totalDue)}';

  @Deprecated('Removed in Rev 6.30 D80 — delete after Phase 10 cleanup')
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
  static const String backupFolderLabel = 'Backup folder';
  static const String actionChooseFolderAgain = 'Choose folder again';
  static const String errorChooseDocumentsFolder =
      'Choose the Documents folder';
  static const String openSourceLicencesTitle = 'Open-source licences';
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

  // Rev 6.32 — D83–D91 Security, Database Health, Data Check & Paged Ledger
  static const String actionLoadMore = 'Load more';
  static const String actionView = 'View';
  static const String actionRestoreFromBackup = 'Restore from backup';
  static const String databaseCheckFailedTitle = 'Database check failed';
  static const String databaseCheckFailedDescription =
      'The database check reported a problem. Nothing has been deleted. Restore from a backup or try again.';
  static const String errorNotEnoughFreeSpace = 'Not enough free space';

  static const String dataCheckScreenTitle = 'Data Check';
  static const String dataCheckRowTitle = 'Check data';
  static const String dataCheckCleanMessage = 'No issues found';
  static const String dataCheckRunNow = 'Run check now';

  static String formatDataCheckBanner(int count) =>
      'Data check found $count ${count == 1 ? 'issue' : 'issues'} · View';

  static String formatDataCheckLastRun(DateOnly date) =>
      'Last checked: ${formatDate(date)}';

  static const String appLockFirstRunTitle = 'Protect your ledger with a PIN?';
  static const String appLockFirstRunMessage =
      'Set an optional 4 to 8 digit PIN to lock Money Lending when you step away. You can set or change it anytime in Settings.';
  static const String actionSetPin = 'Set PIN';
  static const String actionNotNow = 'Not now';
  static const String appLockOffBannerMessage = 'App lock is off';
  static const String actionDoNotRemindMe = 'Do not remind me';
  static const String windowsDbKeyNote =
      'On Windows, the database key is protected from other Windows users but not from the signed-in user.';

  static const String backupEncryptionTitle = 'Backup encryption';
  static const String backupPasswordManageTitle =
      'Add, change or remove password';
  static const String backupNewRecoveryCodeTitle = 'New recovery code';
  static const String backupResetKeyTitle = 'Reset backup key';
  static const String backupCheckPhotosTitle = 'Check backup photos';
  static const String backupRecoveryCodeWarning =
      'Write this code down and keep it safe. The app does not keep it. Without it (and without a password, if you set one) your backups cannot be opened on a new phone.';
  static const String backupPasswordRemovalWarning =
      'Without the password, backups can be opened only with the recovery code.';
  static const String backupEncryptionOffWarning =
      'Turning off backup encryption stores backups and photos unencrypted. If the folder is synced to the cloud, they will be uploaded readable. Type OFF to confirm.';
  static const String backupNoIntegrityManifestNote =
      'No integrity manifest in this file';
  static const String backupDamagedError =
      'This backup file is damaged or incomplete and cannot be opened.';
  static const String backupWrongSecretError =
      'Wrong recovery code or password. Nothing was changed.';
  static const String backupNotValidFileError =
      'Not a MoneyLending backup file.';
  static const String actionAddPassword = 'Add a password';
  static const String actionSkip = 'Skip';
  static const String actionCopy = 'Copy';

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
    rateNotSet,
    defaultCategoryForNewItems,
    addCategoryLabel,
    unreadableDatabaseTitle,
    unreadableDatabaseDescription,
    actionTryAgain,
    auditActionRateChange,
    backupReminderNoFolderMessage,
    actionSetUp,
    profitReportHeader,
    profitAccruedLabel,
    profitCashLabel,
    profitWrittenOffLabel,
    profitSectionOwnMoney,
    profitSectionLinked,
    profitSectionUnlinked,
    profitColInterestEarned,
    profitColInterestCost,
    backupFolderLabel,
    actionChooseFolderAgain,
    errorChooseDocumentsFolder,
    openSourceLicencesTitle,
    databaseCheckFailedTitle,
    databaseCheckFailedDescription,
    errorNotEnoughFreeSpace,
    dataCheckScreenTitle,
    dataCheckRowTitle,
    dataCheckCleanMessage,
    appLockFirstRunTitle,
    appLockFirstRunMessage,
    actionSetPin,
    actionNotNow,
    appLockOffBannerMessage,
    actionDoNotRemindMe,
    windowsDbKeyNote,
    backupEncryptionTitle,
    backupPasswordManageTitle,
    backupNewRecoveryCodeTitle,
    backupResetKeyTitle,
    backupCheckPhotosTitle,
    backupRecoveryCodeWarning,
    backupPasswordRemovalWarning,
    backupEncryptionOffWarning,
    backupNoIntegrityManifestNote,
    backupDamagedError,
    backupWrongSecretError,
    backupNotValidFileError,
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
