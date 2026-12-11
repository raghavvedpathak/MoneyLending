/// Application and business settings domain model (single row id = 1, Step 2, D63, D66).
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
    this.id = 1,
    this.phone,
    this.lastBackupAt,
    this.lastBackupError,
    this.restoreToken,
    this.lastDataBackupFile,
    this.backupFolder,
  });

  const AppSettings.defaults()
      : id = 1,
        name = '',
        phone = null,
        address = '',
        defaultInterestRate = 0,
        lastBackupAt = null,
        dataRevision = 0,
        backedUpRevision = 0,
        lastBackupError = null,
        autoBackupEnabled = true,
        restoreToken = null,
        lastDataBackupFile = null,
        backupFolder = null,
        appLockEnabled = false,
        lockTimeoutMinutes = 5,
        notificationDetail = false;

  final int id;

  // Exported business info (D63: phone is optional/nullable)
  final String name;
  final String? phone;
  final String address;
  final int defaultInterestRate; // hundredths of a percent (bp)

  // Device-local columns (never exported or imported)
  final int? lastBackupAt;
  final int dataRevision;
  final int backedUpRevision;
  final String? lastBackupError;
  final bool autoBackupEnabled;
  final String? restoreToken;
  final String? lastDataBackupFile; // D66: protected newest backup holding data
  final String? backupFolder; // D38, D64
  final bool appLockEnabled;
  final int lockTimeoutMinutes;
  final bool notificationDetail; // false = Counts only (default), true = Names & amounts

  AppSettings copyWith({
    String? name,
    String? phone,
    bool clearPhone = false,
    String? address,
    int? defaultInterestRate,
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
    String? backupFolder,
    bool clearBackupFolder = false,
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
  }) {
    return AppSettings(
      id: id,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      address: address ?? this.address,
      defaultInterestRate: defaultInterestRate ?? this.defaultInterestRate,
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
      backupFolder:
          clearBackupFolder ? null : (backupFolder ?? this.backupFolder),
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
      notificationDetail: notificationDetail ?? this.notificationDetail,
    );
  }
}
