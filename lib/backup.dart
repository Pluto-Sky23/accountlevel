import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:http/http.dart' as http;

import 'models.dart';
import 'util.dart';

/// 坚果云 WebDAV 备份：整包用 SHA256 迭代派生密钥 + AES-256-GCM 认证加密。
/// 不再单独设置备份密码；密钥由坚果云邮箱、第三方应用密码和备份路径派生。
class BackupService {
  static const defaultServer = 'https://dav.jianguoyun.com/dav/';
  static const defaultPath = '/accountlevel/backup.enc';

  static const _iterations = 10000;
  static const _saltLen = 16;
  static const _payloadVersion = 3;

  /// v1/v2 备份使用已取消的独立备份密码派生密钥，当前版本无法解密。
  static const legacyBackupHint =
      '这是旧版备份（取消独立备份密码之前生成），当前版本无法恢复。请在旧版 App 中恢复后重新备份。';

  /// 由坚果云配置生成密钥材料。
  static String _keyMaterial({
    required String email,
    required String appPassword,
    required String remotePath,
  }) {
    return '${email.trim().toLowerCase()}|$appPassword|${remotePath.trim()}';
  }

  /// SHA256 迭代派生 32 字节密钥（密钥材料 + 随机盐，迭代 1 万次）。
  static enc.Key _key(String material, Uint8List salt) {
    List<int> bytes = <int>[...utf8.encode(material), ...salt];
    for (var i = 0; i < _iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return enc.Key(Uint8List.fromList(bytes.take(32).toList()));
  }

  /// 输出格式：BASE64(salt):BASE64(iv):BASE64(cipher)
  static String encryptJson(
    String plain, {
    required String email,
    required String appPassword,
    required String remotePath,
  }) {
    final material = _keyMaterial(
      email: email,
      appPassword: appPassword,
      remotePath: remotePath,
    );
    final salt = enc.IV.fromSecureRandom(_saltLen).bytes;
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(_key(material, salt), mode: enc.AESMode.gcm));
    final encrypted = encrypter.encrypt(plain, iv: iv);
    return '${base64.encode(salt)}:${iv.base64}:${encrypted.base64}';
  }

  static String decryptJson(
    String payload, {
    required String email,
    required String appPassword,
    required String remotePath,
  }) {
    final material = _keyMaterial(
      email: email,
      appPassword: appPassword,
      remotePath: remotePath,
    );
    final parts = payload.trim().split(':');
    if (parts.length != 3) throw const FormatException('备份文件格式错误');
    final salt = Uint8List.fromList(base64.decode(parts[0]));
    final iv = enc.IV.fromBase64(parts[1]);
    final encrypter = enc.Encrypter(enc.AES(_key(material, salt), mode: enc.AESMode.gcm));
    return encrypter.decrypt(enc.Encrypted.fromBase64(parts[2]), iv: iv);
  }

  static Uri _url(String server, String remotePath) {
    final base = server.endsWith('/') ? server : '$server/';
    final rel = remotePath.startsWith('/') ? remotePath.substring(1) : remotePath;
    return Uri.parse(base + rel);
  }

  static String _basicAuth(String user, String password) {
    return 'Basic ${base64.encode(utf8.encode('$user:$password'))}';
  }

  /// 逐级创建父目录（WebDAV MKCOL），已存在返回 405 视为成功。
  static Future<void> ensureParentDirs({
    required String server,
    required String email,
    required String appPassword,
    required String remotePath,
  }) async {
    final base = server.endsWith('/') ? server : '$server/';
    final rel = remotePath.startsWith('/') ? remotePath.substring(1) : remotePath;
    final parts = rel.split('/').where((s) => s.isNotEmpty).toList();
    if (parts.length < 2) return;
    final client = http.Client();
    try {
      var cur = base;
      for (var i = 0; i < parts.length - 1; i++) {
        cur += '${parts[i]}/';
        final req = http.Request('MKCOL', Uri.parse(cur))
          ..headers['Authorization'] = _basicAuth(email, appPassword);
        final resp = await client.send(req).timeout(const Duration(seconds: 30));
        await resp.stream.drain<void>();
        final code = resp.statusCode;
        if (code != 201 && code != 405 && (code < 200 || code >= 300)) {
          throw Exception('创建备份目录失败 ($code)');
        }
      }
    } finally {
      client.close();
    }
  }

  static Future<void> upload({
    required String server,
    required String email,
    required String appPassword,
    required String remotePath,
    required String payload,
    String? previousPayload,
  }) async {
    final resp = await http
        .put(
          _url(server, remotePath),
          headers: {
            'Authorization': _basicAuth(email, appPassword),
            'Content-Type': 'application/octet-stream',
          },
          body: payload,
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('备份失败 (${resp.statusCode})');
    }

    // 上传成功后必须回读校验：2xx 只代表服务器收下了请求，不代表内容正确落盘。
    String verified;
    try {
      verified = await download(
        server: server,
        email: email,
        appPassword: appPassword,
        remotePath: remotePath,
      );
    } catch (e) {
      final restored = await _restoreRemote(
        server: server,
        email: email,
        appPassword: appPassword,
        remotePath: remotePath,
        previousPayload: previousPayload,
      );
      throw Exception(restored
          ? '备份上传后回读失败，已恢复云端上一版备份；本地数据未改动，请检查网络后重试（$e）'
          : '备份上传后回读失败；本地数据未改动，云端文件可能不可用，请检查网络后重试（$e）');
    }

    if (verified.trim() != payload.trim()) {
      final restored = await _restoreRemote(
        server: server,
        email: email,
        appPassword: appPassword,
        remotePath: remotePath,
        previousPayload: previousPayload,
      );
      throw Exception(restored
          ? '备份上传后内容与本地不一致，已恢复云端上一版备份；本地数据未改动，请重试'
          : '备份上传后内容与本地不一致，且未能恢复云端上一版备份；请勿删除本地数据');
    }
  }

