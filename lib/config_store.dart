import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'backup.dart';
import 'secure_store.dart';

/// 坚果云备份配置持久化。
/// 服务器/邮箱/路径存 SharedPreferences；第三方应用密码走 Android Keystore。
class BackupConfig {
  static const kServer = 'server';
  static const kEmail = 'email';
  static const kPass = 'pass';
  static const kPath = 'path';
  static const kDeviceId = 'deviceId';
  static const kLocalSnapshot = 'localSnapshot';
  static const kLocalSnapshotAt = 'localSnapshotAt';

  static const _prefix = 'backup_';
  static const _legacyBackupPass = 'backupPass';

  static Future<Map<String, String>> load() async {
    final p = await SharedPreferences.getInstance();
    final appPass = await _loadSecureOrPlain(kPass, p);
    await _cleanupLegacyBackupPass(p);
    return {
      kServer: p.getString(_prefix + kServer) ?? BackupService.defaultServer,
      kEmail: p.getString(_prefix + kEmail) ?? '',
      kPass: appPass,
      kPath: p.getString(_prefix + kPath) ?? BackupService.defaultPath,
    };
  }

  static Future<String> _loadSecureOrPlain(String field, SharedPreferences p) async {
    final secure = await SecureStore.read(field);
    final plainKey = _prefix + field;
    final plain = p.getString(plainKey) ?? '';

    if (secure != null && secure.isNotEmpty) {
      if (plain.isNotEmpty) await p.remove(plainKey);
      return secure;
    }
    if (plain.isEmpty) return '';

    // 迁移旧版本明文密码。
    try {
      await SecureStore.write(field, plain);
      await p.remove(plainKey);
    } catch (_) {
      // Keystore 不可用时暂时保留旧值，避免用户密码丢失。
    }
    return plain;
  }

  static Future<void> _cleanupLegacyBackupPass(SharedPreferences p) async {
    await p.remove(_prefix + _legacyBackupPass);
    try {
      await SecureStore.delete(_legacyBackupPass);
    } catch (_) {
      // 清理失败不影响主流程。
    }
  }

  static Future<void> save(String field, String value) async {
    if (field == kPass) {
      await SecureStore.write(kPass, value);
      final p = await SharedPreferences.getInstance();
      await p.remove(_prefix + kPass);
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_prefix + field, value);
  }

  /// 本机备份设备标识。用于识别两台手机各自写入的云端备份。
  static Future<String> deviceId() async {
    final p = await SharedPreferences.getInstance();
    final existing = p.getString(_prefix + kDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final id = '${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(1 << 30)}';
    await p.setString(_prefix + kDeviceId, id);
    return id;
  }

  /// 恢复前保存当前本地数据快照。仅存本机，不上传。
  static Future<void> saveLocalSnapshot(String payload, String at) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_prefix + kLocalSnapshot, payload);
    await p.setString(_prefix + kLocalSnapshotAt, at);
  }

  static Future<Map<String, String>> loadLocalSnapshot() async {
    final p = await SharedPreferences.getInstance();
    return {
      'payload': p.getString(_prefix + kLocalSnapshot) ?? '',
      'at': p.getString(_prefix + kLocalSnapshotAt) ?? '',
    };
  }

  static Future<void> clearLocalSnapshot() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_prefix + kLocalSnapshot);
    await p.remove(_prefix + kLocalSnapshotAt);
  }
}
