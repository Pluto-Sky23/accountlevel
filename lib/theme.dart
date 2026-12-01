import 'package:flutter/material.dart';

/// 全局设计 Token。数值按确认的规范包，颜色为 [品牌]/[通用] 取值。
class T {
  static const bg = Color(0xFFF5F7F6);
  static const surface = Color(0xFFFFFFFF);
  static const surface3 = Color(0xFFEEF2EF);
  static const ink = Color(0xFF16241F);
  static const ink2 = Color(0xFF5B6B64);
  static const ink3 = Color(0xFF93A09A);
  static const line = Color(0xFFE5EAE7);
  static const line2 = Color(0xFFEEF2EF);
  static const teal = Color(0xFF0F6E56);
  static const tealB = Color(0xFF1D9E75);
  static const tealTop = Color(0xFF14926F);
  static const tealBottom = Color(0xFF0A5142);
  static const danger = Color(0xFFA32D2D);
  static const blue = Color(0xFF185FA5);
  static const dangerLine = Color(0xFFE8C7C7);

  /// 名称色块固定 7 色板：名称码元求和取余分配。
  static const List<Color> paletteBg = [
    Color(0xFFFCEBEB),
    Color(0xFFFAEEDA),
    Color(0xFFE6F1FB),
    Color(0xFFE1F5EE),
    Color(0xFFEEEDFE),
    Color(0xFFFBEAF0),
    Color(0xFFEAF3DE),
  ];
  static const List<Color> paletteFg = [
    Color(0xFFA32D2D),
    Color(0xFF854F0B),
    Color(0xFF185FA5),
    Color(0xFF0F6E56),
    Color(0xFF534AB7),
    Color(0xFF993556),
    Color(0xFF3B6D11),
  ];

  static const tealGradient = LinearGradient(
    colors: [tealTop, tealBottom],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const shadow1 = [
    BoxShadow(color: Color(0x0A103026), blurRadius: 2, offset: Offset(0, 1)),
  ];
  static const shadow2 = [
    BoxShadow(color: Color(0x12103026), blurRadius: 18, offset: Offset(0, 6)),
  ];
}

class Motion {
  static const curve = Cubic(0.2, 0.8, 0.2, 1.0);
  static const dur = Duration(milliseconds: 300);
  static const durFast = Duration(milliseconds: 200);
}
