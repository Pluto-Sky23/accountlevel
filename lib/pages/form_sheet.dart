import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../state.dart';
import '../models.dart';
import '../name_block.dart';

/// 新增/编辑弹层：方案一，从状态栏下方开始，完全遮住列表。
class FormSheet extends StatefulWidget {
  final AppState state;
  final Account? editing;
  final Future<bool> Function() onDuplicate;
  const FormSheet({
    super.key,
    required this.state,
    this.editing,
    required this.onDuplicate,
  });

  @override
  State<FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<FormSheet> {
  final _app = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  late int _categoryId;

  @override
  void initState() {
    super.initState();
    final a = widget.editing;
    _app.text = a?.app ?? '';
    _username.text = a?.username ?? '';
    _email.text = a?.email ?? '';
    _phone.text = a?.phone ?? '';
    _note.text = a?.note ?? '';
    final cats = widget.state.categories;
    _categoryId = a?.categoryId ?? (cats.isEmpty ? 0 : cats.first.id);
  }

  @override
  void dispose() {
    _app.dispose();
    _username.dispose();
    _email.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<Account?> _save() async {
    final app = _app.text.trim();
    if (app.isEmpty) {
      _toast('请填写应用名称');
      return null;
    }
    final username = _username.text.trim();
    if (widget.state.isDuplicate(app, username, excludeId: widget.editing?.id)) {
      final shouldContinue = await widget.onDuplicate();
      if (!shouldContinue) return null;
    }

    final Account saved;
    if (widget.editing != null) {
      final a = widget.editing!.copy()
        ..categoryId = _categoryId
        ..app = app
        ..username = username
        ..email = _email.text.trim()
        ..phone = _phone.text.trim()
        ..note = _note.text.trim();
      saved = await widget.state.updateAccount(a);
      _toast('已保存修改');
    } else {
      saved = await widget.state.addAccount(
        categoryId: _categoryId,
        app: app,
        username: username,
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
      );
      _toast('账号已添加');
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (mounted) Navigator.pop(context, saved);
    return saved;
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Container(
        color: T.surface,
        padding: EdgeInsets.fromLTRB(18, 18, 18, 20 + viewInsets),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(widget.editing != null ? '编辑账号' : '新增账号',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        border: Border.all(color: T.line),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(Icons.close, size: 17, color: T.ink2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _label('应用名称'),
              _input(_app, '例如：微信'),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: _app,
                builder: (context, _) => Row(
                  children: [
                    NameBlock(name: _app.text.isEmpty ? '新' : _app.text, size: 40),
                    const SizedBox(width: 10),
                    const Text('色块由应用名自动生成',
                        style: TextStyle(fontSize: 12, color: T.ink3)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _label('密码类别'),
              Wrap(
                spacing: 7,
                children: widget.state.categories.map((c) {
                  final idx = c.paletteIndex;
                  final sel = c.id == _categoryId;
                  return GestureDetector(
                    onTap: () => setState(() => _categoryId = c.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? T.paletteBg[idx % T.paletteBg.length] : T.surface,
                        border: Border.all(
                            color: sel
                                ? T.paletteFg[idx % T.paletteFg.length]
                                : T.line),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        c.name,
                        style: TextStyle(
                          fontSize: 13,
                          color: sel
                              ? T.paletteFg[idx % T.paletteFg.length]
                              : T.ink2,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              _label('账号名 / 用户名'),
              _input(_username, '选填'),
              const SizedBox(height: 10),
              _label('绑定邮箱'),
              _input(_email, '选填'),
              const SizedBox(height: 10),
              _label('绑定手机号'),
              _input(_phone, '选填'),
              const SizedBox(height: 10),
              _label('备注'),
              _input(_note, '选填', multiline: true),
              const SizedBox(height: 16),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: T.teal,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Text('保存'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Text(text, style: const TextStyle(fontSize: 12, color: T.ink2)),
      );

  Widget _input(TextEditingController c, String hint, {bool multiline = false}) {
    return TextField(
      controller: c,
      maxLines: multiline ? 3 : 1,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: T.ink3, fontSize: 13),
        filled: true,
        fillColor: T.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: T.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: T.line)),
      ),
      style: const TextStyle(fontSize: 14, color: T.ink),
    );
  }
}
