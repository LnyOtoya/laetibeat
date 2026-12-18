import 'package:material_3_expressive/material_3_expressive.dart';

/// 将 enum 名称转换成适合显示的名称，例如 cookie12Sided -> Cookie12 Sided。
String coverShapeLabel(M3EShapeKind kind) {
  final spaced = kind.name.replaceAllMapped(
    RegExp(r'(?<=[a-z0-9])(?=[A-Z])'),
    (_) => ' ',
  );
  if (spaced.isEmpty) return spaced;
  return spaced[0].toUpperCase() + spaced.substring(1);
}
