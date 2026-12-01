import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android Keystore 封装。用于保存坚果云第三方应用密码，密文由原生层存放。
class SecureStore {
  static const MethodChannel _channel = MethodChannel('accountlevel/secure_store');

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static Future<String?> read(String key) async {
    if (!_supported) return null;
    try {
      return await _channel.invokeMethod<String>('read', {'key': key});
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, String value) async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('write', {'key': key, 'value': value});
  }

  static Future<void> delete(String key) async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('delete', {'key': key});
  }
}
