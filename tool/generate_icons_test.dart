// Generates every launcher / splash icon from the vector logo in
// lib/ui/widgets/logo.dart, so the app icon always matches the in-app logo.
//
// Run after changing the logo:
//   flutter test tool/generate_icons_test.dart
//
// (It lives in tool/, not test/, so the normal `flutter test` run does not
// rewrite the icons.)
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartgrama/ui/widgets/logo.dart';

const _density = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

Future<ui.Image> _render(int px, List<SmartGramaMarkPainter> layers) {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  for (final l in layers) {
    l.paint(canvas, Size.square(px.toDouble()));
  }
  return rec.endRecording().toImage(px, px);
}

Future<Uint8List> _png(ui.Image img) async =>
    (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

Future<void> _write(String path, int px, List<SmartGramaMarkPainter> layers, {bool opaque = false}) async {
  final img = await _render(px, layers);
  final bytes = opaque ? await _rgbPng(img) : await _png(img);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes);
}

/// PNG without an alpha channel (App Store rejects icons that have one).
Future<Uint8List> _rgbPng(ui.Image img) async {
  final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
  final w = img.width, h = img.height;
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0); // filter: none
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      raw.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }
  Uint8List chunk(String type, List<int> data) {
    final body = [...ascii.encode(type), ...data];
    return Uint8List.fromList([..._u32(data.length), ...body, ..._u32(_crc32(body))]);
  }

  final ihdr = [..._u32(w), ..._u32(h), 8, 2, 0, 0, 0]; // 8-bit RGB
  return Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ...chunk('IHDR', ihdr),
    ...chunk('IDAT', ZLibEncoder(level: 9).convert(raw.toBytes())),
    ...chunk('IEND', const []),
  ]);
}

List<int> _u32(int v) => [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

// Variants.
const _tile = SmartGramaMarkPainter(cornerRadius: 0.235); // rounded tile
const _legacyAndroid = SmartGramaMarkPainter(cornerRadius: 0.22, inset: 0.04);
const _square = SmartGramaMarkPainter(); // full bleed; OS applies the mask
const _macos = SmartGramaMarkPainter(cornerRadius: 0.225, inset: 100 / 1024);
const _adaptiveBg = SmartGramaMarkPainter(layer: LogoLayer.background, inset: 1 / 6);
const _adaptiveFg = SmartGramaMarkPainter(layer: LogoLayer.foreground, inset: 1 / 6);
const _adaptiveMono = SmartGramaMarkPainter(layer: LogoLayer.monochrome, inset: 1 / 6);
const _maskableBg = SmartGramaMarkPainter(layer: LogoLayer.background, inset: 0.1);
const _maskableFg = SmartGramaMarkPainter(layer: LogoLayer.foreground, inset: 0.1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generate launcher icons', () async {
    // ── Android ──
    const res = 'android/app/src/main/res';
    for (final e in _density.entries) {
      final d = e.value;
      await _write('$res/mipmap-${e.key}/ic_launcher.png', (48 * d).round(), [_legacyAndroid]);
      await _write('$res/drawable-${e.key}/ic_launcher_background.png', (108 * d).round(), [_adaptiveBg]);
      await _write('$res/drawable-${e.key}/ic_launcher_foreground.png', (108 * d).round(), [_adaptiveFg]);
      await _write('$res/drawable-${e.key}/ic_launcher_monochrome.png', (108 * d).round(), [_adaptiveMono]);
      await _write('$res/drawable-${e.key}/splash_logo.png', (112 * d).round(), [_tile]);
    }

    // ── iOS (opaque, square: iOS rounds the corners itself) ──
    const ios = 'ios/Runner/Assets.xcassets';
    final iosSet = jsonDecode(File('$ios/AppIcon.appiconset/Contents.json').readAsStringSync()) as Map;
    for (final img in (iosSet['images'] as List).cast<Map>()) {
      final pt = double.parse((img['size'] as String).split('x').first);
      final scale = double.parse((img['scale'] as String).replaceAll('x', ''));
      await _write('$ios/AppIcon.appiconset/${img['filename']}', (pt * scale).round(), [_square], opaque: true);
    }
    for (final s in [1, 2, 3]) {
      await _write('$ios/LaunchImage.imageset/LaunchImage${s == 1 ? '' : '@${s}x'}.png', 120 * s, [_tile]);
    }

    // ── macOS ──
    const mac = 'macos/Runner/Assets.xcassets/AppIcon.appiconset';
    final macSet = jsonDecode(File('$mac/Contents.json').readAsStringSync()) as Map;
    final macDone = <String>{};
    for (final img in (macSet['images'] as List).cast<Map>()) {
      final file = img['filename'] as String;
      if (!macDone.add(file)) continue;
      final pt = double.parse((img['size'] as String).split('x').first);
      final scale = double.parse((img['scale'] as String).replaceAll('x', ''));
      await _write('$mac/$file', (pt * scale).round(), [_macos]);
    }

    // ── Web ──
    await _write('web/favicon.png', 32, [_tile]);
    for (final px in [192, 512]) {
      await _write('web/icons/Icon-$px.png', px, [_tile]);
      await _write('web/icons/Icon-maskable-$px.png', px, [_maskableBg, _maskableFg]);
    }

    // ── Windows (.ico holding PNG images) ──
    const icoSizes = [16, 24, 32, 48, 64, 128, 256];
    final pngs = [for (final s in icoSizes) await _png(await _render(s, [_tile]))];
    final ico = BytesBuilder()..add([0, 0, 1, 0, icoSizes.length & 255, icoSizes.length >> 8]);
    var offset = 6 + 16 * icoSizes.length;
    for (var i = 0; i < icoSizes.length; i++) {
      final s = icoSizes[i] >= 256 ? 0 : icoSizes[i];
      final len = pngs[i].length;
      ico.add([s, s, 0, 0, 1, 0, 32, 0, len & 255, (len >> 8) & 255, (len >> 16) & 255, len >> 24,
          offset & 255, (offset >> 8) & 255, (offset >> 16) & 255, offset >> 24]);
      offset += len;
    }
    for (final p in pngs) {
      ico.add(p);
    }
    File('windows/runner/resources/app_icon.ico').writeAsBytesSync(ico.toBytes());
  });
}
