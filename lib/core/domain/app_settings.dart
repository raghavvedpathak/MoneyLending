import 'caps.dart';

/// Application and business settings domain model (single row id = 1, Step 2, D63, D66, D72, D81, D83, D89–D91).
class AppSettings {
  const AppSettings({
    required this.name,
    required this.address,
    required this.defaultInterestRate,
    required this.dataRevision,
    required this.backedUpRevision,
    required this.autoBackupEnabled,
    required this.appLockEnabled,
    required this.lockTimeoutMinutes,
    required this.notificationDetail,
    this.defaultItemCategory = defaultBuiltInItemCategory,
    this.deviceTag = '',
    this.id = 1,
    this.phone,
    this.lastBackupAt,
    this.lastBackupError,
    this.restoreToken,
    this.lastDataBackupFile,
    this.backupFolder,
    this.dbSuspect = false,
    this.lastDataCheckAt,
    this.lastDataCheckIssues,
    this.backupEncryptionEnabled = false,
    this.backupModeChosen = false,
    this.lockPromptDismissed = false,
    this.auditRetentionMonths = 24,
    this.lastAuditPurgeMonth,
  });

  const AppSettings.defaults()
      : id = 1,
        name = '',
        phone = null,
        address = '',
        defaultInterestRate = 0,
        defaultItemCategory = defaultBuiltInItemCategory,
        lastBackupAt = null,
        dataRevision = 0,
        backedUpRevision = 0,
        lastBackupError = null,
        autoBackupEnabled = true,
        restoreToken = null,
        lastDataBackupFile = null,
        deviceTag = '',
        backupFolder = null,
        appLockEnabled = false,
        lockTimeoutMinutes = 5,
        notificationDetail = false,
        dbSuspect = false,
        lastDataCheckAt = null,
        lastDataCheckIssues = null,
        backupEncryptionEnabled = false,
        backupModeChosen = false,
        lockPromptDismissed = false,
        auditRetentionMonths = 24,
        lastAuditPurgeMonth = null;

  final int id;

  // Exported business info (D63: phone is optional/nullable; D81: defaultItemCategory)
  final String name;
  final String? phone;
  final String address;
  final int defaultInterestRate; // hundredths of a percent (bp)
  final String defaultItemCategory; // D81: default 'Gold'

  // Device-local columns (never exported or imported)
  final int? lastBackupAt;
  final int dataRevision;
  final int backedUpRevision;
  final String? lastBackupError;
  final bool autoBackupEnabled;
  final String? restoreToken;
  final String? lastDataBackupFile; // D66: protected newest backup holding data
  final String deviceTag; // D72: 6 lowercase hex chars unique to this install
  final String? backupFolder; // D38, D64
  final bool appLockEnabled;
  final int lockTimeoutMinutes;
  final bool notificationDetail; // false = Counts only (default), true = Names & amounts
  final bool dbSuspect; // D89
  final int? lastDataCheckAt; // D90 (UTC epoch ms)
  final int? lastDataCheckIssues; // D90
  final bool backupEncryptionEnabled; // D83, D106: Simple mode default (false)
  final bool backupModeChosen; // D106: setup chooser shown once
  final bool lockPromptDismissed; // D91
  final int auditRetentionMonths; // D105: default 24 months (0 = Forever)
  final String? lastAuditPurgeMonth; // D105: yyyy-MM of last completed purge

  AppSettings copyWith({
    String? name,
    String? phone,
    bool clearPhone = false,
    String? address,
    int? defaultInterestRate,
    String? defaultItemCategory,
    int? lastBackupAt,
    bool clearLastBackupAt = false,
    int? dataRevision,
    int? backedUpRevision,
    String? lastBackupError,
    bool clearLastBackupError = false,
    bool? autoBackupEnabled,
    String? restoreToken,
    bool clearRestoreToken = false,
    String? lastDataBackupFile,
    bool clearLastDataBackupFile = false,
    String? deviceTag,
    String? backupFolder,
    bool clearBackupFolder = false,
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
    bool? dbSuspect,
    int? lastDataCheckAt,
    bool clearLastDataCheckAt = false,
    int? lastDataCheckIssues,
    bool clearLastDataCheckIssues = false,
    bool? backupEncryptionEnabled,
    bool? backupModeChosen,
    bool? lockPromptDismissed,
    int? auditRetentionMonths,
    String? lastAuditPurgeMonth,
    bool clearLastAuditPurgeMonth = false,
  }) {
    return AppSettings(
      id: id,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      address: address ?? this.address,
      defaultInterestRate: defaultInterestRate ?? this.defaultInterestRate,
      defaultItemCategory: defaultItemCategory ?? this.defaultItemCategory,
      lastBackupAt:
          clearLastBackupAt ? null : (lastBackupAt ?? this.lastBackupAt),
      dataRevision: dataRevision ?? this.dataRevision,
      backedUpRevision: backedUpRevision ?? this.backedUpRevision,
      lastBackupError:
          clearLastBackupError ? null : (lastBackupError ?? this.lastBackupError),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      restoreToken:
          clearRestoreToken ? null : (restoreToken ?? this.restoreToken),
      lastDataBackupFile: clearLastDataBackupFile
          ? null
          : (lastDataBackupFile ?? this.lastDataBackupFile),
      deviceTag: deviceTag ?? this.deviceTag,
      backupFolder:
          clearBackupFolder ? null : (backupFolder ?? this.backupFolder),
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
      notificationDetail: notificationDetail ?? this.notificationDetail,
      dbSuspect: dbSuspect ?? this.dbSuspect,
      lastDataCheckAt: clearLastDataCheckAt
          ? null
          : (lastDataCheckAt ?? this.lastDataCheckAt),
      lastDataCheckIssues: clearLastDataCheckIssues
          ? null
          : (lastDataCheckIssues ?? this.lastDataCheckIssues),
      backupEncryptionEnabled:
          backupEncryptionEnabled ?? this.backupEncryptionEnabled,
      backupModeChosen: backupModeChosen ?? this.backupModeChosen,
      lockPromptDismissed: lockPromptDismissed ?? this.lockPromptDismissed,
      auditRetentionMonths: auditRetentionMonths ?? this.auditRetentionMonths,
      lastAuditPurgeMonth: clearLastAuditPurgeMonth
          ? null
          : (lastAuditPurgeMonth ?? this.lastAuditPurgeMonth),
    );
  }
}
