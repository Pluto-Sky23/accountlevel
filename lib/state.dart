import 'package:flutter/foundation.dart';
import 'db.dart';
import 'models.dart';
import 'util.dart';

class AppState extends ChangeNotifier {
  final Db _db = Db();
  List<LevelCategory> categories = [];
  List<Account> accounts = [];
  String query = '';

  Future<void> load() async {
    categories = await _db.categories();
    accounts = await _db.accounts();
    notifyListeners();
  }

  void setQuery(String v) {
    query = v;
    notifyListeners();
  }

  LevelCategory? catById(int id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return categories.isEmpty ? null : categories.first;
  }

  List<Account> get filtered {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return accounts;
    return accounts.where((a) {
      final catName = catById(a.categoryId)?.name ?? '';
      return [
        a.app, a.username, a.email, a.phone, a.note, catName,
      ].any((v) => v.toLowerCase().contains(q));
    }).toList();
  }

  Future<void> addLevelCategory(String name, int paletteIndex) async {
    final id = await _db.nextLevelCategoryId();
    await _db.addLevelCategory(LevelCategory(id: id, name: name, paletteIndex: paletteIndex));
    await load();
  }

  Future<void> saveLevelCategory(LevelCategory c) async {
    await _db.saveLevelCategory(c);
    await load();
  }

  Future<bool> deleteLevelCategory(int id) async {
    if (accounts.any((a) => a.categoryId == id)) return false;
    if (categories.length <= 1) return false;
    await _db.deleteLevelCategory(id);
    await load();
    return true;
  }

  /// 判重口径：应用名与账号名都相同才算重复。
  /// 比较时忽略大小写、全半角和连续空白差异，但保留原始录入值。
  bool isDuplicate(String app, String username, {int? excludeId}) {
    final a = normalizeCompareKey(app);
    final u = normalizeCompareKey(username);
    return accounts.any((x) =>
        x.id != excludeId &&
        normalizeCompareKey(x.app) == a &&
        normalizeCompareKey(x.username) == u);
  }

  Future<Account> addAccount({
    required int categoryId,
    required String app,
    required String username,
    required String email,
    required String phone,
    required String note,
  }) async {
    final now = DateTime.now();
    final a = Account(
      id: await _db.nextAccountId(),
      categoryId: categoryId,
      app: app.trim(),
      username: username.trim(),
      email: email.trim(),
      phone: phone.trim(),
      note: note.trim(),
      updated: '${twoDigit(now.month)}-${twoDigit(now.day)}',
    );
    await _db.addAccount(a);
    await load();
    return a;
  }

  Future<Account> updateAccount(Account a) async {
    final now = DateTime.now();
    final updated = a.copy()
      ..updated = '${twoDigit(now.month)}-${twoDigit(now.day)}';
    await _db.saveAccount(updated);
    await load();
    return updated;
  }

  Future<void> deleteAccount(int id) async {
    await _db.deleteAccount(id);
    await load();
  }

  Future<void> replaceAll(List<LevelCategory> cats, List<Account> accs) async {
    await _db.replaceAll(cats, accs);
    await load();
  }
}
