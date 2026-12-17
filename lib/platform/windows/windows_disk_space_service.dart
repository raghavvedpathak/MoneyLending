import 'dart:ffi';
import 'dart:io';

import 'package:win32/win32.dart';

import '../../core/platform/platform_interfaces.dart';

/// Windows [DiskSpaceService] querying free volume bytes via `GetDiskFreeSpaceEx` (D89).
class WindowsDiskSpaceService implements DiskSpaceService {
  const WindowsDiskSpaceService();

  int? _queryFreeBytes(String directoryPath) {
    if (!Platform.isWindows) return null;
    final targetDir = directoryPath.trim().isEmpty ? r'C:\' : directoryPath;
    final pathUnits = targetDir.codeUnits;
    final pathPtr = CoTaskMemAlloc((pathUnits.length + 1) * 2).cast<Uint16>();
    final freeAvailPtr = CoTaskMemAlloc(8).cast<Uint64>();
    final totalBytesPtr = CoTaskMemAlloc(8).cast<Uint64>();
    final totalFreePtr = CoTaskMemAlloc(8).cast<Uint64>();

    if (pathPtr == nullptr ||
        freeAvailPtr == nullptr ||
        totalBytesPtr == nullptr ||
        totalFreePtr == nullptr) {
      if (pathPtr != nullptr) CoTaskMemFree(pathPtr);
      if (freeAvailPtr != nullptr) CoTaskMemFree(freeAvailPtr);
      if (totalBytesPtr != nullptr) CoTaskMemFree(totalBytesPtr);
      if (totalFreePtr != nullptr) CoTaskMemFree(totalFreePtr);
      return null;
    }

    try {
      for (var i = 0; i < pathUnits.length; i++) {
        pathPtr[i] = pathUnits[i];
      }
      pathPtr[pathUnits.length] = 0;

      final res = GetDiskFreeSpaceEx(
        PCWSTR(pathPtr.cast()),
        freeAvailPtr,
        totalBytesPtr,
        totalFreePtr,
      );
      if (!res.value) return null;
      return freeAvailPtr.value;
    } on Object {
      return null;
    } finally {
      CoTaskMemFree(pathPtr);
      CoTaskMemFree(freeAvailPtr);
      CoTaskMemFree(totalBytesPtr);
      CoTaskMemFree(totalFreePtr);
    }
  }

  @override
  Future<int?> getFreeSpaceBytes(String directoryPath) async {
    return _queryFreeBytes(directoryPath);
  }

  @override
  Future<int?> getBackupFolderFreeSpaceBytes(BackupFolderRef ref) async {
    return _queryFreeBytes(ref.uriOrPath);
  }
}
