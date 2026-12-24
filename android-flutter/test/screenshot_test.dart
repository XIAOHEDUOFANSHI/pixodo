// Renders the real app UI (with the real Rust core) to PNGs so the layout
// can be eyeballed without a device.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pixodo/core.dart';
import 'package:pixodo/main.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final f = File('../preview-app-$name.png');
  f.writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('wrote ${f.path}');
}

Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _loadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final loader = FontLoader('Fusion');
    loader.addFont(rootBundle.load('assets/fonts/FusionPixel-12px-Proportional-zh_hans.ttf'));
    await loader.load();
    final mf = File('../../toolchain/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    if (mf.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(mf.readAsBytesSync())));
      await l.load();
    }
  });
}

void main() {
  testWidgets('welcome screen (first run)', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await _loadFonts(tester);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: const PixodoApp()));
    await tester.pump();
    await _settle(tester);
    expect(find.text("LET'S START"), findsOneWidget);
    await _shot(tester, key, 'welcome');

    await tester.pumpWidget(const SizedBox());
    await _settle(tester, 1);
  });

  testWidgets('app screens (demo state, night + sakura)', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final today = DateTime.now();
    final day = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final demo = Core.instance.demo(day);
    SharedPreferences.setMockInitialValues({'flutter.pixodo.state': jsonEncode(demo)});
    await _loadFonts(tester);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: const PixodoApp()));
    await tester.pump();
    await _settle(tester);

    expect(find.textContaining('Finish'), findsWidgets);
    await _shot(tester, key, 'today');

    // settings (themes now live there)
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _settle(tester, 8);
    await _shot(tester, key, 'settings');
    // the cloud sync section a bit further down
    await tester.scrollUntilVisible(find.byKey(const ValueKey('syncUrlField')), 200,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await _settle(tester, 2);
    await _shot(tester, key, 'settings-sync');
    await tester.drag(find.byType(ListView).first, const Offset(0, 2400));
    await _settle(tester, 3);
    await tester.tap(find.text('SAKURA'));
    await _settle(tester, 2);
    await tester.pageBack();
    await _settle(tester);
    await _shot(tester, key, 'today-sakura');

    // back to night before the other screens
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _settle(tester, 8);
    await tester.tap(find.text('TOKYO NIGHT'));
    await _settle(tester, 2);
    await tester.pageBack();
    await _settle(tester);

    await tester.tap(find.text('ROOM'));
    await _settle(tester, 8);
    await _shot(tester, key, 'room');

    // buy the plant (3 coins in the demo): catch it dropping into place
    await tester.tap(find.text('BUY').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    await _shot(tester, key, 'room-drop');
    await _settle(tester, 12);

    // why page (from settings)
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await _settle(tester, 8);
    await tester.scrollUntilVisible(find.text('WHY IT WORKS'), 240,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await _settle(tester, 3);
    await tester.tap(find.text('WHY IT WORKS'));
    await _settle(tester, 8);
    await _shot(tester, key, 'why');
    await tester.pageBack();
    await _settle(tester, 6);
    await tester.pageBack();
    await _settle(tester, 6);

    await tester.tap(find.text('CALM'));
    await _settle(tester, 8);
    await _shot(tester, key, 'calm');

    // start a calm session -> big jar view
    await tester.tap(find.text('START'));
    await _settle(tester, 6);
    await _shot(tester, key, 'calm-live');
    await tester.tap(find.text('STOP'));
    await _settle(tester, 4);

    // focus page (Forest-like)
    await tester.tap(find.text('FOCUS'));
    await _settle(tester, 8);
    await _shot(tester, key, 'focus');
    // a lingering "added to your room" snackbar overlaps the bottom button — hide it
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).hideCurrentSnackBar();
    await _settle(tester, 4);
    // strong focus -> its own centred full-screen view
    await tester.tap(find.byKey(const ValueKey('strongFocusSwitch')));
    await _settle(tester, 2);
    await tester.tap(find.textContaining('PLANT & FOCUS'));
    await _settle(tester, 6);
    await _shot(tester, key, 'strong');
    await tester.longPress(find.text('HOLD TO FORCE UNLOCK'));
    await _settle(tester, 6);
    await tester.tap(find.byKey(const ValueKey('strongFocusSwitch')));
    await _settle(tester, 2);
    await tester.tap(find.textContaining('PLANT & FOCUS'));
    await _settle(tester, 6);
    await _shot(tester, key, 'focus-active');
    await tester.tap(find.textContaining('GIVE UP'));
    await _settle(tester, 6);

    // add-task sheet from the FAB (back on TODAY)
    await tester.tap(find.text('TODAY'));
    await _settle(tester, 8);
    await tester.tap(find.byIcon(Icons.add).first);
    await _settle(tester);
    await _shot(tester, key, 'add-sheet');
    await tester.tap(find.byIcon(Icons.close).first);
    await _settle(tester, 6);

    // complete the NOW task: catch the pixel burst mid-air
    await tester.tap(find.text('DONE +1').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await _shot(tester, key, 'burst');
    await _settle(tester, 8);

    await tester.pumpWidget(const SizedBox());
    await _settle(tester, 1);
  });
}