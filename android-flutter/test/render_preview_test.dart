// Renders the Dart 3D room painter + shop thumbnails to PNG so the port can be eyeballed.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pixodo/core.dart';
import 'package:pixodo/palettes.dart';
import 'package:pixodo/room3d.dart';

void main() {
  testWidgets('render the 3D room with every item', (tester) async {
    tester.view.physicalSize = const Size(640, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final cat = Core.instance.catalog();
    final items = (cat['items'] as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final room = (cat['room'] as Map).cast<String, dynamic>();
    final boxes = <VoxBox>[];
    for (final it in items) {
      for (final b in (it['boxes'] as List)) {
        boxes.add(VoxBox.fromJson((b as Map).cast<String, dynamic>()));
      }
    }

    final pal = paletteFor('night');
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 640,
          height: 400,
          child: ColoredBox(
            color: pal.bg,
            child: CustomPaint(
              painter: RoomPainter(
                pal: pal,
                owned: boxes,
                w: (room['w'] as num).toDouble(),
                d: (room['d'] as num).toDouble(),
                h: (room['h'] as num).toDouble(),
                yaw: 45,
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    File('../preview-dart-room.png').writeAsBytesSync(bytes!);
    expect(bytes.length, greaterThan(1000));
  });
}
