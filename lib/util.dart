/// 统一比较键：去首尾、合并空白、全角转半角、英文小写。
/// 用于账号查重、类别同名检查；不改变实际存储值。
String normalizeCompareKey(String value) {
  final buffer = StringBuffer();
  for (final rune in value.trim().runes) {
    if (rune >= 0xFF01 && rune <= 0xFF5E) {
      buffer.writeCharCode(rune - 0xFEE0);
    } else if (rune == 0x3000) {
      buffer.write(' ');
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}
