import 'package:flutter/material.dart';
import '../theme.dart';
import '../state.dart';
import '../models.dart';
import '../name_block.dart';

/// 详情页浮层。覆盖在列表上方，含返回、字段、编辑删除。
class DetailPage extends StatelessWidget {
  final AppState state;
  final Account account;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const DetailPage({
    super.key,
    required this.state,
    required this.account,
    required this.onBack,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cat = state.catById(account.categoryId);
    final idx = cat?.paletteIndex ?? 0;
    return Positioned.fill(
      child: Container(
        color: T.bg,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: onBack,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: T.surface,
                          border: Border.all(color: T.line),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back_ios_new, size: 18, color: T.ink2),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Text('账号详情',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: T.surface,
                        border: Border.all(color: T.line2),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Row(
                        children: [
                          NameBlock(name: account.app, size: 44, radius: 12, fontSize: 15),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(account.app,
                                    style: const TextStyle(
                                        fontSize: 18, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text('最近修改 ${shortDate(account.updated)}',
                                    style: const TextStyle(fontSize: 12, color: T.ink3)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: T.paletteBg[idx % T.paletteBg.length],
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(cat?.name ?? '',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: T.paletteFg[idx % T.paletteFg.length])),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: T.surface,
                        border: Border.all(color: T.line2),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Column(
                        children: [
                          _field('账号名 / 用户名', account.username),
                          _field('绑定邮箱', account.email),
                          _field('绑定手机号', account.phone),
                          _field('备注', account.note),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              onPressed: onEdit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: T.teal,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13)),
                              ),
                              child: const Text('编辑'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: onDelete,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: T.danger,
                                side: const BorderSide(color: T.dangerLine),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13)),
                              ),
                              child: const Text('删除'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: T.line2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: T.ink3)),
          const SizedBox(height: 5),
          Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(fontSize: 14, color: T.ink),
          ),
        ],
      ),
    );
  }
}
