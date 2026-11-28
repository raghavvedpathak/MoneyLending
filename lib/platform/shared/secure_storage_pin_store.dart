import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/platform/platform_interfaces.dart';

/// Platform secure storage wrapper using `flutter_secure_storage`
/// (Android Keystore / Windows DPAPI) implementing [PinSecureStorage].
class SecureStoragePinStore implements PinSecureStorage {
  final FlutterSecureStorage _storage;

  const SecureStoragePinStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on MissingPluginException {
      // Headless widget tests without native channel ignore cleanly.
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      // Headless widget tests without native channel ignore cleanly.
    }
  }

  @override
  Future<void> deleteAll() async {
    try {
      await _storage.deleteAll();
    } on MissingPluginException {
      // Headless widget tests without native channel ignore cleanly.
    }
  }
}
