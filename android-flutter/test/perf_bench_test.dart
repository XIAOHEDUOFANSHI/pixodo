// Rough paint-time benchmark for the custom painters (no assertions on absolute ms,
// just prints numbers so regressions are visible).
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixodo/palettes.dart';
import 'package:pixodo/room3d.dart';
import 'package:pixodo/scene.dart';
import 'package:pixodo/core.dart';

double _time(Size size, void Function(Canvas) draw, {int n = 200}) {
  final sw = Stopwatch()..start();
  for (var i = 0; i < n; i++) {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    draw(c);
    rec.endRecording();
  }
  sw.stop();
  return sw.elapsedMicroseconds / n / 1000.0; // ms per paint
}

void main() {
  test('painters are cheap enough for 144 fps (6.9 ms budget per frame)', () {
    final pal = paletteFor('night');
    final size = const Size(1080, 1920);
    for (final bg in ['hills', 'sea', 'city', 'desert']) {
      final lp = LandscapePainter(pal: pal, phase: 0.37, bg: bg);
      final ms = _time(size, (c) => lp.paint(c, size));
      // ignore: avoid_print
      print('LandscapePainter($bg): ${ms.toStringAsFixed(2)} ms');
      expect(ms, lessThan(6.9));
    }
    final dots = DotsPainter(pal.dots);
    final dms = _time(size, (c) => dots.paint(c, size), n: 50);
    // ignore: avoid_print
    print('DotsPainter: ${dms.toStringAsFixed(2)} ms');
    expect(dms, lessThan(6.9));

    final jar = JarPainter(pal: pal, coins: 9, dropT: 0.4);
    final jms = _time(const Size(330, 412), (c) => jar.paint(c, const Size(330, 412)));
    // ignore: avoid_print
    print('JarPainter(9 coins): ${jms.toStringAsFixed(2)} ms');
    expect(jms, lessThan(6.9));

    final cat = Core.instance.catalog();
    final items = (cat['items'] as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final boxes = <VoxBox>[];
    for (final it in items) {
      for (final b in it['boxes'] as List) {
        boxes.add(VoxBox.fromJson((b as Map).cast<String, dynamic>()));
      }
    }
    final room = RoomPainter(pal: pal, owned: boxes, w: 12, d: 12, h: 7, yaw: 45);
    final rms = _time(const Size(640, 400), (c) => room.paint(c, const Size(640, 400)));
    // ignore: avoid_print
    print('RoomPainter(all 20 items, ${boxes.length} boxes): ${rms.toStringAsFixed(2)} ms');
    expect(rms, lessThan(6.9));

    final crops = [for (var i = 0; i < 11; i++) {'minutes': (i % 4) * 15 + 10, 'dead': i == 3}];
    final farm = FarmPainter(pal: pal, crops: crops, growing: 0.5);
    final fms = _time(const Size(340, 255), (c) => farm.paint(c, const Size(340, 255)));
    // ignore: avoid_print
    print('FarmPainter(11 crops): ${fms.toStringAsFixed(2)} ms');
    expect(fms, lessThan(6.9));
  });
}
