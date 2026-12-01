import 'dart:async';

import 'package:flutter/material.dart';
import '../backup.dart';
import '../config_store.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../util.dart';
import '../version.dart';

class SettingsPage extends StatefulWidget {
  final AppState state;
  final Future<void> Function() onBack;
  final void Function(String) onToast;
  final void Function(Future<void> Function())? onRegisterFlush;

  const SettingsPage({
    super.key,
    required this.state,
    required this.onBack,
    required this.onToast,
    this.onRegisterFlush,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _server = TextEditingController(text: BackupService.defaultServer);
  final _email = TextEditingController();
  final _appPass = TextEditingController();
  final _path = TextEditingController(text: BackupService.defaultPath);
  final _newCat = TextEditingController();

  final Map<String, String> _pendingConfig = {};
  final Map<String, Timer?> _saveTimers = {};
  final Map<int, TextEditingController> _catControllers = {};
  final Set<int> _editingCatIds = {};
  final Set<int> _savingCatIds = {};

  bool _busy = false;
  bool _hasSnapshot = false;

  @override
  void initState() {
    super.initState();
    widget.onRegisterFlush?.call(_flushAllConfig);
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final cfg = await BackupConfig.load();
    if (!mounted) return;
    _applyLoaded('server', _server, cfg[BackupConfig.kServer]!);
    _applyLoaded('email', _email, cfg[BackupConfig.kEmail]!);
    _applyLoaded('pass', _appPass, cfg[BackupConfig.kPass]!);
    _applyLoaded('path', _path, cfg[BackupConfig.kPath]!);
    final snapshot = await BackupConfig.loadLocalSnapshot();
    if (!mounted) return;
    setState(() => _hasSnapshot = (snapshot['payload'] ?? '').isNotEmpty);
  }

  void _applyLoaded(String field, TextEditingController controller, String value) {
    if (!_pendingConfig.containsKey(field)) controller.text = value;
  }

  void _saveField(String field, String value) {
    _pendingConfig[field] = value;
    _saveTimers[field]?.cancel();
    _saveTimers[field] = Timer(const Duration(milliseconds: 250), () {
      _flushField(field);
    });
  }

  Future<void> _flushField(String field) async {
    final value = _pendingConfig[field];
    if (value == null) return;
    await BackupConfig.save(field, value);
    if (_pendingConfig[field] == value) _pendingConfig.remove(field);
  }

  Future<void> _flushAllConfig() async {
    for (final timer in _saveTimers.values) {
      timer?.cancel();
    }
    _saveTimers.clear();
    final entries = List<MapEntry<String, String>>.from(_pendingConfig.entries);
    _pendingConfig.clear();
    for (final entry in entries) {
      await BackupConfig.save(entry.key, entry.value);
    }
  }

  @override
  void dispose() {
    for (final timer in _saveTimers.values) {
      timer?.cancel();
    }
    for (final entry in _pendingConfig.entries) {
      BackupConfig.save(entry.key, entry.value);
    }
    for (final controller in _catControllers.values) {
      controller.dispose();
    }
    _server.dispose();
    _email.dispose();
    _appPass.dispose();
    _path.dispose();
    _newCat.dispose();
    super.dispose();
  }

  void _ensureCatControllers() {
    final ids = widget.state.categories.map((c) => c.id).toSet();
    for (final id in List<int>.from(_catControllers.keys)) {
      if (!ids.contains(id)) {
        _catControllers.remove(id)?.dispose();
        _editingCatIds.remove(id);
        _savingCatIds.remove(id);
      }
    }
    for (final c in widget.state.categories) {
      final controller = _catControllers.putIfAbsent(
        c.id,
        () => TextEditingController(text: c.name),
      );
      if (!_editingCatIds.contains(c.id) && controller.text != c.name) {
        controller.text = c.name;
      }
    }
  }

  Future<void> _addLevelCategory() async {
    final name = _newCat.text.trim();
    if (name.isEmpty) {
      widget.onToast('请填写类别名称');
      return;
    }
    if (widget.state.categories.any(
        (c) => normalizeCompareKey(c.name) == normalizeCompareKey(name))) {
      widget.onToast('已有同名类别');
      return;
    }
    final palette = widget.state.categories.length % T.paletteBg.length;
    await widget.state.addLevelCategory(name, palette);
    _newCat.clear();
    widget.onToast('类别已添加');
  }

  Future<void> _renameLevelCategory(LevelCategory c) async {
    _editingCatIds.remove(c.id);
    if (!_savingCatIds.add(c.id)) return;
    try {
      final controller = _catControllers[c.id];
      if (controller == null) return;
      final name = controller.text.trim();
      final current = widget.state.categories.firstWhere(
        (x) => x.id == c.id,
        orElse: () => c,
      );
      if (name.isEmpty) {
        widget.onToast('类别名称不能为空');
        controller.text = current.name;
        return;
      }
      if (normalizeCompareKey(name) == normalizeCompareKey(current.name)) {
        controller.text = current.name;
        return;
      }
      if (widget.state.categories.any((x) =>
          x.id != c.id &&
          normalizeCompareKey(x.name) == normalizeCompareKey(name))) {
        widget.onToast('已有同名类别');
        controller.text = current.name;
        return;
      }
      await widget.state.saveLevelCategory(
        LevelCategory(id: c.id, name: name, paletteIndex: current.paletteIndex),
      );
      if (mounted) setState(() {});
    } finally {
      _savingCatIds.remove(c.id);
    }
  }

  Future<void> _changeCategoryColor(LevelCategory c, int index) async {
    await widget.state.saveLevelCategory(
      LevelCategory(id: c.id, name: c.name, paletteIndex: index),
    );
  }

  Future<void> _deleteLevelCategory(LevelCategory c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除类别？'),
        content: Text('确定要删除「${c.name}」吗？该类别没有账号时才能删除。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: T.danger),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final deleted = await widget.state.deleteLevelCategory(c.id);
    if (!deleted) {
      widget.onToast('该类别还有账号，或至少需保留一个');
      return;
    }
    widget.onToast('类别已删除');
  }

  Future<String> _localPayload() async {
    final deviceId = await BackupConfig.deviceId();
    return BackupService.buildPayload(
      widget.state.categories,
      widget.state.accounts,
      deviceId: deviceId,
      updatedAt: stampNow(),
    );
  }

  Future<void> _backup() async {
    final email = _email.text.trim();
    final appPass = _appPass.text;
    if (email.isEmpty || appPass.isEmpty) {
      widget.onToast('请先填写坚果云邮箱和应用密码');
      return;
    }
    setState(() => _busy = true);
    try {
      final server = _server.text.trim();
      final path = _path.text.trim();
      final localPlain = await _localPayload();
      final localMeta = BackupService.parsePayload(localPlain)['meta'] as Map<String, dynamic>;

      await BackupService.ensureParentDirs(
        server: server,
        email: email,
        appPassword: appPass,
        remotePath: path,
      );

      final remoteRaw = await BackupService.downloadIfExists(
        server: server,
        email: email,
        appPassword: appPass,
        remotePath: path,
      );

      if (remoteRaw != null) {
        String remoteDesc;
        String remoteHash;
        try {
          final remotePlain = BackupService.decryptJson(
            remoteRaw,
            email: email,
            appPassword: appPass,
            remotePath: path,
          );
          final remoteParsed = BackupService.parsePayload(remotePlain);
          if (remoteParsed['legacy'] == true) {
            throw const FormatException(BackupService.legacyBackupHint);
          }
          final remoteMeta = remoteParsed['meta'] as Map<String, dynamic>;
          remoteDesc = _metaText(remoteMeta);
          remoteHash = (remoteMeta['hash'] as String?) ?? '__old_format__';
        } catch (_) {
          remoteDesc = '云端已有备份，但当前配置无法解密。${BackupService.legacyBackupHint}';
          remoteHash = '__unknown__';
        }
        if (remoteHash != localMeta['hash']) {
          if (!mounted) return;
          final proceed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('云端已有不同备份'),
              content: Text('$remoteDesc\n\n继续备份会覆盖云端文件。要继续吗？'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(foregroundColor: T.danger),
                  child: const Text('仍然覆盖'),
                ),
              ],
            ),
          );
          if (proceed != true) return;
        }
      }

      final encrypted = BackupService.encryptJson(
        localPlain,
        email: email,
        appPassword: appPass,
        remotePath: path,
      );
      await BackupService.upload(
        server: server,
        email: email,
        appPassword: appPass,
        remotePath: path,
        payload: encrypted,
        previousPayload: remoteRaw,
      );
      widget.onToast('备份成功');
    } catch (e) {
      widget.onToast('备份失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _metaText(Map<String, dynamic> meta) {
    final at = meta['updatedAt']?.toString() ?? '未知时间';
    final device = meta['deviceId']?.toString() ?? '未知设备';
    final cats = meta['categories']?.toString() ?? '?';
    final accs = meta['accounts']?.toString() ?? '?';
    return '备份时间：$at\n设备：$device\n数据：$cats 个类别 / $accs 个账号';
  }

  Future<void> _restore() async {
    final email = _email.text.trim();
    final appPass = _appPass.text;
    if (email.isEmpty || appPass.isEmpty) {
      widget.onToast('请填写邮箱和应用密码');
      return;
    }

    setState(() => _busy = true);
    Map<String, dynamic>? data;
    try {
      final server = _server.text.trim();
      final remotePath = _path.text.trim();
      final raw = await BackupService.download(
        server: server,
        email: email,
        appPassword: appPass,
        remotePath: remotePath,
      );
      final plain = BackupService.decryptJson(
        raw,
        email: email,
        appPassword: appPass,
        remotePath: remotePath,
      );
      data = BackupService.parsePayload(plain);
      if (data['legacy'] == true) {
        throw const FormatException(BackupService.legacyBackupHint);
      }
      final cats = data['categories'] as List<LevelCategory>;
      final accs = data['accounts'] as List<Account>;
      BackupService.validateData(cats, accs);
    } catch (e) {
      widget.onToast('读取备份失败：$e。若无法解密，${BackupService.legacyBackupHint}');
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (mounted) setState(() => _busy = false);
    if (!mounted) return;

    final meta = data['meta'] as Map<String, dynamic>;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从云端恢复？'),
        content: Text(
          '${_metaText(meta)}\n\n恢复会覆盖当前全部本地数据。恢复前会自动保存本地快照，可在设置页撤销。继续吗？',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: T.danger),
            child: const Text('确认恢复'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final at = stampNow();
      final snapshot = await _localPayload();
      await BackupConfig.saveLocalSnapshot(snapshot, at);
      await widget.state.replaceAll(
        data['categories'] as List<LevelCategory>,
        data['accounts'] as List<Account>,
      );
      if (mounted) setState(() => _hasSnapshot = true);
      widget.onToast('恢复成功');
    } catch (e) {
      widget.onToast('恢复失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoRestore() async {
    final snapshot = await BackupConfig.loadLocalSnapshot();
    final payload = snapshot['payload'] ?? '';
    if (payload.isEmpty) {
      widget.onToast('没有可撤销的本地快照');
      return;
    }
    Map<String, dynamic> data;
    try {
      data = BackupService.parsePayload(payload);
      BackupService.validateData(
        data['categories'] as List<LevelCategory>,
        data['accounts'] as List<Account>,
      );
    } catch (e) {
      widget.onToast('撤销失败：$e');
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('撤销上次恢复？'),
        content: Text('将用恢复前的本地快照覆盖当前数据。快照时间：${snapshot['at'] ?? '未知时间'}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: T.danger),
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await widget.state.replaceAll(
        data['categories'] as List<LevelCategory>,
        data['accounts'] as List<Account>,
      );
      await BackupConfig.clearLocalSnapshot();
      if (mounted) setState(() => _hasSnapshot = false);
      widget.onToast('已撤销恢复');
    } catch (e) {
      widget.onToast('撤销失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _ensureCatControllers();
    return Scaffold(
      backgroundColor: T.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('设置',
                        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
                    SizedBox(width: 9),
                    Text(appVersion,
                        style: TextStyle(fontSize: 15, color: T.teal, fontWeight: FontWeight.w700)),
                  ],
                ),
                GestureDetector(
                  onTap: () async {
                    await _flushAllConfig();
                    await widget.onBack();
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: T.surface,
                      border: Border.all(color: T.line),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.settings_outlined, size: 20, color: T.ink2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _Section('等级类别'),
            _catCard(),
            const SizedBox(height: 14),
            const _Section('坚果云备份'),
            _backupCard(),
          ],
        ),
      ),
    );
  }

  Widget _catCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: T.surface,
        border: Border.all(color: T.line2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          ...widget.state.categories.map((c) => _catRow(c)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: TextField(
                    controller: _newCat,
                    onSubmitted: (_) => _addLevelCategory(),
                    decoration: InputDecoration(
                      hintText: '新类别名称',
                      hintStyle: const TextStyle(color: T.ink3, fontSize: 12),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: T.line)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: T.line)),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              GestureDetector(
                onTap: _addLevelCategory,
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: T.line),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Text('添加', style: TextStyle(fontSize: 13, color: T.teal)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _catRow(LevelCategory c) {
    final controller = _catControllers[c.id]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            height: 30,
            child: Focus(
              onFocusChange: (hasFocus) {
                if (hasFocus) {
                  _editingCatIds.add(c.id);
                } else {
                  _renameLevelCategory(c);
                }
              },
              child: TextField(
                controller: controller,
                onEditingComplete: () => _renameLevelCategory(c),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: T.line)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: T.line)),
                ),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 5,
              children: List.generate(T.paletteBg.length, (i) {
                final sel = c.paletteIndex == i;
                return GestureDetector(
                  onTap: () => _changeCategoryColor(c, i),
                  child: Container(
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: T.paletteBg[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sel ? T.teal : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          GestureDetector(
            onTap: () => _deleteLevelCategory(c),
            child: const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.close, size: 17, color: T.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backupCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: T.surface,
        border: Border.all(color: T.line2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _settingField('服务器', _server, BackupConfig.kServer),
          _settingField('邮箱', _email, BackupConfig.kEmail),
          _settingField('第三方应用密码', _appPass, BackupConfig.kPass, obscure: true),
          _settingField('备份路径', _path, BackupConfig.kPath),
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              '备份加密使用坚果云应用密码，无需单独设置备份密码。',
              style: TextStyle(fontSize: 11, color: T.ink3),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _backup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: T.teal,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('立即备份'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: _busy ? null : _restore,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: T.ink,
                      side: const BorderSide(color: T.line),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('从云端恢复'),
                  ),
                ),
              ),
            ],
          ),
          if (_hasSnapshot)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : _undoRestore,
                child: const Text('撤销上次恢复', style: TextStyle(fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _settingField(String label, TextEditingController c, String field,
      {bool obscure = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: T.ink3)),
          const SizedBox(height: 3),
          TextField(
            controller: c,
            obscureText: obscure,
            onChanged: (v) => _saveField(field, v),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: const BorderSide(color: T.line)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: const BorderSide(color: T.line)),
            ),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  const _Section(this.title);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 7),
      child: Text(title, style: const TextStyle(fontSize: 13, color: T.ink2)),
    );
  }
}
