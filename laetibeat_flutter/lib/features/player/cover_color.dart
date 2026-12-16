import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_color_utilities/material_color_utilities.dart' as mcu;

/// Artwork-derived palette information used by the playback page.
class CoverPalette {
  const CoverPalette({
    required this.seedColor,
    required this.averageColor,
    required this.averageLuminance,
    required this.isMonochrome,
  });

  final ui.Color seedColor;
  final ui.Color averageColor;
  final double averageLuminance;
  final bool isMonochrome;

  static const CoverPalette fallback = CoverPalette(
    seedColor: ui.Color(0xFF6750A4),
    averageColor: ui.Color(0xFF6750A4),
    averageLuminance: 0.18,
    isMonochrome: false,
  );
}

/// Extracts a Rhythm-style artwork palette:
///
/// - downscale to 128px
/// - ignore alpha / composite semi-transparent pixels over neutral gray
/// - QuantizerCelebi quantization
/// - neutral artwork detection
/// - 12 hue-bin clustering with population / tone / chroma scoring
///
/// The old implementation selected the most frequent raw RGB bucket, which
/// made black borders, transparent pixels, and grayscale backgrounds win too
/// often and produced pure black/white player backgrounds.
Future<CoverPalette> extractCoverPalette(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 128,
      allowUpscaling: false,
    );
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final int w = img.width;
    final int h = img.height;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    codec.dispose();
    if (data == null || w <= 0 || h <= 0) return CoverPalette.fallback;

    final Uint8List rgba = data.buffer.asUint8List();
    final List<int> pixels = <int>[];
    var totalR = 0;
    var totalG = 0;
    var totalB = 0;
    var count = 0;

    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final int alpha = rgba[i + 3];
      if (alpha < 32) continue;

      int r = rgba[i];
      int g = rgba[i + 1];
      int b = rgba[i + 2];
      if (alpha < 255) {
        // Transparent PNGs often store RGB=0 in fully transparent areas.
        // Composite partial alpha over neutral gray instead of treating it
        // as black.
        final double a = alpha / 255.0;
        r = (r * a + 128 * (1 - a)).round();
        g = (g * a + 128 * (1 - a)).round();
        b = (b * a + 128 * (1 - a)).round();
      }

      pixels.add((0xFF << 24) | (r << 16) | (g << 8) | b);
      totalR += r;
      totalG += g;
      totalB += b;
      count++;
    }

    if (pixels.isEmpty || count == 0) return CoverPalette.fallback;

    final ui.Color average = ui.Color.fromARGB(
      255,
      totalR ~/ count,
      totalG ~/ count,
      totalB ~/ count,
    );

    final result = await mcu.QuantizerCelebi().quantize(pixels, 128);
    final Map<int, int> colors = result.colorToCount;
    if (colors.isEmpty) {
      return CoverPalette(
        seedColor: average,
        averageColor: average,
        averageLuminance: average.computeLuminance(),
        isMonochrome: false,
      );
    }

    final bool neutral = _isMostlyNeutral(colors);
    final int seed = neutral
        ? _dominantNeutral(colors, average)
        : _scoreColorfulCluster(colors, average);

    final ui.Color seedColor = ui.Color(seed);
    return CoverPalette(
      seedColor: seedColor,
      averageColor: average,
      averageLuminance: average.computeLuminance(),
      isMonochrome: neutral,
    );
  } catch (_) {
    return CoverPalette.fallback;
  }
}

Future<ui.Color> dominantCoverColor(Uint8List bytes) async {
  return (await extractCoverPalette(bytes)).seedColor;
}

bool _isMostlyNeutral(Map<int, int> colors) {
  var totalPopulation = 0.0;
  var neutralPopulation = 0.0;
  var highChromaPopulation = 0.0;
  var weightedChroma = 0.0;

  for (final entry in colors.entries) {
    final int population = entry.value;
    if (population <= 0) continue;
    final hct = mcu.Hct.fromInt(entry.key);
    final bool grayscale = _isNearGrayscale(entry.key);
    final double chroma = grayscale ? 0.0 : hct.chroma;

    totalPopulation += population;
    weightedChroma += chroma * population;
    if (chroma <= 8.0 || grayscale) neutralPopulation += population;
    if (chroma >= 16.0 && !grayscale) highChromaPopulation += population;
  }

  if (totalPopulation <= 0) return false;
  final double neutralRatio = neutralPopulation / totalPopulation;
  final double chromaticRatio = 1.0 - neutralRatio;
  final double highChromaRatio = highChromaPopulation / totalPopulation;
  final double meanChroma = weightedChroma / totalPopulation;

  return chromaticRatio < 0.10 ||
      neutralRatio >= 0.80 ||
      (meanChroma <= 8.0 && highChromaRatio <= 0.04);
}

int _dominantNeutral(Map<int, int> colors, ui.Color fallback) {
  int? best;
  int bestPopulation = -1;
  for (final entry in colors.entries) {
    if (entry.value <= bestPopulation) continue;
    if (_isNearGrayscale(entry.key) || mcu.Hct.fromInt(entry.key).chroma <= 8) {
      best = entry.key;
      bestPopulation = entry.value;
    }
  }
  return best ?? fallback.toARGB32();
}

int _scoreColorfulCluster(Map<int, int> colors, ui.Color fallback) {
  final colorful = <MapEntry<int, int>>[];
  for (final entry in colors.entries) {
    if (entry.value <= 0) continue;
    if (!_isNearGrayscale(entry.key) &&
        mcu.Hct.fromInt(entry.key).chroma >= 6.0) {
      colorful.add(entry);
    }
  }
  if (colorful.isEmpty) {
    return colors.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  final hueBins = List<double>.filled(12, 0);
  final hueBinColors = List<List<MapEntry<int, int>>>.generate(
    12,
    (_) => <MapEntry<int, int>>[],
  );
  for (final entry in colorful) {
    final hct = mcu.Hct.fromInt(entry.key);
    final int bin = ((hct.hue % 360) / 30).floor().clamp(0, 11);
    hueBins[bin] += entry.value;
    hueBinColors[bin].add(entry);
  }

  var bestBin = 0;
  var maxPopulation = 0.0;
  for (var i = 0; i < hueBins.length; i++) {
    if (hueBins[i] > maxPopulation) {
      maxPopulation = hueBins[i];
      bestBin = i;
    }
  }

  final cluster = hueBinColors[bestBin];
  if (cluster.isEmpty) {
    return colorful.reduce((a, b) => a.value >= b.value ? a : b).key;
  }
  if (maxPopulation <= 0) return fallback.toARGB32();

  var bestColor = cluster.first.key;
  var bestScore = double.negativeInfinity;
  for (final entry in cluster) {
    final hct = mcu.Hct.fromInt(entry.key);
    final double populationScore = entry.value / maxPopulation * 100.0;
    final double tonePenalty = switch (hct.tone) {
      < 20 => (20 - hct.tone) * 2,
      > 85 => (hct.tone - 85) * 2,
      _ => 0,
    };
    final double chromaBonus = hct.chroma.clamp(0.0, 60.0) * 0.5;
    final double score = populationScore - tonePenalty + chromaBonus;
    if (score > bestScore) {
      bestScore = score;
      bestColor = entry.key;
    }
  }
  return bestColor;
}

bool _isNearGrayscale(int argb) {
  final int r = (argb >> 16) & 0xFF;
  final int g = (argb >> 8) & 0xFF;
  final int b = argb & 0xFF;
  return math.max(
        math.max((r - g).abs(), (g - b).abs()),
        (r - b).abs(),
      ) <=
      10;
}
