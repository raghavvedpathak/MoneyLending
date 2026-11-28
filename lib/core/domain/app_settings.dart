/// Application and business settings domain model (single row id = 1, §2, §4).
class AppSettings {
  final int id;

  // Exported business info
  final String name;
  final String phone;
  final String address;
  final int defaultInterestRate; // hundredths of a percent (bp)

  // Device-local columns (never exported or imported)
  final int? lastBackupAt;
  final int dataRevision;
  final int backedUpRevision;
  final String? lastBackupError;
  final bool autoBackupEnabled;
  final String? restoreToken;
  final String? backupFolder;
  final bool appLockEnabled;
  final int lockTimeoutMinutes;
  final bool notificationDetail;

  const AppSettings({
    this.id = 1,
    required this.name,
    required this.phone,
    required this.address,
    required this.defaultInterestRate,
    this.lastBackupAt,
    required this.dataRevision,
    required this.backedUpRevision,
    this.lastBackupError,
    required this.autoBackupEnabled,
    this.restoreToken,
    this.backupFolder,
    required this.appLockEnabled,
    required this.lockTimeoutMinutes,
    required this.notificationDetail,
  });

  const AppSettings.defaults()
      : id = 1,
        name = '',
        phone = '',
        address = '',
        defaultInterestRate = 200,
        lastBackupAt = null,
        dataRevision = 0,
        backedUpRevision = 0,
        lastBackupError = null,
        autoBackupEnabled = true,
        restoreToken = null,
        backupFolder = null,
        appLockEnabled = false,
        lockTimeoutMinutes = 5,
        notificationDetail = true;

  AppSettings copyWith({
    String? name,
    String? phone,
    String? address,
    int? defaultInterestRate,
    int? lastBackupAt,
    int? dataRevision,
    int? backedUpRevision,
    String? lastBackupError,
    bool clearLastBackupError = false,
    bool? autoBackupEnabled,
    String? restoreToken,
    bool clearRestoreToken = false,
    String? backupFolder,
    bool clearBackupFolder = false,
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
  }) {
    return AppSettings(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      defaultInterestRate: defaultInterestRate ?? this.defaultInterestRate,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      dataRevision: dataRevision ?? this.dataRevision,
      backedUpRevision: backedUpRevision ?? this.backedUpRevision,
      lastBackupError:
          clearLastBackupError ? null : (lastBackupError ?? this.lastBackupError),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      restoreToken:
          clearRestoreToken ? null : (restoreToken ?? this.restoreToken),
      backupFolder:
          clearBackupFolder ? null : (backupFolder ?? this.backupFolder),
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
      notificationDetail: notificationDetail ?? this.notificationDetail,
    );
  }
}
