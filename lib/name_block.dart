import 'package:flutter/material.dart';
import 'theme.dart';

/// 名称色块文字：取应用名前两个字符（中文两字，英文两字母）。
String blockText(String name) {
  if (name.isEmpty) return '?';
  return name.substring(0, name.length < 2 ? name.length : 2);
}

/// 名称码元求和 ÷ 7 取余，映射固定色板；同一名称永远同色。
int colorIndex(String name) {
  var sum = 0;
  for (final unit in name.codeUnits) {
    sum += unit;
  }
  return sum % T.paletteBg.length;
}

/// 名称色块组件。size 为逻辑像素边长。
class NameBlock extends StatelessWidget {
  final String name;
  final double size;
  final double radius;
  final double fontSize;
  const NameBlock({
    super.key,
    required this.name,
    this.size = 40,
    this.radius = 11,
    this.fontSize = 14,
  });

  @override
  Widget build(BuildContext context) {
    final idx = colorIndex(name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: T.paletteBg[idx],
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Text(
        blockText(name),
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          color: T.paletteFg[idx],
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
