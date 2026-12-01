import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../state.dart';
import '../models.dart';
import '../name_block.dart';
import 'detail_page.dart';
import 'form_sheet.dart';
import 'settings_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final state = AppState();
  final _search = TextEditingController();
  int _page = 0; // 0 账号, 1 设置
  Account? _detail;
  Future<void> Function()? _flushSettings;

  @override
  void initState() {
    super.initState();
    state.addListener(_onState);
    state.load();
  }

  void _onState() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    state.removeListener(_onState);
    _search.dispose();
    super.dispose();
  }

  void _go(int page) {
    HapticFeedback.lightImpact();
    setState(() {
      _detail = null;
      _page = page;
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Future<Account?> _openForm({Account? editing}) async {
    HapticFeedback.lightImpact();
    return showModalBottomSheet<Account?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FormSheet(
        state: state,
        editing: editing,
        onDuplicate: _confirmDuplicate,
      ),
    );
  }

  Future<bool> _confirmDuplicate() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('疑似重复账号'),
        content: const Text(
          '应用名和账号名与现有记录相同，或仅大小写、全半角、空格不同。仍要继续录入吗？',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: T.teal),
            child: const Text('继续录入'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _openDetail(Account a) {
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _detail = a);
  }

  Future<void> _confirmDelete(Account a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除账号？'),
        content: Text('确定要删除「${a.app}」吗？删除后无法恢复。'),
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
    if (ok == true) {
      await state.deleteAccount(a.id);
      setState(() => _detail = null);
      _toast('已删除');
    }
  }

  Future<bool> _onPop() async {
    if (_detail != null) {
      setState(() => _detail = null);
      return false;
    }
    if (_page == 1) {
      await _flushSettings?.call();
      _go(0);
      return false;
    }
    await SystemNavigator.pop();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _onPop();
      },
      child: Scaffold(
        backgroundColor: T.bg,
        body: SafeArea(
          child: Stack(
            children: [
              _page == 0
                  ? _home()
                  : SettingsPage(
                      state: state,
                      onBack: () async {
                        await _flushSettings?.call();
                        _go(0);
                      },
                      onToast: _toast,
                      onRegisterFlush: (flush) => _flushSettings = flush,
                    ),
              if (_detail != null && _page == 0)
                DetailPage(
                  state: state,
                  account: _detail!,
                  onBack: () => setState(() => _detail = null),
                  onEdit: () async {
                    final updated = await _openForm(editing: _detail);
                    if (updated != null && mounted) {
                      setState(() => _detail = updated);
                    }
                  },
                  onDelete: () => _confirmDelete(_detail!),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _home() {
    final list = state.filtered;
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text('账号等级',
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                      const SizedBox(width: 9),
                      Text('${state.accounts.length} 个',
                          style: const TextStyle(fontSize: 15, color: T.teal, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => _go(1),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: T.surface,
                        border: Border.all(color: T.line),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.settings_outlined, size: 20, color: T.ink2),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: TextField(
                controller: _search,
                onChanged: (v) => state.setQuery(v),
                decoration: InputDecoration(
                  hintText: '搜索应用 / 账号 / 邮箱 / 备注 / 类别',
                  hintStyle: const TextStyle(color: T.ink3, fontSize: 14),
                  prefixIcon: const Icon(Icons.search, size: 18, color: T.ink3),
                  filled: true,
                  fillColor: T.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: T.line)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: T.line)),
                ),
                style: const TextStyle(fontSize: 14, color: T.ink),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(
                      child: Text('没有匹配的账号', style: TextStyle(color: T.ink3, fontSize: 13)),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
                      children: _buildList(list),
                    ),
            ),
          ],
        ),
        Positioned(
          right: 20,
          bottom: 24,
          child: GestureDetector(
            onTap: () => _openForm(),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: T.teal,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: T.teal.withOpacity(0.38),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 26),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildList(List<Account> list) {
    final widgets = <Widget>[];
    final searching = state.query.trim().isNotEmpty;
    if (searching) {
      widgets.add(_groupTitle('搜索结果', list.length));
      for (final a in list) {
        widgets.add(_row(a));
      }
      return widgets;
    }
    for (final cat in state.categories) {
      final group = list.where((a) => a.categoryId == cat.id).toList();
      if (group.isEmpty) continue;
      widgets.add(_groupTitle(cat.name, group.length));
      for (final a in group) {
        widgets.add(_row(a));
      }
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }

  Widget _groupTitle(String name, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$name · $count', style: const TextStyle(fontSize: 13, color: T.ink2)),
          const Text('密码类别', style: TextStyle(fontSize: 12, color: T.ink3)),
        ],
      ),
    );
  }

  Widget _row(Account a) {
    final cat = state.catById(a.categoryId);
    final idx = cat?.paletteIndex ?? 0;
    return GestureDetector(
      onTap: () => _openDetail(a),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: T.surface,
          border: Border.all(color: T.line2),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            NameBlock(name: a.app, size: 40),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.app,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(a.subtitle,
                      style: const TextStyle(fontSize: 12, color: T.ink3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: T.paletteBg[idx % T.paletteBg.length],
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                cat?.name ?? '',
                style: TextStyle(
                    fontSize: 12, color: T.paletteFg[idx % T.paletteFg.length]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
