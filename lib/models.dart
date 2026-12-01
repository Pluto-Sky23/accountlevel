/// 固定 23 位时间字符串，字典序等于时间先后。
String stampOf(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
      '${t.millisecond.toString().padLeft(3, '0')}';
}

String stampNow() => stampOf(DateTime.now());

String twoDigit(int v) => v.toString().padLeft(2, '0');

/// 展示用短日期 MM-DD。
String shortDate(String stamp) {
  if (stamp.length >= 10) return stamp.substring(5, 10);
  return stamp;
}

/// 密码等级类别。名称与颜色均可自定义。
class LevelCategory {
  final int id;
  String name;
  int paletteIndex;

  LevelCategory({
    required this.id,
    required this.name,
    required this.paletteIndex,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'paletteIndex': paletteIndex,
      };

  factory LevelCategory.fromMap(Map<String, dynamic> m) => LevelCategory(
        id: m['id'] as int,
        name: m['name'] as String,
        paletteIndex: m['paletteIndex'] as int? ?? 0,
      );
}

/// 收录的账号。不收录密码。
class Account {
  final int id;
  int categoryId;
  String app;
  String username;
  String email;
  String phone;
  String note;
  String updated;

  Account({
    required this.id,
    required this.categoryId,
    required this.app,
    this.username = '',
    this.email = '',
    this.phone = '',
    this.note = '',
    this.updated = '',
  });

  /// 列表副标题优先级：邮箱 > 手机号 > 账号名 > 备注。
  String get subtitle {
    if (email.isNotEmpty) return email;
    if (phone.isNotEmpty) return phone;
    if (username.isNotEmpty) return username;
    return note;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'categoryId': categoryId,
        'app': app,
        'username': username,
        'email': email,
        'phone': phone,
        'note': note,
        'updated': updated,
      };

  factory Account.fromMap(Map<String, dynamic> m) => Account(
        id: m['id'] as int,
        categoryId: m['categoryId'] as int? ?? 0,
        app: m['app'] as String? ?? '',
        username: m['username'] as String? ?? '',
        email: m['email'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        note: m['note'] as String? ?? '',
        updated: m['updated'] as String? ?? '',
      );

  Account copy() => Account(
        id: id,
        categoryId: categoryId,
        app: app,
        username: username,
        email: email,
        phone: phone,
        note: note,
        updated: updated,
      );
}
