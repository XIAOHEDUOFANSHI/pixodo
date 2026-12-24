// Host-side widget tests: drives the real Dart UI against the real Rust core
// (libpixodo_core.so in the project root is a copy of the host DLL for this test).
import 'dart:convert';

import 'package:flutter/cupertino.dart' show CupertinoDatePicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pixodo/main.dart';
import 'package:pixodo/palettes.dart';
import 'package:pixodo/room3d.dart';
import 'package:pixodo/scene.dart';


Map<String, Object> _enteredPrefs() => {
      'flutter.pixodo.state': jsonEncode({
        'tasks': <dynamic>[],
        'coins': 0,
        'owned': <dynamic>[],
        'effort': <String, dynamic>{},
        'cards': <dynamic>[],
        'med': null,
        'theme': 'night',
        'calmMin': 20,
        'seq': 0,
        'current': '',
        'lang': 'en',
        'sfx': true,
        'haptics': true,
        'onboarded': true,
      }),
    };

Map<String, Object> _enteredPrefsWith(Map<String, dynamic> extra) => {
      'flutter.pixodo.state': jsonEncode({
        'tasks': <dynamic>[],
        'coins': 0,
        'owned': <dynamic>[],
        'effort': <String, dynamic>{},
        'cards': <dynamic>[],
        'med': null,
        'theme': 'night',
        'calmMin': 20,
        'seq': 0,
        'current': '',
        'lang': 'en',
        'sfx': true,
        'haptics': true,
        'onboarded': true,
        ...extra,
      }),
    };