  /// 回读失败时尽力把覆盖前的云端备份写回去。
  static Future<bool> _restoreRemote({
    required String server,
    required String email,
    required String appPassword,
    required String remotePath,
    required String? previousPayload,
  }) async {
    if (previousPayload == null || previousPayload.isEmpty) return false;
    try {
      final resp = await http
          .put(
            _url(server, remotePath),
            headers: {
              'Authorization': _basicAuth(email, appPassword),
              'Content-Type': 'application/octet-stream',
            },
            body: previousPayload,
          )
          .timeout(const Duration(seconds: 30));
      return resp.statusCode >= 200 && resp.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static Future<String> download({
    required String server,
    required String email,
    required String appPassword,
    required String remotePath,
  }) async {
    final resp = await http
        .get(
          _url(server, remotePath),
          headers: {'Authorization': _basicAuth(email, appPassword)},
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode >= 200 && resp.statusCode < 300) return resp.body;
    throw Exception('下载失败 (${resp.statusCode})');
  }

  /// 备份前检查云端是否已有文件。404 视为不存在，其他错误不允许盲目覆盖。
  static Future<String?> downloadIfExists({
    required String server,
    required String email,
    required String appPassword,
    required String remotePath,
  }) async {
    final resp = await http
        .get(
          _url(server, remotePath),
          headers: {'Authorization': _basicAuth(email, appPassword)},
        )
        .timeout(const Duration(seconds: 30));
    if (resp.statusCode == 404) return null;
    if (resp.statusCode >= 200 && resp.statusCode < 300) return resp.body;
    throw Exception('检查云端备份失败 (${resp.statusCode})');
  }

  static String _contentJson(List<LevelCategory> cats, List<Account> accs) {
    return json.encode({
      'categories': cats.map((c) => c.toMap()).toList(),
      'accounts': accs.map((a) => a.toMap()).toList(),
    });
  }

  static String buildPayload(
    List<LevelCategory> cats,
    List<Account> accs, {
    required String deviceId,
    required String updatedAt,
  }) {
    final content = _contentJson(cats, accs);
    final hash = sha256.convert(utf8.encode(content)).toString();
    return json.encode({
      'v': _payloadVersion,
      'meta': {
        'updatedAt': updatedAt,
        'deviceId': deviceId,
        'hash': hash,
        'categories': cats.length,
        'accounts': accs.length,
      },
      'categories': cats.map((c) => c.toMap()).toList(),
      'accounts': accs.map((a) => a.toMap()).toList(),
    });
  }

  static Map<String, dynamic> parsePayload(String raw) {
    final data = json.decode(raw) as Map<String, dynamic>;
    final version = data['v'] is int ? data['v'] as int : 1;
    if (version != 1 && version != 2 && version != _payloadVersion) {
      throw FormatException('不支持的备份版本 v$version');
    }
    final cats = (data['categories'] as List? ?? [])
        .map((e) => LevelCategory.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final accs = (data['accounts'] as List? ?? [])
        .map((e) => Account.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final meta = data['meta'] is Map
        ? Map<String, dynamic>.from(data['meta'] as Map)
        : <String, dynamic>{
            'categories': cats.length,
            'accounts': accs.length,
          };
    return {
      'version': version,
      'legacy': version < _payloadVersion,
      'categories': cats,
      'accounts': accs,
      'meta': meta,
    };
  }

  /// 恢复前结构校验：防止坏备份把账号挂到不存在的类别。
  static void validateData(List<LevelCategory> cats, List<Account> accs) {
    if (cats.isEmpty) throw const FormatException('备份中没有类别');
    final catIds = <int>{};
    final catNames = <String>{};
    for (final c in cats) {
      if (c.name.trim().isEmpty) {
        throw const FormatException('备份中有空类别名');
      }
      if (!catIds.add(c.id)) {
        throw const FormatException('备份中有重复类别 ID');
      }
      if (!catNames.add(normalizeCompareKey(c.name))) {
        throw const FormatException('备份中有重复类别名');
      }
    }
    final accIds = <int>{};
    for (final a in accs) {
      if (a.app.trim().isEmpty) {
        throw const FormatException('备份中有空应用名账号');
      }
      if (!accIds.add(a.id)) {
        throw const FormatException('备份中有重复账号 ID');
      }
      if (!catIds.contains(a.categoryId)) {
        throw const FormatException('备份中有账号引用了不存在的类别');
      }
    }
  }

  /// 统一比较键，供界面提示复用。
  static String compareKey(String value) => normalizeCompareKey(value);
}
