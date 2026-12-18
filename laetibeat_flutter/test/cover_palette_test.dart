import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/features/player/cover_color.dart';
import 'package:material_ui/material_ui.dart';

Future<Uint8List> _png(void Function(ui.Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  paint(canvas);
  final image = await recorder.endRecording().toImage(64, 64);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('grayscale artwork is detected as monochrome', (tester) async {
    final palette = await tester.runAsync(() async {
      final bytes = await _png((canvas) {
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 64, 64),
          Paint()..color = const Color(0xFF888888),
        );
      });
      return extractCoverPalette(bytes);
    });
    expect(palette!.isMonochrome, isTrue);
    expect(palette.seedColor.computeLuminance(), greaterThan(0.1));
  });

  testWidgets('transparent areas do not force a black seed', (tester) async {
    final palette = await tester.runAsync(() async {
      final bytes = await _png((canvas) {
        canvas.drawRect(
          const Rect.fromLTWH(20, 20, 24, 24),
          Paint()..color = const Color(0xFFFF1744),
        );
      });
      return extractCoverPalette(bytes);
    });
    expect(palette!.isMonochrome, isFalse);
    expect(palette.seedColor.r, greaterThan(palette.seedColor.b));
    expect(palette.seedColor.computeLuminance(), greaterThan(0.02));
  });
}