void main() {
  testWidgets('app shell: FAB adds a task, complete earns a coin, bottom nav reaches room + calm', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // app bar + bottom navigation
    expect(find.text('PIXODO'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('ROOM'), findsOneWidget);
    expect(find.text('CALM'), findsOneWidget);
    expect(find.textContaining('EFFORT BLOCKS'), findsOneWidget);

    // FAB opens the new-task sheet; typing and pressing done adds the task
    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('NEW TASK'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'write the cover letter');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('write the cover letter'), findsOneWidget);

    // it is the NOW card; complete it -> 1 coin (Rust decides)
    expect(find.text('DONE +1'), findsOneWidget);
    await tester.tap(find.text('DONE +1'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('0/1'), findsNothing);
    expect(find.text('1/1'), findsOneWidget);

    // ROOM tab via bottom navigation: shop shows items, the 1-coin rug is affordable
    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('MY ROOM'), findsOneWidget);
    expect(find.text('Woven Rug'), findsOneWidget);
    expect(find.text('Sleeping Cat'), findsOneWidget);
    await tester.tap(find.text('BUY').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('IN YOUR ROOM'), findsOneWidget);

    // CALM tab: slider + session preview
    await tester.tap(find.text('CALM'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('THIS SESSION'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);
    await tester.tap(find.text('START'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('STOP'), findsOneWidget);
    expect(find.textContaining('next coin in'), findsOneWidget);

    // leave cleanly (cancel timers)
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('settings page: pick a theme, app repaints, value is remembered', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // no separate palette button any more: themes live in Settings
    expect(find.byIcon(Icons.palette_outlined), findsNothing);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('TOKYO NIGHT'), findsWidgets);
    expect(find.text('AMBER CRT'), findsOneWidget);
    expect(find.text('SAKURA'), findsOneWidget);
    expect(find.text('MOSS'), findsOneWidget);
    expect(find.text('DOS BLUE'), findsOneWidget);

    await tester.tap(find.text('SAKURA'));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, paletteFor('sakura').bg);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('language toggle inside settings switches the UI to Chinese', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('TODAY'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // scroll down to the language buttons if needed
    await tester.scrollUntilVisible(find.text('中文'), 200,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    await tester.tap(find.text('中文'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('房间'), findsOneWidget);
    expect(find.text('静心'), findsOneWidget);
    expect(find.textContaining('努力格'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('settings: sound + haptics switches persist in the Rust state', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('Sound effects'), findsOneWidget);

    final sfx = find.byKey(const ValueKey('sfxSwitch'));
    final hapt = find.byKey(const ValueKey('hapticsSwitch'));
    expect(tester.widget<Switch>(sfx).value, true);
    expect(tester.widget<Switch>(hapt).value, true);

    await tester.tap(sfx);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Switch>(sfx).value, false);

    var prefs = await SharedPreferences.getInstance();
    var saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect(saved['sfx'], false);
    expect(saved['haptics'], true);

    await tester.tap(hapt);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Switch>(hapt).value, false);
    prefs = await SharedPreferences.getInstance();
    saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect(saved['haptics'], false);

    // language + why page are reachable from settings
    await tester.tap(find.text('中文'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('设置'), findsOneWidget);
    await tester.tap(find.text('为什么有用'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('两分钟启动'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('undo restores a completed task; add-card form adds a recall card', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byType(TextField).first, 'walk around the block');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('walk around the block'), findsWidgets);

    await tester.tap(find.text('DONE +1'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('UNDO'), findsOneWidget);

    await tester.tap(find.text('UNDO'));
    await tester.pump(const Duration(milliseconds: 200));
    // back to pending: the NOW card offers DONE +1 again
    expect(find.text('DONE +1'), findsOneWidget);

    // recall: add a card through the form
    await tester.tap(find.text('+ ADD CARD'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(fields.evaluate().length - 2), 'What is 2+2?');
    await tester.enterText(fields.last, '4');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('ADD CARD'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('What is 2+2?'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('buying an item starts the drop-in animation (RoomPainter anim boxes)', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // earn a coin
    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byType(TextField).first, 'buy test');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('DONE +1'));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('BUY').first);
    await tester.pump(); // let the controller start its ticker
    await tester.pump(const Duration(milliseconds: 200));

    final roomPainters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<RoomPainter>()
        .toList();
    expect(roomPainters.any((p) => p.anim.isNotEmpty && p.animT > 0 && p.animT < 1), true);

    // let the animation finish: the item stays in the room
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('IN YOUR ROOM'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });


  testWidgets('sound: completing a task calls the native sfx channel; off after the switch', (tester) async {
    final calls = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/audio'), (call) async {
      if (call.method == 'play') calls.add((call.arguments as Map)['name'] as String);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(const MethodChannel('pixodo/audio'), null));

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // first task -> DONE -> playSound('done')
    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byType(TextField).first, 'first sound task');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('DONE +1'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls.contains('done'), true);

    // turn sound off in settings
    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('sfxSwitch')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    calls.clear();

    // second task -> DONE -> no sound call now
    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.enterText(find.byType(TextField).first, 'second sound task');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('DONE +1'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls.contains('done'), false);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });


  testWidgets('first run: welcome screen, then LET\'S START enters the app', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text("LET'S START"), findsOneWidget);
    expect(find.text('TODAY'), findsNothing);
    await tester.tap(find.text("LET'S START"));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('TODAY'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect(saved['onboarded'], true);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('focus: plant a crop, leaving the tab withers it, the farm remembers', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), (call) async {
      calls.add(call);
      return null;
    });
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('FOCUS'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('HOW LONG?'), findsOneWidget);
    expect(find.text('Strong focus'), findsOneWidget);
    expect(find.textContaining('FARM — 0 / 12 plots'), findsOneWidget);
    expect(find.textContaining('10 focus minutes = 1 coin'), findsOneWidget);

    await tester.tap(find.textContaining('PLANT & FOCUS'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('25 minute Wheat'), findsOneWidget);
    // starting focus posts an ongoing countdown notification + schedules the end alarm
    expect(calls.any((c) => c.method == 'showFocus'), isTrue);
    expect(calls.any((c) => c.method == 'schedule'), isTrue);
    final showFocus = calls.firstWhere((c) => c.method == 'showFocus');
    expect((showFocus.arguments as Map)['endAt'], isA<int>());

    // switching tab during a session withers the crop
    await tester.tap(find.text('TODAY'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.any((c) => c.method == 'hideFocus'), isTrue);
    expect(calls.any((c) => c.method == 'notify'), isTrue); // the withering notice
    await tester.tap(find.text('FOCUS'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('FARM — 1 / 12 plots'), findsOneWidget);
    expect(find.textContaining('nothing ripe'), findsOneWidget);
    expect(find.textContaining('crops harvested so far'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), null);
  });

  testWidgets('farm: ripe crops harvest into coins at the calm rate, then the field is cleared', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefsWith({
      'crops': [
        {'id': 'k1', 'day': '2026-12-22', 'minutes': 25, 'dead': false},
        {'id': 'k2', 'day': '2026-12-22', 'minutes': 10, 'dead': false},
        {'id': 'k3', 'day': '2026-12-22', 'minutes': 40, 'dead': true},
      ],
    }));
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('FOCUS'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('FARM — 3 / 12 plots'), findsOneWidget);
    expect(find.textContaining('3 coins ripe in the field'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'HARVEST'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(FilledButton, 'HARVEST'));
    await tester.pump(const Duration(milliseconds: 200));
    // 25 min -> 2, 10 min -> 1, the dead one pays nothing: +3 coins for 2 crops
    expect(find.textContaining('Harvested 2 crops'), findsOneWidget);
    expect(find.textContaining('+3 coins'), findsOneWidget);
    expect(find.textContaining('FARM — 0 / 12 plots'), findsOneWidget);
    expect(find.text('3'), findsWidgets); // the coin chip now shows 3

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('background picker swaps the landscape behind the pages', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    Iterable<LandscapePainter> painters() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<LandscapePainter>();
    expect(painters().first.bg, 'hills');

    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (final id in ['hills', 'sea', 'city', 'desert']) {
      expect(find.byKey(ValueKey('bg-$id')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('bg-sea')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey('bg-desert')));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(painters().first.bg, 'desert');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('sync code: copy this device, paste a newer copy on another one', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? clip;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clip = (call.arguments as Map)['text'] as String?;
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return clip == null ? null : <String, dynamic>{'text': clip};
      }
      return null;
    });
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefsWith({'coins': 5, 'updatedAt': 1000}));
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.ensureVisible(find.text('COPY SYNC CODE'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('COPY SYNC CODE'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(clip, isNotNull);
    expect(clip!.startsWith('PXD1:'), isTrue);
    final decoded = jsonDecode(utf8.decode(base64Decode(clip!.substring(5)))) as Map;
    expect(decoded['coins'], 5);
    expect(decoded['updatedAt'], 1000);

    // a newer copy from "another device": moss theme, 42 coins
    final newer = jsonEncode({
      'tasks': <dynamic>[],
      'coins': 42,
      'owned': <dynamic>[],
      'effort': <String, dynamic>{},
      'cards': <dynamic>[],
      'med': null,
      'theme': 'moss',
      'calmMin': 20,
      'seq': 0,
      'current': '',
      'lang': 'en',
      'sfx': true,
      'haptics': true,
      'onboarded': true,
      'updatedAt': 9999,
    });
    clip = 'PXD1:' + base64Encode(utf8.encode(newer));
    await tester.ensureVisible(find.text('PASTE SYNC CODE'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('PASTE SYNC CODE'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('synced from the code'), findsOneWidget);

    // an older code must not overwrite the newer local copy
    final older = jsonEncode({...jsonDecode(newer) as Map, 'coins': 1, 'updatedAt': 5000});
    clip = 'PXD1:' + base64Encode(utf8.encode(older));
    await tester.tap(find.text('PASTE SYNC CODE'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('already up to date'), findsOneWidget);

    await tester.pageBack();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, paletteFor('moss').bg);
    expect(find.text('42'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('task reminder: a time wheel sets at, and the native alarm is scheduled', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), null));

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.add).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.textContaining('REMIND ME'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(find.text('SET'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('REMIND  '), findsOneWidget); // the button now shows date + time

    await tester.enterText(find.byType(TextField).first, 'call the bank');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    final t = ((saved['tasks'] as List).first as Map);
    expect((t['at'] as String).isNotEmpty, true);
    expect((t['due'] as String).isNotEmpty, true); // a date was picked together with the time
    final sched = calls.firstWhere((c) => c.method == 'schedule');
    // id must be the Java-compatible hash of the task id ("t1".hashCode() == 3645)
    expect((sched.arguments as Map)['id'], 3645);
    expect((sched.arguments as Map)['at'] as int > DateTime.now().millisecondsSinceEpoch, true);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('calm session starts the native countdown notification', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), null));

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('CALM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('START'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.any((c) => c.method == 'showMed'), true);
    expect(calls.any((c) => c.method == 'schedule' && (c.arguments as Map)['id'] == 9002), true);

    await tester.tap(find.text('STOP'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.any((c) => c.method == 'hideMed'), true);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('shop has the five new furniture items', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.scrollUntilVisible(find.text('Fish Tank'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Fish Tank'), findsOneWidget);
    expect(find.text('Wall Clock'), findsOneWidget);
    expect(find.text('Record Player'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });


  testWidgets('room scenes: DUSK changes the room lighting and is stored in Rust', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefsWith({'coins': 10, 'owned': ['rug']}));
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('NIGHT'), findsOneWidget);
    expect(find.text('DUSK'), findsOneWidget);
    expect(find.text('DAWN'), findsOneWidget);
    expect(find.text('DAY'), findsOneWidget);

    await tester.tap(find.text('DUSK'));
    await tester.pump(const Duration(milliseconds: 200));
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect(saved['roomScene'], 'dusk');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('furniture tints: pick a colourway and it is stored in Rust', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefsWith({'coins': 50, 'owned': ['rug']}));
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final sw = find.byKey(const ValueKey('tint_rug_2'));
    await tester.ensureVisible(sw);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(sw);
    await tester.pump(const Duration(milliseconds: 200));

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect((saved['tints'] as Map)['rug'], 2);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('shop has the six new furniture items', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('ROOM'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.scrollUntilVisible(find.text('Tall Palm'), 300,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
    expect(find.text('Tall Palm'), findsOneWidget);
    expect(find.text('Tiny Piano'), findsOneWidget);
    expect(find.text('Toy Robot'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('strong focus: full-screen centred countdown + hold to unlock', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('FOCUS'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('strongFocusSwitch')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.textContaining('PLANT & FOCUS'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // the strong focus screen: no app bar / nav, centred timer, hold-to-unlock at the bottom
    expect(find.text('STRONG FOCUS'), findsOneWidget);
    expect(find.text('HOLD TO FORCE UNLOCK'), findsOneWidget);
    expect(find.text('PIXODO'), findsNothing);
    final timer = find.byWidgetPredicate(
        (w) => w is Text && w.data != null && RegExp(r'^\d\d:\d\d$').hasMatch(w.data!));
    expect(timer, findsOneWidget);
    final centre = tester.getCenter(timer);
    expect((centre.dy - 1200).abs(), lessThan(350), reason: 'countdown should sit near the screen centre');

    await tester.longPress(find.text('HOLD TO FORCE UNLOCK'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('STRONG FOCUS'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });


  testWidgets('settings: WebDAV address / user / password are saved to prefs', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final listScroll = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byKey(const ValueKey('syncUrlField')), 200, scrollable: listScroll);
    await tester.enterText(find.byKey(const ValueKey('syncUrlField')), 'https://dav.jianguoyun.com/dav/PIXODO/');
    await tester.enterText(find.byKey(const ValueKey('syncUserField')), 'me@example.com');
    await tester.enterText(find.byKey(const ValueKey('syncPassField')), 'app-pass');
    await tester.scrollUntilVisible(find.text('SAVE'), 200, scrollable: listScroll);
    await tester.tap(find.text('SAVE'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pixodo.syncUrl'), 'https://dav.jianguoyun.com/dav/PIXODO/');
    expect(prefs.getString('pixodo.syncUser'), 'me@example.com');
    expect(prefs.getString('pixodo.syncPass'), 'app-pass');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });


  test('room scene palette recolours only the room; tint 0 is a no-op', () {
    final p = paletteFor('night');
    expect(roomScenePalette(p, 'night').roomWall, p.roomWall);
    expect(roomScenePalette(p, 'dusk').roomWall, isNot(p.roomWall));
    expect(roomScenePalette(p, 'day').bg, p.bg); // chrome untouched
    expect(tintColor(p.roomWall, 0), p.roomWall);
    expect(tintColor(const Color(0xFF7AA2F7), 1), isNot(const Color(0xFF7AA2F7)));
  });

  testWidgets('due date: a dated task arms its alarm at due date + time (and skips past dates)', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(const MethodChannel('pixodo/notify'), null));

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    String dd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final due = dd(tomorrow);
    final past = dd(now.subtract(const Duration(days: 2)));

    SharedPreferences.setMockInitialValues(_enteredPrefsWith({
      'seq': 10,
      'tasks': [
        {'id': 't7', 'title': 'pay rent', 'why': '', 'when': '', 'steps': [], 'done': false, 'day': '', 'created': due, 'at': '18:30', 'due': due},
        {'id': 't8', 'title': 'old thing', 'why': '', 'when': '', 'steps': [], 'done': false, 'day': '', 'created': past, 'at': '09:00', 'due': past},
      ],
    }));
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final expectAt = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 18, 30).millisecondsSinceEpoch;
    final sched = calls.where((c) => c.method == 'schedule').toList();
    expect(sched.length, 1, reason: 'only the future dated task should be armed');
    expect((sched.first.arguments as Map)['id'], 't7'.codeUnits.fold<int>(0, (h, c) => (31 * h + c) & 0xFFFFFFFF) & 0x0fffffff);
    expect((sched.first.arguments as Map)['at'], expectAt);

    // the NOW card shows the reminder date
    expect(find.textContaining('REMIND  '), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

  testWidgets('background: keep-alive switch calls the system channel and is remembered', (tester) async {
    final calls = <MethodCall>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('pixodo/system'), (call) async {
      if (call.method == 'status') return {'exactAlarm': true, 'batteryExempt': false};
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(const MethodChannel('pixodo/system'), null));

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(_enteredPrefs());
    await tester.pumpWidget(const PixodoApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // on load the keep-alive service is started (state defaults to keepAlive = true)
    expect(calls.any((c) => c.method == 'keepAlive' && (c.arguments as Map)['on'] == true), true);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final listScroll = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    final sw = find.byKey(const ValueKey('keepAliveSwitch'));
    await tester.scrollUntilVisible(sw, 200, scrollable: listScroll);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(sw);
    await tester.pump(const Duration(milliseconds: 200));

    expect(calls.any((c) => c.method == 'keepAlive' && (c.arguments as Map)['on'] == false), true);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pixodo.state')!) as Map;
    expect(saved['keepAlive'], false);
    // native status line rendered from the mocked 'status' reply
    expect(find.textContaining('exact alarms: allowed'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  });

}
