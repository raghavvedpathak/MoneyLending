import 'package:flutter/services.dart';

import '../../core/platform/platform_interfaces.dart';

/// Android [DiskSpaceService] backed by `android.os.StatFs` via MethodChannel (D89).
class AndroidDiskSpaceService implements DiskSpaceService {
  const AndroidDiskSpaceService();

  static const MethodChannel _channel =
      MethodChannel('com.moneylending/disk_space');

  @override
  Future<int?> getFreeSpaceBytes(String directoryPath) async {
    try {
      final bytes = await _channel.invokeMethod<int>(
        'getFreeSpaceBytes',
        {'path': directoryPath},
      );
      return bytes;
    } on Object {
      return null;
    }
  }

  @override
  Future<int?> getBackupFolderFreeSpaceBytes(BackupFolderRef ref) async {
    try {
      final bytes = await _channel.invokeMethod<int>(
        'getBackupFolderFreeSpaceBytes',
      );
      return bytes;
    } on Object {
      return null;
    }
  }
}
