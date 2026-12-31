import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class IntroStorage {
  Future<bool> hasSeenIntro();
  Future<void> markIntroSeen();
  Future<bool> hasSeenNotificationPrompt();
  Future<void> markNotificationPromptSeen();
}

class SecureIntroStorage implements IntroStorage {
  SecureIntroStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _introKey = 'intro_seen_v1';
  static const String _notifPromptKey = 'notif_prompt_seen_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<bool> hasSeenIntro() async {
    try {
      final value = await _storage.read(key: _introKey);
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markIntroSeen() async {
    try {
      await _storage.write(key: _introKey, value: 'true');
    } catch (_) {
      // Abaikan jika penyimpanan aman tidak tersedia.
    }
  }

  @override
  Future<bool> hasSeenNotificationPrompt() async {
    try {
      final value = await _storage.read(key: _notifPromptKey);
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markNotificationPromptSeen() async {
    try {
      await _storage.write(key: _notifPromptKey, value: 'true');
    } catch (_) {
      // Abaikan jika penyimpanan aman tidak tersedia.
    }
  }
}

final introStorageProvider = Provider<IntroStorage>(
  (ref) => SecureIntroStorage(),
);
