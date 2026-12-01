import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'models.dart';

class Db {
  static final Db _i = Db._();
  factory Db() => _i;
  Db._();

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final p = await getDatabasesPath();
    _db = await openDatabase(
      join(p, 'accountlevel.db'),
      version: 1,
      onCreate: (d, v) async {
        await d.execute(
          'CREATE TABLE categories (id INTEGER PRIMARY KEY, name TEXT, paletteIndex INTEGER)',
        );
        await d.execute(
          'CREATE TABLE accounts (id INTEGER PRIMARY KEY, categoryId INTEGER, app TEXT, username TEXT, email TEXT, phone TEXT, note TEXT, updated TEXT)',
        );
        // 默认三个类别，对应高/中/低。
        await d.insert('categories', LevelCategory(id: 1, name: '高', paletteIndex: 0).toMap());
        await d.insert('categories', LevelCategory(id: 2, name: '中', paletteIndex: 1).toMap());
        await d.insert('categories', LevelCategory(id: 3, name: '低', paletteIndex: 2).toMap());
      },
    );
    return _db!;
  }

  Future<List<LevelCategory>> categories() async {
    final d = await db;
    final rows = await d.query('categories', orderBy: 'id ASC');
    return rows.map((r) => LevelCategory.fromMap(r)).toList();
  }

  Future<int> addLevelCategory(LevelCategory c) async {
    final d = await db;
    return d.insert('categories', c.toMap());
  }

  Future<void> saveLevelCategory(LevelCategory c) async {
    final d = await db;
    await d.update('categories', c.toMap(), where: 'id=?', whereArgs: [c.id]);
  }

  Future<void> deleteLevelCategory(int id) async {
    final d = await db;
    await d.delete('categories', where: 'id=?', whereArgs: [id]);
  }

  Future<List<Account>> accounts() async {
    final d = await db;
    final rows = await d.query('accounts', orderBy: 'id DESC');
    return rows.map((r) => Account.fromMap(r)).toList();
  }

  Future<int> addAccount(Account a) async {
    final d = await db;
    return d.insert('accounts', a.toMap());
  }

  Future<void> saveAccount(Account a) async {
    final d = await db;
    await d.update('accounts', a.toMap(), where: 'id=?', whereArgs: [a.id]);
  }

  Future<void> deleteAccount(int id) async {
    final d = await db;
    await d.delete('accounts', where: 'id=?', whereArgs: [id]);
  }

  Future<int> nextLevelCategoryId() async {
    final d = await db;
    final r = await d.rawQuery('SELECT MAX(id) AS m FROM categories');
    final m = r.first['m'];
    return (m is int ? m : 0) + 1;
  }

  Future<int> nextAccountId() async {
    final d = await db;
    final r = await d.rawQuery('SELECT MAX(id) AS m FROM accounts');
    final m = r.first['m'];
    return (m is int ? m : 0) + 1;
  }

  /// 事务化全量替换，用于恢复备份；失败整体回滚。
  Future<void> replaceAll(List<LevelCategory> cats, List<Account> accs) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('accounts');
      await txn.delete('categories');
      for (final c in cats) {
        await txn.insert('categories', c.toMap());
      }
      for (final a in accs) {
        await txn.insert('accounts', a.toMap());
      }
    });
  }
}
