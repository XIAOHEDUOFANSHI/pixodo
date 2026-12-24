import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoDatePicker, CupertinoDatePickerMode, CupertinoTheme, CupertinoThemeData, CupertinoTextThemeData;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core.dart';
import 'palettes.dart';
import 'room3d.dart';
import 'scene.dart';
import 'sync.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PixodoApp());
}

class PixodoApp extends StatelessWidget {
  const PixodoApp({super.key});

  @override
  Widget build(BuildContext context) => const PixodoShell();
}

ThemeData _themeFor(Palette p) {
  final isDark = p.bg.computeLuminance() < 0.5;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: isDark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: p.accent,
    onPrimary: p.ink,
    secondary: p.cyan,
    onSecondary: p.ink,
    surface: p.surface,
    onSurface: p.text,
    error: p.red,
    onError: p.ink,
  );
  const sq = RoundedRectangleBorder(borderRadius: BorderRadius.zero);
  final btnText = TextStyle(fontFamily: 'Fusion', fontSize: 14, letterSpacing: 1);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    fontFamily: 'Fusion',
    splashColor: p.accent.withValues(alpha: 0.16),
    highlightColor: Colors.transparent,
    dividerColor: p.edge,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: 0.3),
      selectionHandleColor: p.accent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.ink,
        shape: sq,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: btnText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.text,
        side: BorderSide(color: p.edge, width: 2),
        shape: sq,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: btnText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.dim, shape: sq, textStyle: btnText),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surface,
      contentTextStyle: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: p.text),
      behavior: SnackBarBehavior.floating,
      shape: sq,
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      shape: sq,
      elevation: 0,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.accent,
      inactiveTrackColor: p.line,
      thumbColor: p.accent,
      overlayColor: p.accent.withValues(alpha: 0.2),
      trackHeight: 6,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      hintStyle: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: p.dim),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: p.edge, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: p.accent, width: 2),
      ),
    ),
  );
}

class PixodoShell extends StatefulWidget {
  const PixodoShell({super.key});

  @override
  State<PixodoShell> createState() => _PixodoShellState();
}

class _PixodoShellState extends State<PixodoShell> with TickerProviderStateMixin, WidgetsBindingObserver {
  final _core = Core.instance;
  Map<String, dynamic> _state = {};
  Map<String, dynamic> _catalog = {};
  bool _ready = false;
  int _tab = 0;
  String _today = '';
  Palette _pal = paletteFor('night');
  double _yaw = 45;
  Timer? _ticker;
  AnimationController? _breath;
  late final AnimationController _burstCtl;
  late final AnimationController _dropCtl;
  late final AnimationController _roomAnimCtl;
  String? _animItem; // the room item currently dropping into place
  String? _undoState; // JSON snapshot taken before the last undoable command
  bool _cardFormOpen = false;
  final _cardQCtl = TextEditingController();
  final _cardACtl = TextEditingController();
  static const _audio = MethodChannel('pixodo/audio');
  static const _notify = MethodChannel('pixodo/notify');
  static const _system = MethodChannel('pixodo/system');
  static const int _focusNotifId = 9101;
  static const int _medEndAlarmId = 9002;
  String _newTaskAt = ''; // reminder time chosen in the new-task sheet ("HH:MM")
  String _newTaskDue = ''; // reminder date chosen in the new-task sheet ("YYYY-MM-DD")
  final Set<String> _reminded = {};
  final ValueNotifier<double> _bgT = ValueNotifier<double>(0);
  Timer? _bgTimer;
  // focus sessions (plant a crop in the farm)
  int _focusDraft = 25;
  bool _focusStrong = false;
  DateTime? _focusStart;
  DateTime? _focusEnd;
  int _focusMins = 25;
  SharedPreferences? _prefs;
  final _addCtl = TextEditingController();
  final _whyCtl = TextEditingController();
  final _whenCtl = TextEditingController();
  final Set<String> _revealed = {};
  DateTime? _timerEnd;
  int _timerMode = 0; // 1 = 2 min start, 2 = 25 min deep
  int _calmDraft = 20;
  final _navKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  String _todayStr() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  String _dayStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  /// "TODAY" / "TOMORROW" / "MM-DD" for a due date (empty string when there is none).
  String _dueLabel(String due) {
    if (due.isEmpty) return '';
    if (due == _today) return tr('TODAY', '今天');
    if (due == _dayStr(DateTime.now().add(const Duration(days: 1)))) return tr('TOMORROW', '明天');
    return due.length >= 10 ? due.substring(5) : due;
  }

  /// "REMIND  12-25 18:30" payload part: date label + time, whichever is present.
  String _remindText(String due, String at) {
    final d = _dueLabel(due);
    if (d.isNotEmpty && at.isNotEmpty) return '$d $at';
    if (d.isNotEmpty) return d;
    return at;
  }

  bool get _zh => (_state['lang'] ?? 'en') == 'zh';
  String tr(String en, String zh) => _zh ? zh : en;

  static const Map<String, String> _itemZh = {
    'rug': '编织地毯', 'poster': '像素海报', 'plant': '小盆栽', 'lamp': '纸灯',
    'window': '夜窗', 'shelf': '书架', 'bed': '矮床', 'desk': '书桌', 'cat': '睡猫',
    'clock': '挂钟', 'banner': '挂旗', 'cushion': '坐垫', 'record': '唱片机', 'aquarium': '小鱼缸',
  };
  String _itemName(Map<String, dynamic> it) =>
      _zh ? (_itemZh[it['id']] ?? (it['name'] as String)) : (it['name'] as String);

  bool get _sfxOn => _state['sfx'] != false;
  bool get _hapticsOn => _state['haptics'] != false;

  void _playSound(String name) {
    if (!_sfxOn) return;
    unawaited(_audio.invokeMethod<void>('play', {'name': name}).catchError((_) {}));
  }

  void _haptic(String kind) {
    if (!_hapticsOn) return;
    if (kind == 'medium') {
      HapticFeedback.mediumImpact();
    } else if (kind == 'light') {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  // ------------------------------------------------------------ notifications & focus helpers

  /// Java-compatible String.hashCode (31*h + c) & 0x0fffffff — the Kotlin side
  /// (PixodoNotify.notifId) computes the same id, so alarms re-armed after a reboot
  /// update the very same notification instead of creating duplicates.
  int _notifId(String taskId) {
    var h = 0;
    for (final c in taskId.codeUnits) {
      h = (31 * h + c) & 0xFFFFFFFF;
    }
    return h & 0x0fffffff;
  }

  void _saveReminded() {
    _prefs?.setString('pixodo.reminded', jsonEncode(_reminded.toList()));
  }

  void _cancelReminder(String taskId) {
    unawaited(_notify.invokeMethod('cancel', {'id': _notifId(taskId)}).catchError((_) {}));
  }

  /// When a task should remind, or null when it has no reminder.
  ///  - due set: that date + `at` (09:00 when `at` is empty)
  ///  - only `at`: the next occurrence (today if still ahead, else tomorrow)
  DateTime? _remindWhen(Map<String, dynamic> t) {
    final at = (t['at'] ?? '') as String;
    final due = (t['due'] ?? '') as String;
    if (at.isEmpty && due.isEmpty) return null;
    int hh = 9, mm = 0;
    if (at.isNotEmpty) {
      final p = at.split(':');
      if (p.length != 2) return null;
      final h = int.tryParse(p[0]);
      final m = int.tryParse(p[1]);
      if (h == null || m == null) return null;
      hh = h;
      mm = m;
    }
    if (due.isNotEmpty) {
      final d = DateTime.tryParse(due);
      if (d == null) return null;
      return DateTime(d.year, d.month, d.day, hh, mm);
    }
    final now = DateTime.now();
    var when = DateTime(now.year, now.month, now.day, hh, mm);
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
    return when;
  }

  void _scheduleReminder(Map<String, dynamic> t) {
    if (t['done'] == true) return;
    final when = _remindWhen(t);
    // a date in the past has nothing to arm — drop any stale alarm for it
    if (when == null || !when.isAfter(DateTime.now())) {
      _cancelReminder(t['id'] as String);
      return;
    }
    unawaited(_notify.invokeMethod('requestPermission').catchError((_) {}));
    unawaited(_notify.invokeMethod('schedule', {
      'id': _notifId(t['id'] as String),
      'at': when.millisecondsSinceEpoch,
      'title': tr('PIXODO · task reminder', 'PIXODO · 任务提醒'),
      'text': t['title'] as String,
    }).catchError((_) {}));
  }

  void _rescheduleReminders() {
    for (final t in _tasks()) {
      final at = (t['at'] ?? '') as String;
      final due = (t['due'] ?? '') as String;
      if (t['done'] != true && (at.isNotEmpty || due.isNotEmpty)) _scheduleReminder(t);
    }
  }

  void _showMedNotif() {
    final med = _state['med'];
    if (med == null) return;
    final startAt = ((med['startAt'] ?? 0) as num).toInt();
    final minutes = ((med['minutes'] ?? 20) as num).toInt();
    final endAt = startAt + minutes * 60000;
    unawaited(_notify.invokeMethod('requestPermission').catchError((_) {}));
    unawaited(_notify.invokeMethod('showMed', {
      'endAt': endAt,
      'title': tr('Calm · PIXODO', '静心 · PIXODO'),
      'text': tr('$minutes min — a coin drops in every 10', '$minutes 分钟，每 10 分钟掉一枚金币'),
    }).catchError((_) {}));
    unawaited(_notify.invokeMethod('schedule', {
      'id': _medEndAlarmId,
      'at': endAt,
      'title': tr('Calm finished', '静心时间到'),
      'text': tr('Sit back up and look at your jar.', '结束啦，看看你的罐子。'),
    }).catchError((_) {}));
  }

  void _hideMedNotif() {
    unawaited(_notify.invokeMethod('hideMed').catchError((_) {}));
    unawaited(_notify.invokeMethod('cancel', {'id': _medEndAlarmId}).catchError((_) {}));
  }

  // ------------------------------------------------------------ forest focus

  void _startFocus() {
    if (_focusEnd != null) return;
    final now = DateTime.now();
    setState(() {
      _focusMins = _focusDraft;
      _focusStart = now;
      _focusEnd = now.add(Duration(minutes: _focusDraft));
    });
    _haptic('medium');
    _playSound('start');
    if (_focusStrong) {
      unawaited(_system.invokeMethod('lockTask').catchError((_) {}));
    }
    unawaited(_notify.invokeMethod('requestPermission').catchError((_) {}));
    // ongoing notification with a live countdown, plus an alarm at the end
    unawaited(_notify.invokeMethod('showFocus', {
      'endAt': _focusEnd!.millisecondsSinceEpoch,
      'title': tr('Focus · PIXODO', '专注 · PIXODO'),
      'text': tr('${_focusMins} min — a crop is growing', '${_focusMins} 分钟 — 作物在长'),
    }).catchError((_) {}));
    unawaited(_notify.invokeMethod('schedule', {
      'id': _focusNotifId,
      'at': _focusEnd!.millisecondsSinceEpoch,
      'title': tr('Focus complete', '专注完成'),
      'text': tr('The crop is ripe — harvest it.', '作物熟了 — 去收获吧。'),
    }).catchError((_) {}));
  }

  void _finishFocus(bool grown) {
    if (_focusEnd == null && _focusStart == null) return;
    final mins = _focusMins;
    final strong = _focusStrong;
    setState(() {
      _focusStart = null;
      _focusEnd = null;
    });
    if (strong) {
      unawaited(_system.invokeMethod('unlockTask').catchError((_) {}));
    }
    unawaited(_notify.invokeMethod('hideFocus').catchError((_) {}));
    unawaited(_notify.invokeMethod('cancel', {'id': _focusNotifId}).catchError((_) {}));
    // the crop goes into the farm (Rust); a dead one pays nothing and can be cleared by harvest
    _dispatch({'type': 'addCrop', 'minutes': mins, 'dead': !grown});
    if (grown) {
      _playSound('calm');
      _toast(tr('Crop is ripe — harvest it for coins', '作物熟了 — 收获换金币'));
    } else {
      _playSound('drop');
      _toast(tr('The crop withered. Plant another.', '作物枯萎了，再种一株吧。'));
      // a wilting notice, so it is visible even if you left the app
      unawaited(_notify.invokeMethod('notify', {
        'id': _focusNotifId + 1,
        'title': tr('Focus ended', '专注中断'),
        'text': tr('The crop withered — start again when you are ready.', '作物枯萎了 — 准备好了再种一株。'),
      }).catchError((_) {}));
    }
  }

  void _forceUnlock() {
    if (_focusStrong) unawaited(_system.invokeMethod('unlockTask').catchError((_) {}));
    HapticFeedback.heavyImpact();
    _finishFocus(false);
  }

  @override
  void initState() {
    super.initState();
    _catalog = _core.catalog();
    _breath = AnimationController(vsync: this, duration: const Duration(seconds: 12));
    _burstCtl = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
    _dropCtl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));
    _roomAnimCtl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050));
    _roomAnimCtl.addStatusListener((st) {
      if (st == AnimationStatus.completed && mounted) setState(() => _animItem = null);
    });
    _today = _todayStr();
    WidgetsBinding.instance.addObserver(this);
    _bgTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_ready) _bgT.value = (_bgT.value + 1 / 230) % 1.0;
    });
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs?.getString('pixodo.state');
    Map<String, dynamic> st;
    if (saved != null && saved.isNotEmpty) {
      try {
        st = (jsonDecode(saved) as Map).cast<String, dynamic>();
      } catch (_) {
        st = _core.newState();
      }
    } else {
      st = _core.newState();
    }
    try {
      final rr = _prefs?.getString('pixodo.reminded');
      if (rr != null) _reminded.addAll((jsonDecode(rr) as List).cast<String>());
    } catch (_) {}
    _syncUrl = _prefs?.getString('pixodo.syncUrl') ?? '';
    _syncUser = _prefs?.getString('pixodo.syncUser') ?? '';
    _syncPass = _prefs?.getString('pixodo.syncPass') ?? '';
    if (!mounted) return;
    setState(() {
      _state = st;
      _pal = paletteFor((st['theme'] ?? 'night') as String);
      _calmDraft = ((st['calmMin'] ?? 20) as num).toInt().clamp(10, 90);
      _ready = true;
    });
    _rescheduleReminders();
    if (_state['keepAlive'] != false) {
      unawaited(_system.invokeMethod('keepAlive', {'on': true}).catchError((_) {}));
    }
    if (_state['med'] != null) _breath?.repeat(); // the breathing square only animates during a calm session
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // leaving the app mid-focus withers the crop
    if (state == AppLifecycleState.paused) {
      if (_focusEnd != null) _finishFocus(false);
      if (_syncUrl.isNotEmpty) unawaited(_davSync(quiet: true));
    } else if (state == AppLifecycleState.resumed && _syncUrl.isNotEmpty) {
      unawaited(_davSync(quiet: true));
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _bgTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _bgT.dispose();
    _breath?.dispose();
    _burstCtl.dispose();
    _dropCtl.dispose();
    _roomAnimCtl.dispose();
    _cardQCtl.dispose();
    _cardACtl.dispose();
    _addCtl.dispose();
    _whyCtl.dispose();
    _whenCtl.dispose();
    super.dispose();
  }

  void _persist() {
    _prefs?.setString('pixodo.state', jsonEncode(_state));
  }

  void _toast(String msg) {
    final m = _messengerKey.currentState;
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 2200),
      content: Text(msg, style: TextStyle(fontFamily: 'Fusion', color: _pal.text, fontSize: 14)),
      action: _undoState == null
          ? null
          : SnackBarAction(label: tr('UNDO', '撤销'), textColor: _pal.accent, onPressed: _undo),
    ));
  }

  void _undo() {
    final snap = _undoState;
    if (snap == null) return;
    setState(() {
      _state = (jsonDecode(snap) as Map).cast<String, dynamic>();
      _pal = paletteFor((_state['theme'] ?? 'night') as String);
      _undoState = null;
      _animItem = null;
    });
    _persist();
  }

  static const Set<String> _undoable = {'complete', 'deleteTask', 'buyItem'};

  void _dispatch(Map<String, dynamic> cmd) {
    cmd.putIfAbsent('day', () => _today);
    cmd.putIfAbsent('now', () => DateTime.now().millisecondsSinceEpoch);
    final kind = cmd['type'];
    if (_undoable.contains(kind)) {
      _undoState = jsonEncode(_state);
    } else if (kind != 'medTick') {
      _undoState = null;
    }
    if (kind == 'deleteTask') _playSound('drop');
    if (kind == 'complete' || kind == 'deleteTask') {
      final rid = cmd['id'] as String?;
      if (rid != null) _cancelReminder(rid);
    }
    final r = _core.dispatch(_state, cmd);
    final next = (r['state'] as Map).cast<String, dynamic>();
    final events = (r['events'] as List? ?? const []).cast<Map>();
    setState(() {
      _state = next;
      _pal = paletteFor((next['theme'] ?? 'night') as String);
    });
    for (final e in events) {
      final type = e['type'];
      if (type == 'coin') {
        final calm = e['reason'] == 'calm';
        final n = (e['n'] ?? 1) as int;
        if (calm) {
          _playSound('coin');
          _haptic('medium');
          _dropCtl.forward(from: 0);
          _toast(_zh ? '+$n 枚金币 — 掉进了存钱罐' : '$n coin${n > 1 ? 's' : ''} — drops into the jar');
        }
      } else if (type == 'taskDone') {
        _playSound('done');
        _haptic('medium');
        _burstCtl.forward(from: 0);
        _toast(tr('+1 coin — nice work', '+1 枚金币 — 干得漂亮'));
      } else if (type == 'error') {
        _undoState = null;
        _toast(e['message'] == 'already owned'
            ? tr('already owned', '已经买过了')
            : (e['message'] == 'not enough coins' ? tr('not enough coins', '金币还不够') : '${e['message']}'));
      } else if (type == 'bought') {
        _playSound('buy');
        _haptic('medium');
        final id = e['id'] as String?;
        if (id != null) {
          setState(() => _animItem = id);
          _roomAnimCtl.forward(from: 0);
        }
        _toast(tr('added to your room', '已经进了你的房间'));
      } else if (type == 'medDone') {
        _hideMedNotif();
        _breath?.stop();
        _playSound('calm');
        _haptic('medium');
        _toast(tr('calm session complete', '静心完成'));
      } else if (type == 'medStarted') {
        _playSound('start');
        _haptic('select');
        _showMedNotif();
        _breath?.repeat();
      } else if (type == 'medStopped') {
        _hideMedNotif();
        _breath?.stop();
      } else if (type == 'harvest') {
        final c = (e['coins'] ?? 0) as int;
        final n = (e['crops'] ?? 0) as int;
        _playSound('coin');
        _haptic('medium');
        _dropCtl.forward(from: 0);
        if (c > 0) {
          _toast(tr('Harvested $n crop${n > 1 ? 's' : ''} → +$c coins', '收了 $n 株作物 → +$c 金币'));
        }
      } else if (type == 'cropPlanted' && e['dead'] != true) {
        // the planted crop is ripe straight away (it was grown during the session)
      }
    }
    if (kind == 'deleteTask' && events.isEmpty) {
      _toast(tr('let go — no guilt', '放下了 — 不内疚'));
    }
    _persist();
  }

  void _lang(String code) => _dispatch({'type': 'setLang', 'lang': code});

  void _onTick() {
    if (!_ready) return;
    final now = DateTime.now();
    if (_timerEnd != null && !now.isBefore(_timerEnd!)) {
      final mode = _timerMode;
      _timerEnd = null;
      _timerMode = 0;
      _dispatch({'type': 'logEffort'});
      _playSound('calm');
      _toast(mode == 1 ? tr('2 minutes done — that counts', '2 分钟，算数了') : tr('25 minutes done — that counts', '25 分钟，算数了'));
    }
    // focus session finished?
    if (_focusEnd != null && !now.isBefore(_focusEnd!)) {
      _finishFocus(true);
    }
    // task reminders due this minute (in-app toast + chime; the system notification is an alarm)
    final hhmm = '${_two(now.hour)}:${_two(now.minute)}';
    for (final t in _tasks()) {
      if (t['done'] == true) continue;
      final at = (t['at'] ?? '') as String;
      final due = (t['due'] ?? '') as String;
      final time = at.isEmpty ? '09:00' : at;
      if (time != hhmm) continue;
      if (due.isNotEmpty && due != _today) continue; // dated: only on its day
      final key = '${t['id']}|$_today|$time';
      if (_reminded.contains(key)) continue;
      _reminded.add(key);
      _saveReminded();
      _playSound('calm');
      _haptic('medium');
      _toast(tr('Reminder: ${t['title']}', '该做了：${t['title']}'));
    }
    final med = _state['med'];
    if (med != null) {
      _dispatch({'type': 'medTick'});
    } else if (mounted && (_tab == 2 || (_tab == 3 && _focusEnd != null))) {
      // only the countdown pages need a per-second rebuild
      setState(() {});
    }
  }

  List<Map<String, dynamic>> _crops() => ((_state['crops'] as List?) ?? const [])
      .cast<Map>()
      .map((e) => e.cast<String, dynamic>())
      .toList();

  List<Map<String, dynamic>> _tasks() => ((_state['tasks'] as List?) ?? const [])
      .cast<Map>()
      .map((e) => e.cast<String, dynamic>())
      .toList();

  Map<String, dynamic>? _taskById(String id) {
    for (final t in _tasks()) {
      if (t['id'] == id) return t;
    }
    return null;
  }

  Map<String, dynamic>? _nowTask() {
    for (final t in _tasks()) {
      if (t['done'] != true) return t;
    }
    return null;
  }

  String? _nextStep(Map<String, dynamic> t) {
    for (final s in (t['steps'] as List? ?? const [])) {
      if (s['done'] != true) return s['text'] as String?;
    }
    return null;
  }

  void _goTab(int i) {
    if (i == _tab) return;
    if (_focusEnd != null && _focusStrong) {
      _haptic('select');
      _toast(tr('Strong focus — long-press to force unlock', '强专注中 — 长按可强制解锁'));
      return;
    }
    if (_focusEnd != null && i != 3) _finishFocus(false); // leaving the focus tab wilts the tree
    setState(() => _tab = i);
  }

  // ------------------------------------------------------------------ settings & data

  // ------------------------------------------------------------------ sync (code, no server)

  static const _syncPrefix = 'PXD1:';

  // ---- WebDAV multi-device sync (config lives in prefs, never in the synced state)
  String _syncUrl = '';
  String _syncUser = '';
  String _syncPass = '';

  Future<void> _setSyncConfig(String url, String user, String pass) async {
    _syncUrl = url.trim();
    _syncUser = user.trim();
    _syncPass = pass;
    await _prefs?.setString('pixodo.syncUrl', _syncUrl);
    await _prefs?.setString('pixodo.syncUser', _syncUser);
    await _prefs?.setString('pixodo.syncPass', _syncPass);
  }

  /// Replace the local state with a newer copy (from a sync code or WebDAV).
  void _adoptState(Map<String, dynamic> m) {
    setState(() {
      _state = m;
      _pal = paletteFor((m['theme'] ?? 'night') as String);
      _undoState = null;
      _animItem = null;
    });
    _persist();
  }

  /// One round of WebDAV sync: pull the newer copy, or push ours if we are newer.
  Future<void> _davSync({bool quiet = false}) async {
    final cfg = DavConfig(_syncUrl, _syncUser, _syncPass);
    if (!cfg.enabled) {
      if (!quiet) _toast(tr('set a WebDAV address first', '先填一个 WebDAV 地址'));
      return;
    }
    try {
      final raw = await davGet(cfg);
      if (raw != null && raw.trim().isNotEmpty) {
        final m = (jsonDecode(raw) as Map).cast<String, dynamic>();
        if (m['tasks'] is List) {
          final localAt = (_state['updatedAt'] as num?)?.toInt() ?? 0;
          final remoteAt = (m['updatedAt'] as num?)?.toInt() ?? 0;
          if (remoteAt > localAt) {
            _adoptState(m);
            if (!quiet) _toast(tr('pulled the newer copy from the cloud', '已拉取云端较新的一份'));
            return;
          }
        }
      }
      await davPut(cfg, jsonEncode(_state));
      if (!quiet) _toast(tr('pushed this device to the cloud', '已把本机推到云端'));
    } catch (e) {
      if (!quiet) _toast(tr('sync failed — $e', '同步失败 — $e'));
    }
  }

  Future<void> _syncCopy() async {
    final code = _syncPrefix + base64Encode(utf8.encode(jsonEncode(_state)));
    await Clipboard.setData(ClipboardData(text: code));
    _toast(tr('sync code copied — send it to your other device', '同步码已复制 — 发给另一台设备'));
  }

  Future<void> _syncPaste() async {
    final data = await Clipboard.getData('text/plain');
    final text = (data?.text ?? '').trim();
    if (!text.startsWith(_syncPrefix)) {
      _toast(tr('clipboard has no sync code', '剪贴板里没有同步码'));
      return;
    }
    try {
      final raw = utf8.decode(base64Decode(text.substring(_syncPrefix.length)));
      final m = (jsonDecode(raw) as Map).cast<String, dynamic>();
      if (m['tasks'] is! List) throw const FormatException('bad code');
      final local = (_state['updatedAt'] as num?)?.toInt() ?? 0;
      final remote = (m['updatedAt'] as num?)?.toInt() ?? 0;
      if (remote <= local) {
        _toast(tr('this device is already up to date', '本机已经是最新的一份了'));
        return;
      }
      _adoptState(m);
      _toast(tr('synced from the code', '已从同步码同步过来'));
    } catch (_) {
      _toast(tr('could not read that sync code', '同步码读不了'));
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(_navKey.currentContext!)
        .push(MaterialPageRoute<void>(builder: (_) => _SettingsPage(host: this)));
  }

  Future<void> _exportData() async {
    await Clipboard.setData(ClipboardData(text: jsonEncode(_state)));
    _toast(tr('copied — paste it somewhere safe', '已复制到剪贴板 — 去粘贴保存好'));
  }

  Future<void> _importData() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text ?? '';
    try {
      final raw = jsonDecode(text);
      if (raw is! Map || raw['tasks'] is! List) throw const FormatException('bad');
      final m = raw.cast<String, dynamic>();
      setState(() {
        _state = m;
        _pal = paletteFor((m['theme'] ?? 'night') as String);
        _undoState = null;
        _animItem = null;
      });
      _persist();
      _toast(tr('imported', '已导入'));
    } catch (_) {
      _toast(tr('could not read that data', '读不了这段数据'));
    }
  }

  void _loadDemo() {
    setState(() {
      _state = _core.demo(_today);
      _pal = paletteFor((_state['theme'] ?? 'night') as String);
      _undoState = null;
      _animItem = null;
    });
    _persist();
    _toast(tr('demo loaded', '示例已载入'));
  }

  void _resetData() {
    setState(() {
      _state = _core.newState();
      _pal = paletteFor((_state['theme'] ?? 'night') as String);
      _undoState = null;
      _animItem = null;
    });
    _persist();
    _toast(tr('reset — a clean room', '重置好了 — 重新开始'));
  }

  void _setSfx(bool on) {
    _dispatch({'type': 'setSfx', 'on': on});
    if (on) _playSound('done');
  }

  void _setHaptics(bool on) {
    _dispatch({'type': 'setHaptics', 'on': on});
    if (on) _haptic('medium');
  }

  // ---- Android background: keep-alive service + reminder permissions ----
  bool get _keepAliveOn => _state['keepAlive'] != false;
  Map<String, dynamic> _bgStatus = const {}; // {exactAlarm: bool, batteryExempt: bool} from native

  void _setKeepAlive(bool on) {
    _dispatch({'type': 'setKeepAlive', 'on': on});
    unawaited(_system.invokeMethod('keepAlive', {'on': on}).catchError((_) {}));
  }

  Future<void> _refreshBgStatus() async {
    try {
      final r = await _system.invokeMethod('status');
      if (r is Map && mounted) {
        setState(() {
          _bgStatus = {
            'exactAlarm': r['exactAlarm'] == true,
            'batteryExempt': r['batteryExempt'] == true,
          };
        });
      }
    } catch (_) {}
  }

  int _effortTotal() {
    final e = _state['effort'];
    if (e is Map) {
      var sum = 0;
      for (final v in e.values) {
        if (v is num) sum += v.toInt();
      }
      return sum;
    }
    return 0;
  }

  int _carriedDays(Map<String, dynamic> t) {
    final created = (t['created'] ?? '') as String;
    if (created.isEmpty) return 0;
    final a = DateTime.tryParse(created);
    final b = DateTime.tryParse(_today);
    if (a == null || b == null) return 0;
    return b.difference(a).inDays.clamp(0, 999);
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final pal = _pal;
    if (!_ready) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _themeFor(pal),
        home: Scaffold(
          backgroundColor: pal.bg,
          body: Center(
            child: Text('PIXODO',
                style: TextStyle(fontFamily: 'Fusion', fontSize: 26, letterSpacing: 4, color: pal.text)),
          ),
        ),
      );
    }

    final dark = pal.bg.computeLuminance() < 0.5;
    final overlay = SystemUiOverlayStyle(
      statusBarColor: pal.bg,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: pal.surface,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    );

    if (_state['onboarded'] != true) {
      return MaterialApp(
        title: 'PIXODO',
        debugShowCheckedModeBanner: false,
        theme: _themeFor(pal),
        home: AnnotatedRegion<SystemUiOverlayStyle>(value: overlay, child: _welcomePage(pal)),
      );
    }

    final strongActive = _focusStrong && _focusEnd != null;

    return MaterialApp(
      title: 'PIXODO',
      debugShowCheckedModeBanner: false,
      theme: _themeFor(pal),
      navigatorKey: _navKey,
      scaffoldMessengerKey: _messengerKey,
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlay,
        child: PopScope(
          canPop: _focusEnd == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _focusEnd != null && !_focusStrong) _finishFocus(false);
          },
          child: Scaffold(
          backgroundColor: pal.bg,
          extendBody: true,
          appBar: strongActive ? null : _appBar(pal),
          body: Stack(children: [
            Positioned.fill(child: _bg(pal)),
            if (strongActive)
              _strongFocusView(pal)
            else
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 140),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: KeyedSubtree(
                  key: ValueKey<int>(_tab),
                  child: RepaintBoundary(
                    child: _tab == 0
                        ? _todayPage(pal)
                        : (_tab == 1 ? _roomPage(pal) : (_tab == 2 ? _calmPage(pal) : _focusPage(pal))),
                  ),
                ),
              ),
            AnimatedBuilder(
              animation: _burstCtl,
              builder: (context, _) {
                final bt = _burstCtl.value;
                if (bt <= 0 || bt >= 1) return const SizedBox.shrink();
                return Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: BurstPainter(
                        t: bt,
                        origin: Offset(MediaQuery.of(context).size.width / 2,
                            MediaQuery.of(context).size.height * 0.30),
                        colors: [pal.accent, pal.hot, pal.cyan, pal.green, pal.purple, pal.text],
                      ),
                    ),
                  ),
                );
              },
            ),
          ]),
          floatingActionButton: (!strongActive && _tab == 0)
              ? FloatingActionButton(
                  onPressed: _openAddTaskSheet,
                  backgroundColor: pal.accent,
                  foregroundColor: pal.ink,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  child: const Icon(Icons.add),
                )
              : null,
          bottomNavigationBar: strongActive ? null : _bottomNav(pal),
        ),
        ),
      ),
    );
  }

  PreferredSizeWidget _appBar(Palette pal) {
    return AppBar(
      backgroundColor: pal.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('PIXODO',
            style: TextStyle(fontFamily: 'Fusion', fontSize: 20, letterSpacing: 2.5, color: pal.text)),
        Text('▮', style: TextStyle(fontFamily: 'Fusion', fontSize: 20, color: pal.accent)),
      ]),
      actions: [
        _coinChip(pal),
        IconButton(
          tooltip: tr('Settings', '设置'),
          onPressed: () {
            _haptic('select');
            _openSettings();
          },
          icon: Icon(Icons.settings_outlined, color: pal.text),
        ),
        const SizedBox(width: 2),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(2),
        child: SizedBox(height: 2, width: double.infinity, child: ColoredBox(color: pal.edge)),
      ),
    );
  }

  Widget _bottomNav(Palette pal) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border(top: BorderSide(color: pal.edge, width: 2)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          indicatorColor: pal.accent,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final on = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: 'Fusion',
              fontSize: 11,
              letterSpacing: 1,
              color: on ? pal.accent : pal.dim,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final on = states.contains(WidgetState.selected);
            return IconThemeData(color: on ? pal.ink : pal.dim, size: 22);
          }),
        ),
        child: NavigationBar(
          height: 66,
          selectedIndex: _tab,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) {
            _haptic('select');
            _goTab(i);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.check_box_outline_blank),
              selectedIcon: const Icon(Icons.check_box),
              label: tr('TODAY', '今天'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: tr('ROOM', '房间'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.spa_outlined),
              selectedIcon: const Icon(Icons.spa),
              label: tr('CALM', '静心'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.forest_outlined),
              selectedIcon: const Icon(Icons.forest),
              label: tr('FOCUS', '专注'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coinChip(Palette pal) {
    final coins = (_state['coins'] ?? 0) as int;
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: InkWell(
        onTap: () {
          _haptic('select');
          _goTab(1);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: pal.surface,
            border: Border.all(color: pal.edge, width: 2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _coin(),
            const SizedBox(width: 6),
            Text('$coins', style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
          ]),
        ),
      ),
    );
  }

  Widget _coin() => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: const Color(0xFFE0AF68),
          border: Border.all(color: const Color(0xFFB98A2E), width: 2),
        ),
      );

  Widget _panel(Palette pal, Widget child, {Color? border}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: pal.surface,
          border: Border.all(color: border ?? pal.edge, width: 2),
        ),
        child: child,
      );

  Widget _label(Palette pal, String s, {Color? color}) => Text(s,
      style: TextStyle(fontFamily: 'Fusion', fontSize: 12, letterSpacing: 2, color: color ?? pal.dim));

  ButtonStyle _tinyStyle(Palette pal, {bool active = false, bool outlined = false}) {
    final pad = const EdgeInsets.symmetric(horizontal: 10, vertical: 6);
    final txt = TextStyle(fontFamily: 'Fusion', fontSize: 11, letterSpacing: 1);
    if (outlined) {
      return OutlinedButton.styleFrom(
        padding: pad,
        minimumSize: const Size(0, 0),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: pal.text,
        side: BorderSide(color: pal.edge, width: 2),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        textStyle: txt,
      );
    }
    return FilledButton.styleFrom(
      padding: pad,
      minimumSize: const Size(0, 0),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: active ? pal.accent : pal.surface,
      foregroundColor: active ? pal.ink : pal.text,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      textStyle: txt,
    );
  }

  // ------------------------------------------------------------------ sheets

  Future<void> _openAddTaskSheet() async {
    final pal = _pal;
    _addCtl.clear();
    _whyCtl.clear();
    _whenCtl.clear();
    _newTaskAt = '';
    _newTaskDue = '';
    await showModalBottomSheet<void>(
      context: _navKey.currentContext!,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pal.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _label(pal, tr('NEW TASK', '新任务'), color: pal.accent),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(Icons.close, color: pal.dim),
                  ),
                ]),
                TextField(
                  controller: _addCtl,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text),
                  decoration: InputDecoration(hintText: tr('What is one small thing?', '一件小事是什么？')),
                  onSubmitted: (_) {
                    if (_addCtl.text.trim().isEmpty) return;
                    _submitAdd();
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _whyCtl,
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text),
                  decoration: InputDecoration(
                      hintText: tr('WHY — one line: why does it matter?', '为什么 — 一句话：它为什么重要？')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _whenCtl,
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text),
                  decoration: InputDecoration(
                      hintText: tr('WHEN / WHERE — e.g. after lunch, at my desk', '何时 / 何地 — 例如：午饭后，在书桌前')),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  OutlinedButton(
                    style: _tinyStyle(pal, outlined: true),
                    onPressed: () async {
                      await _pickReminderTime(ctx);
                      setSheet(() {});
                    },
                    child: Text(_newTaskAt.isEmpty && _newTaskDue.isEmpty
                        ? tr('REMIND ME — pick a date & time', '提醒 — 选日期和时间')
                        : tr('REMIND  ${_remindText(_newTaskDue, _newTaskAt)}',
                            '提醒  ${_remindText(_newTaskDue, _newTaskAt)}')),
                  ),
                  if (_newTaskAt.isNotEmpty || _newTaskDue.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    TextButton(
                      onPressed: () => setSheet(() {
                        _newTaskAt = '';
                        _newTaskDue = '';
                      }),
                      child: Text(tr('CLEAR', '清除')),
                    ),
                  ],
                ]),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (_addCtl.text.trim().isEmpty) return;
                      _submitAdd();
                      Navigator.of(ctx).pop();
                    },
                    child: Text(tr('ADD', '添加')),
                  ),
                ),
              ]),
            ),
          ),
        );
        });
      },
    );
  }

  Future<void> _pickReminderTime(BuildContext outerCtx) async {
    final pal = _pal;
    var chosen = DateTime.now().add(const Duration(minutes: 30));
    if (_newTaskDue.isNotEmpty) {
      final d = DateTime.tryParse(_newTaskDue);
      if (d != null) {
        final t = _newTaskAt.split(':');
        final hh = t.length == 2 ? (int.tryParse(t[0]) ?? 9) : 9;
        final mm = t.length == 2 ? (int.tryParse(t[1]) ?? 0) : 0;
        chosen = DateTime(d.year, d.month, d.day, hh, mm);
      }
    }
    final res = await showModalBottomSheet<bool>(
      context: outerCtx,
      backgroundColor: pal.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) {
        return SafeArea(
          child: SizedBox(
            height: 360,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 8, 0),
                child: Row(children: [
                  _label(pal, tr('REMIND AT', '提醒时间'), color: pal.accent),
                  const Spacer(),
                  TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('CLEAR', '不提醒'))),
                  FilledButton(
                    style: _tinyStyle(pal, active: true),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(tr('SET', '确定')),
                  ),
                  const SizedBox(width: 6),
                ]),
              ),
              Expanded(
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: pal.bg.computeLuminance() < 0.5 ? Brightness.dark : Brightness.light,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle:
                          TextStyle(fontFamily: 'Fusion', fontSize: 18, color: pal.text),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.dateAndTime,
                    use24hFormat: true,
                    initialDateTime: chosen,
                    minimumDate: DateTime.now().subtract(const Duration(days: 1)),
                    maximumDate: DateTime.now().add(const Duration(days: 365)),
                    onDateTimeChanged: (d) => chosen = d,
                  ),
                ),
              ),
            ]),
          ),
        );
      },
    );
    if (res == true) {
      final c = chosen;
      setState(() {
        _newTaskAt = '${_two(c.hour)}:${_two(c.minute)}';
        _newTaskDue = _dayStr(c);
      });
    } else if (res == false) {
      setState(() {
        _newTaskAt = '';
        _newTaskDue = '';
      });
    }
  }

  void _submitAdd() {
    final title = _addCtl.text.trim();
    if (title.isEmpty) return;
    _dispatch({
      'type': 'addTask',
      'title': title,
      'why': _whyCtl.text.trim(),
      'when': _whenCtl.text.trim(),
      'at': _newTaskAt,
      'due': _newTaskDue,
    });
    _addCtl.clear();
    _whyCtl.clear();
    _whenCtl.clear();
    _newTaskAt = '';
    _newTaskDue = '';
    _rescheduleReminders();
  }

  Future<void> _openTaskSheet(String id) async {
    final pal = _pal;
    await showModalBottomSheet<void>(
      context: _navKey.currentContext!,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: pal.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) => _TaskSheet(host: this, id: id),
    );
  }

  // ------------------------------------------------------------------ TODAY

  // ------------------------------------------------------------------ background / welcome / focus

  Widget _bg(Palette pal) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _bgT,
        builder: (context, t, _) => CustomPaint(
            painter: LandscapePainter(
                pal: pal, phase: t, bg: (_state['bg'] ?? 'hills') as String)),
      ),
    );
  }

  Widget _welcomeCard(Palette pal, String num, String title, String body) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: pal.surface, border: Border.all(color: pal.line, width: 2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$num ', style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.accent)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
            const SizedBox(height: 3),
            Text(body, style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim, height: 1.4)),
          ]),
        ),
      ]),
    );
  }

  Widget _welcomePage(Palette pal) {
    return Scaffold(
      backgroundColor: pal.bg,
      body: Stack(children: [
        Positioned.fill(child: _bg(pal)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Spacer(),
                TextButton(
                  onPressed: () {
                    _lang(_zh ? 'en' : 'zh');
                    setState(() {});
                  },
                  child: Text(_zh ? 'EN' : '中文'),
                ),
              ]),
              const Spacer(),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('PIXODO',
                    style: TextStyle(fontFamily: 'Fusion', fontSize: 42, letterSpacing: 4, color: pal.text)),
                Text('▮', style: TextStyle(fontFamily: 'Fusion', fontSize: 42, color: pal.accent)),
              ]),
              const SizedBox(height: 6),
              Text(tr('A pixel todo that starts small.', '像素待办 · 从一件小事开始。'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.dim)),
              const SizedBox(height: 22),
              _welcomeCard(
                  pal,
                  '01',
                  tr('One NOW, not forty', '一次只做一件事'),
                  tr('The card on top is the only thing you have to think about.',
                      '最上面那张卡，是你此刻唯一要想的事。')),
              _welcomeCard(
                  pal,
                  '02',
                  tr('Start for two minutes', '先做两分钟'),
                  tr('A start small enough to agree to. Effort counts even if you stop.',
                      '小到能答应的开始。就算停下，努力也算数。')),
              _welcomeCard(
                  pal,
                  '03',
                  tr('Coins build your room', '金币布置你的房间'),
                  tr('Finish a task → 1 coin. Sit 10 calm minutes → 1 coin. Spend them on a 3D room.',
                      '完成一件 → 1 金币；静心 10 分钟 → 1 金币；把它们花在一间 3D 房间里。')),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    _haptic('medium');
                    _dispatch({'type': 'setOnboarded', 'on': true});
                    setState(() {});
                  },
                  child: Text(tr("LET'S START", '开始使用')),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  String _cropName(int m) {
    if (m >= 60) return tr('Sunflower', '向日葵');
    if (m >= 45) return tr('Carrot', '胡萝卜');
    if (m >= 25) return tr('Wheat', '小麦');
    return tr('Sprout', '嫩芽');
  }

  /// Full-screen, vertically centred view shown while a strong focus session is running.
  Widget _strongFocusView(Palette pal) {
    final crops = _crops();
    final plots = (_catalog['fieldPlots'] as int?) ?? 12;
    final now = DateTime.now();
    final remain = _focusEnd!.difference(now);
    final totalMs = _focusMins * 60000;
    final elapsed = now.difference(_focusStart!).inMilliseconds;
    final growth = (elapsed / totalMs).clamp(0.0, 1.0).toDouble();

    return SafeArea(
      child: Stack(children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 20, 28, 110),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('STRONG FOCUS', '强专注中'),
                  style: TextStyle(
                      fontFamily: 'Fusion', fontSize: 15, letterSpacing: 4, color: pal.hot)),
              const SizedBox(height: 14),
              Text(_fmtDur(remain),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 76, height: 1.0, color: pal.text, letterSpacing: 2)),
              const SizedBox(height: 6),
              Text(tr('${_focusMins} min · ${_cropName(_focusMins)} growing', '${_focusMins} 分钟 · ${_cropName(_focusMins)}在长大'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.cyan)),
              const SizedBox(height: 26),
              SizedBox(
                width: 300,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Container(
                    decoration:
                        BoxDecoration(color: pal.surface, border: Border.all(color: pal.edge, width: 2)),
                    child: CustomPaint(
                      painter: FarmPainter(
                        pal: pal,
                        crops: crops,
                        plots: plots,
                        growing: growth,
                        growingMinutes: _focusMins,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                  tr('The phone is locked to this screen. Calls and messages still come through.',
                      '手机被锁在这一屏。电话和信息照常进来。'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
            ]),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 22,
          child: GestureDetector(
            onLongPress: _forceUnlock,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: pal.hot, width: 2)),
              child: Text(tr('HOLD TO FORCE UNLOCK', '长按强制解锁'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.hot)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _focusPage(Palette pal) {
    final active = _focusEnd != null;
    final crops = _crops();
    final plots = (_catalog['fieldPlots'] as int?) ?? 12;
    final now = DateTime.now();
    final remain = active ? _focusEnd!.difference(now) : Duration.zero;
    final totalMs = _focusMins * 60000;
    final elapsed = active ? now.difference(_focusStart!).inMilliseconds : 0;
    final growth = active ? (elapsed / totalMs).clamp(0.0, 1.0).toDouble() : 0.0;
    final planted = crops.length;
    final full = planted >= plots;
    final ripe = crops.where((c) => c['dead'] != true).fold<int>(
        0, (a, c) => a + ((((c['minutes'] as num?) ?? 0).toInt()) ~/ 10));
    final ready = ripe > 0;
    final hasDead = crops.any((c) => c['dead'] == true);
    final canHarvest = planted > 0;
    final harvested = (_state['harvested'] as num?)?.toInt() ?? 0;

    final farmPanel = AspectRatio(
      aspectRatio: 4 / 3,
      child: Container(
        decoration: BoxDecoration(color: pal.surface, border: Border.all(color: pal.edge, width: 2)),
        child: CustomPaint(
          painter: FarmPainter(
            pal: pal,
            crops: crops,
            plots: plots,
            growing: active ? growth : null,
            growingMinutes: _focusMins,
          ),
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        Row(children: [
          _label(pal, tr('FOCUS', '专注'), color: pal.text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(tr('plant a crop · harvest for coins', '种一株作物 · 收获换金币'),
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
          ),
        ]),
        const SizedBox(height: 8),
        if (!active) ...[
          _panel(
            pal,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label(pal, tr('HOW LONG?', '专注多久？'), color: pal.accent),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final m in [10, 25, 45, 60])
                  FilledButton(
                    style: _tinyStyle(pal, active: _focusDraft == m),
                    onPressed: () => setState(() => _focusDraft = m),
                    child: Text('$m · ${_cropName(m)}'),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(
                  tr('${_cropName(_focusDraft)} — after ${_focusDraft} focused minutes it is ripe: ${_focusDraft ~/ 10} coin${_focusDraft ~/ 10 == 1 ? '' : 's'}. Same rate as calm: 10 minutes = 1 coin.',
                      '${_cropName(_focusDraft)} — 专注满 ${_focusDraft} 分钟成熟：${_focusDraft ~/ 10} 枚金币。和静心同价：10 分钟 = 1 金币。'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Strong focus', '强专注模式'),
                        style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
                    const SizedBox(height: 2),
                    Text(
                        tr(
                            'Locks the phone to this screen. Calls and messages still come through. Long-press to force unlock.',
                            '把手机锁在这个页面；电话和信息照常进来。长按可强制解锁。'),
                        style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
                  ]),
                ),
                Switch(
                  key: const ValueKey('strongFocusSwitch'),
                  value: _focusStrong,
                  onChanged: (v) => setState(() => _focusStrong = v),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 10),
          farmPanel,
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _startFocus,
              child: Text(tr('PLANT & FOCUS  ${_focusDraft}m', '种下并专注  ${_focusDraft} 分钟')),
            ),
          ),
        ] else ...[
          _panel(
            pal,
            Column(children: [
              Text(_fmtDur(remain),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 50, color: pal.text, letterSpacing: 2)),
              const SizedBox(height: 2),
              Text(
                  _focusStrong
                      ? tr('STRONG FOCUS — locked', '强专注中 — 已锁定')
                      : tr('${_focusMins} minute ${_cropName(_focusMins)}', '${_focusMins} 分钟的${_cropName(_focusMins)}'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.hot)),
            ]),
          ),
          const SizedBox(height: 10),
          farmPanel,
          const SizedBox(height: 12),
          if (_focusStrong)
            GestureDetector(
              onLongPress: _forceUnlock,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(border: Border.all(color: pal.hot, width: 2)),
                child: Text(tr('HOLD TO FORCE UNLOCK', '长按强制解锁'),
                    style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.hot)),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _finishFocus(false),
                child: Text(tr('GIVE UP — the crop withers', '放弃 — 作物会枯萎')),
              ),
            ),
          const SizedBox(height: 8),
          Text(tr('Calls and messages are not blocked during focus.', '专注期间不拦截电话和信息。'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
        ],
        const SizedBox(height: 16),
        _label(pal, tr('FARM — $planted / $plots plots', '农田 — $planted / $plots 块地'), color: pal.text),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Text(
                ready
                    ? tr('$ripe coin${ripe > 1 ? 's' : ''} ripe in the field — harvest to collect',
                        '田里有 $ripe 枚金币熟了 — 收获就能拿')
                    : (hasDead
                        ? tr('nothing ripe — harvest clears the withered crops',
                            '没有成熟的 — 收获可以清掉枯萎的作物')
                        : (full
                            ? tr('field full — the next crop harvests this field first',
                                '田地满了 — 下一株成熟时会先自动收获')
                            : tr('10 focus minutes = 1 coin — same rate as calm, no inflation.',
                                '专注 10 分钟 = 1 金币 — 和静心同价，不通胀。'))),
                style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: _tinyStyle(pal, active: ready),
            onPressed: canHarvest ? () => _dispatch({'type': 'harvest'}) : null,
            child: Text(tr('HARVEST', '收获')),
          ),
        ]),
        const SizedBox(height: 6),
        Text(tr('$harvested crops harvested so far', '已收获 $harvested 株作物'),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
      ],
    );
  }

  Widget _todayPage(Palette pal) {
    final tasks = _tasks();
    final pending = tasks.where((t) => t['done'] != true).toList();
    final now = _nowTask();
    final effort = (((_state['effort'] as Map?)?[_today]) ?? 0) as int;
    final doneToday = tasks.where((t) => t['done'] == true && t['day'] == _today).length;
    final total = pending.length + doneToday;
    final queue = pending.where((t) => t['id'] != (now?['id'])).toList();
    final doneList = tasks.where((t) => t['done'] == true && t['day'] == _today).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        _strip(pal, effort, doneToday, total),
        const SizedBox(height: 12),
        if (now != null) _nowCard(pal, now) else _emptyCard(pal),
        if (queue.isNotEmpty) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _label(pal, tr('UP NEXT — ${queue.length}', '接下来 — ${queue.length} 件')),
          ),
          for (var i = 0; i < queue.length; i++) _queueRow(pal, queue[i], i + 2),
        ],
        if (doneList.isNotEmpty) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _label(pal, tr('DONE TODAY — ${doneList.length}', '今天完成 — ${doneList.length}')),
          ),
          for (final t in doneList)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(Icons.check_box, size: 16, color: pal.green),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(t['title'] as String,
                      style: TextStyle(
                          fontFamily: 'Fusion',
                          fontSize: 14,
                          color: pal.dim,
                          decoration: TextDecoration.lineThrough)),
                ),
              ]),
            ),
        ],
        const SizedBox(height: 22),
        _recallSection(pal),
      ],
    );
  }

  Widget _strip(Palette pal, int effort, int doneToday, int totalToday) {
    return _panel(
      pal,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _label(pal, tr('EFFORT BLOCKS', '努力格'), color: pal.text),
            const Spacer(),
            Text('$doneToday/$totalToday', style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.text)),
          ]),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < math.max(10, effort); i++)
                Expanded(
                  child: Container(
                    height: 14,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: i < effort ? pal.green : pal.line,
                      border: Border.all(color: i < effort ? pal.green : pal.edge, width: 1),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tr('$effort blocks today — effort counts, finished or not', '今天 $effort 格 — 完成与否，努力都算数'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
        ],
      ),
    );
  }

  Widget _emptyCard(Palette pal) {
    return _panel(
      pal,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(pal, tr('NOW', '当下'), color: pal.accent),
          const SizedBox(height: 8),
          Text(tr('Nothing waiting.', '眼下没有排队的事。'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 18, color: pal.text)),
          const SizedBox(height: 4),
          Text(tr('Tap + to add one small thing — one is enough.', '点右下角 + 加一件小事 — 一件就够。'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
        ],
      ),
    );
  }

  Widget _nowCard(Palette pal, Map<String, dynamic> t) {
    final id = t['id'] as String;
    final steps = (t['steps'] as List? ?? const []).cast<Map>().toList();
    final step = _nextStep(t);
    final why = (t['why'] ?? '') as String;
    final when = (t['when'] ?? '') as String;
    final at = (t['at'] ?? '') as String;
    final due = (t['due'] ?? '') as String;
    final running = _timerEnd != null;
    final remain = running ? _timerEnd!.difference(DateTime.now()) : Duration.zero;
    final carried = _carriedDays(t);

    return _panel(
      pal,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _label(pal, tr('NOW', '当下'), color: pal.accent),
            const Spacer(),
            if (running)
              Text('${_two(remain.inMinutes)}:${_two(remain.inSeconds % 60)}',
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 26, color: pal.hot)),
          ]),
          const SizedBox(height: 8),
          Text(t['title'] as String,
              style: TextStyle(fontFamily: 'Fusion', fontSize: 20, color: pal.text, height: 1.2)),
          if (carried > 0) ...[
            const SizedBox(height: 4),
            Text(
                tr('carried $carried day${carried > 1 ? 's' : ''} — still fine',
                    '拖了 $carried 天 — 没关系'),
                style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
          ],
          if (step != null) ...[
            const SizedBox(height: 6),
            Text('→ $step', style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.cyan)),
          ],
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              InkWell(
                onTap: () => _dispatch({'type': 'toggleStep', 'id': id, 'index': i}),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: steps[i]['done'] == true ? pal.green : Colors.transparent,
                        border: Border.all(
                            color: steps[i]['done'] == true ? pal.green : pal.edge, width: 2),
                      ),
                    ),
                    Expanded(
                      child: Text(steps[i]['text'] as String,
                          style: TextStyle(
                              fontFamily: 'Fusion',
                              fontSize: 13,
                              color: steps[i]['done'] == true ? pal.dim : pal.text,
                              decoration: steps[i]['done'] == true
                                  ? TextDecoration.lineThrough
                                  : null)),
                    ),
                  ]),
                ),
              ),
          ],
          if (why.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('WHY  $why', style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.purple)),
          ],
          if (when.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('WHEN  $when', style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.purple)),
          ],
          if (at.isNotEmpty || due.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(tr('REMIND  ${_remindText(due, at)}', '提醒  ${_remindText(due, at)}'),
                style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.hot)),
          ],
          const SizedBox(height: 12),
          if (!running)
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                onPressed: () {
                  _haptic('select');
                  setState(() {
                    _timerMode = 1;
                    _timerEnd = DateTime.now().add(const Duration(minutes: 2));
                  });
                },
                child: Text(tr('START 2:00', '开始 2:00')),
              ),
              OutlinedButton(
                onPressed: () {
                  _timerEnd = null;
                  _timerMode = 0;
                  _dispatch({'type': 'complete', 'id': id});
                },
                child: Text(tr('DONE +1', '完成 +1')),
              ),
              TextButton(
                onPressed: () {
                  _timerEnd = null;
                  _timerMode = 0;
                  _dispatch({'type': 'deleteTask', 'id': id});
                },
                child: Text(tr('LET GO', '放下')),
              ),
            ])
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (_timerMode == 1)
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _timerMode = 2;
                      _timerEnd = DateTime.now().add(const Duration(minutes: 25));
                    });
                  },
                  child: Text(tr('KEEP GOING 25:00', '继续 25:00')),
                ),
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _timerEnd = null;
                    _timerMode = 0;
                  });
                  _dispatch({'type': 'logEffort'});
                },
                child: Text(tr('STOP', '停下')),
              ),
            ]),
        ],
      ),
    );
  }

  Widget _queueRow(Palette pal, Map<String, dynamic> t, int idx) {
    final id = t['id'] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey('q-$id'),
        direction: DismissDirection.endToStart,
        background: Container(
          color: pal.red.withValues(alpha: 0.85),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 14),
          child: Text(tr('LET GO', '放下'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, letterSpacing: 1, color: pal.ink)),
        ),
        onDismissed: (_) {
          _haptic('light');
          _dispatch({'type': 'deleteTask', 'id': id});
        },
        child: Material(
          color: pal.surface,
          child: InkWell(
            onTap: () {
              _haptic('select');
              _openTaskSheet(id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              decoration: BoxDecoration(border: Border.all(color: pal.line, width: 2)),
              child: Row(children: [
                Text('${_two(idx)} ', style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.accent)),
                Expanded(
                  child: Text(t['title'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
                ),
                Icon(Icons.chevron_right, color: pal.dim, size: 18),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _recallSection(Palette pal) {
    final cards = ((_state['cards'] as List?) ?? const []).cast<Map>().toList();
    final due = cards.where((c) => ((c['due'] ?? '') as String).compareTo(_today) <= 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(pal, tr('RECALL — SPACED REVIEW', '回忆 — 间隔复习')),
      const SizedBox(height: 6),
      if (due.isEmpty)
        Text(tr('no cards due today · add a question below', '今天没有到期卡片 · 在下面加一个问题'),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim))
      else
        for (final c in due) ...[
          _panel(
            pal,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['q'] as String, style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
              if (_revealed.contains(c['id'])) ...[
                const SizedBox(height: 6),
                Text(c['a'] as String, style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.cyan)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  FilledButton(
                    style: _tinyStyle(pal, active: true),
                    onPressed: () {
                      setState(() => _revealed.remove(c['id']));
                      _dispatch({'type': 'reviewCard', 'id': c['id'], 'got': true});
                    },
                    child: Text(tr('GOT IT', '记住了')),
                  ),
                  OutlinedButton(
                    style: _tinyStyle(pal, outlined: true),
                    onPressed: () {
                      setState(() => _revealed.remove(c['id']));
                      _dispatch({'type': 'reviewCard', 'id': c['id'], 'got': false});
                    },
                    child: Text(tr('MISSED', '没记住')),
                  ),
                ]),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton(
                    style: _tinyStyle(pal, outlined: true),
                    onPressed: () => setState(() => _revealed.add(c['id'] as String)),
                    child: Text(tr('SHOW ANSWER', '看答案')),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 6),
        ],
      const SizedBox(height: 4),
      if (!_cardFormOpen)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: _tinyStyle(pal, outlined: true),
            onPressed: () => setState(() => _cardFormOpen = true),
            child: Text(tr('+ ADD CARD', '+ 加一张卡')),
          ),
        )
      else ...[
        TextField(
          controller: _cardQCtl,
          style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text),
          decoration: InputDecoration(hintText: tr('question / prompt', '问题 / 提示')),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _cardACtl,
          style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text),
          decoration: InputDecoration(hintText: tr('answer', '答案')),
        ),
        const SizedBox(height: 6),
        Row(children: [
          FilledButton(
            style: _tinyStyle(pal, active: true),
            onPressed: _addCard,
            child: Text(tr('ADD CARD', '添加卡片')),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: () => setState(() => _cardFormOpen = false),
            child: Text(tr('CANCEL', '取消')),
          ),
        ]),
      ],
    ]);
  }

  void _addCard() {
    final q = _cardQCtl.text.trim();
    final a = _cardACtl.text.trim();
    if (q.isEmpty || a.isEmpty) return;
    _dispatch({'type': 'addCard', 'q': q, 'a': a});
    _cardQCtl.clear();
    _cardACtl.clear();
    setState(() => _cardFormOpen = false);
  }

  // ------------------------------------------------------------------ ROOM

  Widget _roomPage(Palette pal) {
    final owned = ((_state['owned'] as List?) ?? const []).cast<String>().toSet();
    final items = (_catalog['items'] as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final room = (_catalog['room'] as Map).cast<String, dynamic>();
    final animId = _animItem;
    final animBoxes = <VoxBox>[];
    final ownedBoxes = <VoxBox>[];
    final tints = (_state['tints'] as Map?) ?? const {};
    final scene = (_state['roomScene'] ?? 'night') as String;
    final rpal = roomScenePalette(pal, scene);
    for (final it in items) {
      final isOwned = owned.contains(it['id']);
      final isAnim = animId != null && it['id'] == animId && isOwned;
      final tint = (tints[it['id']] as num?)?.toInt() ?? 0;
      if (isOwned || isAnim) {
        for (final b in (it['boxes'] as List)) {
          var box = VoxBox.fromJson((b as Map).cast<String, dynamic>());
          if (tint > 0) box = box.withTint(tint);
          if (isAnim) {
            animBoxes.add(box);
          } else {
            ownedBoxes.add(box);
          }
        }
      }
    }
    final coins = (_state['coins'] ?? 0) as int;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        Row(children: [
          _label(pal, tr('MY ROOM', '我的房间'), color: pal.text),
          const Spacer(),
          _coin(),
          const SizedBox(width: 5),
          Text('$coins', style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final sc in kRoomScenes) _sceneChip(pal, scene, sc),
        ]),
        const SizedBox(height: 8),
        GestureDetector(
          onPanUpdate: (d) => setState(() => _yaw = (_yaw + d.delta.dx * 0.22).clamp(25.0, 65.0)),
          onDoubleTap: () => setState(() => _yaw = 45),
          child: AspectRatio(
            aspectRatio: 320 / 200,
            child: Container(
              decoration: BoxDecoration(color: pal.surface, border: Border.all(color: pal.edge, width: 2)),
              child: AnimatedBuilder(
                animation: _roomAnimCtl,
                builder: (context, _) => CustomPaint(
                  painter: RoomPainter(
                    pal: rpal,
                    owned: ownedBoxes,
                    anim: animBoxes,
                    animT: _roomAnimCtl.value,
                    w: (room['w'] as num).toDouble(),
                    d: (room['d'] as num).toDouble(),
                    h: (room['h'] as num).toDouble(),
                    yaw: _yaw,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
              child: Text(tr('drag to turn · double-tap to reset', '拖动转视角 · 双击复位'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim))),
          Text(tr('${owned.length} / ${items.length} things', '${owned.length} / ${items.length} 件'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
        ]),
        const SizedBox(height: 16),
        _label(pal, tr('SHOP', '商店')),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (ctx, c) {
          final w = (c.maxWidth - 8) / 2;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final it in items) SizedBox(width: w, child: _shopTile(pal, it, owned, coins)),
            ],
          );
        }),
      ],
    );
  }

  Widget _sceneChip(Palette pal, String cur, List<String> sc) {
    final on = cur == sc[0];
    return GestureDetector(
      onTap: () {
        _haptic('select');
        _dispatch({'type': 'setRoomScene', 'scene': sc[0]});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: on ? pal.accent : pal.surface,
          border: Border.all(color: on ? pal.accent : pal.line, width: 2),
        ),
        child: Text(tr(sc[1], sc[2]),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: on ? pal.ink : pal.text)),
      ),
    );
  }

  Widget _shopTile(Palette pal, Map<String, dynamic> it, Set<String> owned, int coins) {
    final id = it['id'] as String;
    final cost = (it['cost'] as num).toInt();
    final isOwned = owned.contains(id);
    final tints = (_state['tints'] as Map?) ?? const {};
    final tintIdx = isOwned ? ((tints[id] as num?)?.toInt() ?? 0) : 0;
    var boxes = (it['boxes'] as List).map((b) => VoxBox.fromJson((b as Map).cast<String, dynamic>())).toList();
    // the thumbnail shows the chosen colourway
    if (tintIdx > 0) boxes = boxes.map((b) => b.withTint(tintIdx)).toList();
    // the most saturated box colour is the swatch base
    Color baseColor = boxes.isNotEmpty ? boxes.first.color : pal.accent;
    var bestSat = -1.0;
    for (final b in boxes) {
      final sat = HSLColor.fromColor(b.color).saturation;
      if (sat > bestSat) {
        bestSat = sat;
        baseColor = b.color;
      }
    }
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(color: isOwned ? pal.accent : pal.line, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          height: 64,
          width: double.infinity,
          color: pal.bg,
          child: CustomPaint(painter: ThumbPainter(boxes)),
        ),
        const SizedBox(height: 6),
        Text(_itemName(it),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: isOwned ? pal.dim : pal.text)),
        const SizedBox(height: 2),
        Row(children: [
          _coin(),
          const SizedBox(width: 4),
          Text('$cost', style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.text)),
          const Spacer(),
        ]),
        const SizedBox(height: 4),
        if (isOwned) ...[
          Text(tr('IN YOUR ROOM', '已在房间里'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 10, color: pal.accent)),
          const SizedBox(height: 4),
          Row(children: [
            for (var t = 0; t < 6; t++)
              GestureDetector(
                key: ValueKey('tint_${id}_$t'),
                onTap: () {
                  _haptic('select');
                  _dispatch({'type': 'setTint', 'id': id, 'tint': t});
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 4),
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: tintColor(baseColor, t),
                    border: Border.all(
                        color: t == tintIdx ? pal.accent : pal.line, width: t == tintIdx ? 2 : 1),
                  ),
                ),
              ),
          ]),
        ] else if (coins >= cost)
          FilledButton(
            style: _tinyStyle(pal, active: true),
            onPressed: () => _dispatch({'type': 'buyItem', 'id': id}),
            child: Text(tr('BUY', '买')),
          )
        else
          Text(tr('${cost - coins} more coin${cost - coins > 1 ? 's' : ''} to go', '还差 ${cost - coins} 枚金币'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
      ]),
    );
  }

  // ------------------------------------------------------------------ CALM

  String _fmtDur(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${_two(m)}:${_two(s)}';
  }

  Widget _calmPage(Palette pal) {
    final med = _state['med'] as Map?;
    if (med == null) return _calmSetup(pal);
    final minutes = (med['minutes'] ?? 20) as int;
    final startAt = (med['startAt'] ?? 0) as int;
    final given = (med['given'] ?? 0) as int;
    final elapsed = DateTime.now().millisecondsSinceEpoch - startAt;
    final remain = Duration(milliseconds: (minutes * 60000 - elapsed).clamp(0, 1 << 40));
    final nextCoinIn = (given + 1) * 10 * 60000 - elapsed;
    final allIn = given >= minutes ~/ 10;
    final plan = minutes ~/ 10;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
      children: [
        Row(children: [
          _label(pal, tr('CALM', '静心'), color: pal.text),
          const Spacer(),
          Text(tr('$given / $plan coins in the jar', '$given / $plan 枚在罐子里'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
        ]),
        const SizedBox(height: 2),
        Center(
          child: Text(_fmtDur(remain),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 44, color: pal.text, letterSpacing: 2)),
        ),
        Center(
          child: Text(
              allIn
                  ? tr('all coins are in — finish whenever', '金币都进罐了 — 什么时候结束都行')
                  : tr('next coin in ${_fmtDur(Duration(milliseconds: nextCoinIn.clamp(0, 1 << 40)))}',
                      '下一枚金币 ${_fmtDur(Duration(milliseconds: nextCoinIn.clamp(0, 1 << 40)))}'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.cyan)),
        ),
        const SizedBox(height: 4),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: AspectRatio(
              aspectRatio: 0.80,
              child: AnimatedBuilder(
                animation: _dropCtl,
                builder: (context, _) {
                  final dropping = _dropCtl.status == AnimationStatus.forward;
                  final shown = dropping ? math.max(0, given - 1) : given;
                  return CustomPaint(
                      painter: JarPainter(pal: pal, coins: shown, dropT: dropping ? _dropCtl.value : 1));
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: AnimatedBuilder(
            animation: _breath!,
            builder: (context, _) {
              final t = _breath!.value;
              final k = 0.72 + 0.28 * math.sin(t * 2 * math.pi);
              final s = t * 12;
              final phase = s < 4
                  ? tr('breathe in', '吸气')
                  : (s < 6 ? tr('hold', '屏住') : (s < 10 ? tr('breathe out', '呼气') : tr('rest', '停')));
              return Column(children: [
                Container(
                  width: 44 * k,
                  height: 44 * k,
                  decoration: BoxDecoration(
                    color: pal.accent.withValues(alpha: 0.85),
                    border: Border.all(color: pal.hot, width: 2),
                  ),
                ),
                const SizedBox(height: 4),
                Text(phase, style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
              ]);
            },
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: OutlinedButton(
            onPressed: () => _dispatch({'type': 'stopMed'}),
            child: Text(tr('STOP', '停下')),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(tr('a coin drops into the jar every 10 minutes you sit', '每坐满 10 分钟，就有一枚金币掉进罐子'),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
        ),
      ],
    );
  }

  Widget _calmSetup(Palette pal) {
    final mins = _calmDraft;
    final coins = mins ~/ 10;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
      children: [
        Row(children: [
          _label(pal, tr('CALM', '静心'), color: pal.text),
          const Spacer(),
          Text(tr('10 minutes = 1 coin', '10 分钟 = 1 金币'),
              style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
        ]),
        const SizedBox(height: 2),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: AspectRatio(
              aspectRatio: 0.80,
              child: CustomPaint(painter: JarPainter(pal: pal, coins: coins)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        _panel(
            pal,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('MINUTES  $mins', '分钟  $mins'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 16, color: pal.text)),
              Slider(
                value: mins.toDouble(),
                min: 10,
                max: 90,
                divisions: 16,
                onChanged: (v) => setState(() => _calmDraft = v.round()),
                onChangeEnd: (v) => _dispatch({'type': 'setCalmMin', 'minutes': v.round()}),
              ),
              Row(children: [
                _label(pal, tr('THIS SESSION:', '本次静心：')),
                const SizedBox(width: 6),
                _coin(),
                const SizedBox(width: 4),
                Text('$coins', style: TextStyle(fontFamily: 'Fusion', fontSize: 18, color: pal.hot)),
                const Spacer(),
                FilledButton(
                  onPressed: () => _dispatch({'type': 'startMed', 'minutes': mins}),
                  child: Text(tr('START', '开始')),
                ),
              ]),
            ])),
        const SizedBox(height: 10),
        Text(
            tr('each coin lands in the jar when its 10 minutes pass — you can stop any time and keep what is already in.',
                '每满 10 分钟，一枚金币落进罐子 — 随时可以停，已经在罐子里的都归你。'),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
      ],
    );
  }
}

// ---------------------------------------------------------------------- sheets

class _TaskSheet extends StatefulWidget {
  final _PixodoShellState host;
  final String id;
  const _TaskSheet({required this.host, required this.id});

  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  final _stepCtl = TextEditingController();

  @override
  void dispose() {
    _stepCtl.dispose();
    super.dispose();
  }

  void _addStep() {
    final text = _stepCtl.text.trim();
    if (text.isEmpty) return;
    widget.host._dispatch({'type': 'addStep', 'id': widget.id, 'text': text});
    _stepCtl.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final pal = host._pal;
    final t = host._taskById(widget.id);
    if (t == null) return const SizedBox(height: 80);
    final title = (t['title'] ?? '') as String;
    final steps = ((t['steps'] as List?) ?? const []).cast<Map>().toList();
    final why = (t['why'] ?? '') as String;
    final when = (t['when'] ?? '') as String;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            host._label(pal, host.tr('TASK', '任务'), color: pal.accent),
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(Icons.close, color: pal.dim),
            ),
          ]),
          Text(title, style: TextStyle(fontFamily: 'Fusion', fontSize: 20, color: pal.text, height: 1.2)),
          const SizedBox(height: 8),
          for (var i = 0; i < steps.length; i++)
            InkWell(
              onTap: () {
                host._dispatch({'type': 'toggleStep', 'id': widget.id, 'index': i});
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: steps[i]['done'] == true ? pal.green : Colors.transparent,
                      border: Border.all(color: steps[i]['done'] == true ? pal.green : pal.edge, width: 2),
                    ),
                  ),
                  Expanded(
                    child: Text(steps[i]['text'] as String,
                        style: TextStyle(
                            fontFamily: 'Fusion',
                            fontSize: 13,
                            color: steps[i]['done'] == true ? pal.dim : pal.text,
                            decoration: steps[i]['done'] == true ? TextDecoration.lineThrough : null)),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _stepCtl,
                style: TextStyle(fontFamily: 'Fusion', fontSize: 14, color: pal.text),
                decoration: InputDecoration(hintText: host.tr('add a step (optional)', '加一个步骤（可选）')),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addStep(),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              onPressed: _addStep,
              icon: Icon(Icons.add, color: pal.accent),
            ),
          ]),
          if (why.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('WHY  $why', style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.purple)),
          ],
          if (when.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('WHEN  $when', style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.purple)),
          ],
          if (((t['at'] ?? '') as String).isNotEmpty || ((t['due'] ?? '') as String).isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
                host.tr(
                    'REMIND  ${host._remindText((t['due'] ?? '') as String, (t['at'] ?? '') as String)}',
                    '提醒  ${host._remindText((t['due'] ?? '') as String, (t['at'] ?? '') as String)}'),
                style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.hot)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () {
                  host._dispatch({'type': 'complete', 'id': widget.id});
                  Navigator.of(context).pop();
                },
                child: Text(host.tr('DONE +1', '完成 +1')),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () {
                host._dispatch({'type': 'deleteTask', 'id': widget.id});
                Navigator.of(context).pop();
              },
              child: Text(host.tr('LET GO', '放下')),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------- settings & why

class _SettingsPage extends StatefulWidget {
  final _PixodoShellState host;
  const _SettingsPage({required this.host});

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  late final TextEditingController _urlCtl;
  late final TextEditingController _userCtl;
  late final TextEditingController _passCtl;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _urlCtl = TextEditingController(text: widget.host._syncUrl);
    _userCtl = TextEditingController(text: widget.host._syncUser);
    _passCtl = TextEditingController(text: widget.host._syncPass);
    widget.host._refreshBgStatus();
  }

  /// Calls a native "pixodo/system" action (opens a system settings screen) and refreshes the status line.
  Future<void> _sysCall(String method) async {
    try {
      await _PixodoShellState._system.invokeMethod(method);
    } catch (_) {}
    await widget.host._refreshBgStatus();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _urlCtl.dispose();
    _userCtl.dispose();
    _passCtl.dispose();
    super.dispose();
  }

  Future<void> _runDavSync() async {
    final host = widget.host;
    await host._setSyncConfig(_urlCtl.text, _userCtl.text, _passCtl.text);
    if (!mounted) return;
    setState(() => _syncing = true);
    await host._davSync();
    if (!mounted) return;
    setState(() => _syncing = false);
  }

  Widget _stat(Palette pal, String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: TextStyle(fontFamily: 'Fusion', fontSize: 18, color: pal.accent)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
        ]),
      );

  Widget _themeTile(_PixodoShellState host, Palette cur, Palette p) {
    final sel = p.id == cur.id;
    return InkWell(
      onTap: () {
        host._haptic('select');
        host._dispatch({'type': 'setTheme', 'theme': p.id});
        setState(() {});
      },
      child: Container(
        height: 64,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: p.bg,
          border: Border.all(color: sel ? cur.accent : p.line, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(width: 10, height: 10, color: p.accent),
              const SizedBox(width: 3),
              Container(width: 10, height: 10, color: p.text),
              const SizedBox(width: 3),
              Container(width: 10, height: 10, color: p.hot),
            ]),
            Row(children: [
              Expanded(
                child: Text(
                  paletteLabel(p, host._zh),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 9, letterSpacing: 0.5, color: p.text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (sel) Icon(Icons.check, size: 12, color: p.accent),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _bgTile(_PixodoShellState host, Palette pal, String id) {
    final sel = (host._state['bg'] ?? 'hills') == id;
    final String label;
    switch (id) {
      case 'sea':
        label = host.tr('SEA', '海');
        break;
      case 'city':
        label = host.tr('CITY', '城市');
        break;
      case 'desert':
        label = host.tr('DESERT', '沙漠');
        break;
      default:
        label = host.tr('HILLS', '山丘');
    }
    return InkWell(
      key: ValueKey('bg-$id'),
      onTap: () {
        host._haptic('select');
        host._dispatch({'type': 'setBg', 'bg': id});
        setState(() {});
      },
      child: Container(
        width: 78,
        height: 76,
        decoration: BoxDecoration(
          color: pal.bg,
          border: Border.all(color: sel ? pal.accent : pal.line, width: 2),
        ),
        child: Column(children: [
          Expanded(
            child: ClipRect(
              child: SizedBox.expand(
                child: CustomPaint(painter: LandscapePainter(pal: pal, phase: 0.35, bg: id)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(label,
                style: TextStyle(fontFamily: 'Fusion', fontSize: 10, color: sel ? pal.accent : pal.text)),
          ),
        ]),
      ),
    );
  }

  Widget _row(_PixodoShellState host, Palette pal,
      {required String title,
      required String sub,
      required bool value,
      required ValueChanged<bool> onChanged,
      required Key swKey}) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
        ]),
      ),
      Switch(key: swKey, value: value, onChanged: onChanged),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final pal = host._pal;
    final dark = pal.bg.computeLuminance() < 0.5;
    return Scaffold(
      backgroundColor: pal.bg,
      appBar: AppBar(
        backgroundColor: pal.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: pal.text),
        title: Text(host.tr('SETTINGS', '设置'),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 20, letterSpacing: 2.5, color: pal.text)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: SizedBox(height: 2, width: double.infinity, child: ColoredBox(color: pal.edge)),
        ),
      ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: pal.bg,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          systemNavigationBarColor: pal.surface,
          systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        ),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: DotsPainter(pal.dots))),
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              host._label(pal, host.tr('THEME', '主题'), color: pal.accent),
              const SizedBox(height: 8),
              LayoutBuilder(builder: (ctx, c) {
                final colW = (c.maxWidth - 16) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in kPalettes) SizedBox(width: colW, child: _themeTile(host, pal, p)),
                  ],
                );
              }),
              const SizedBox(height: 18),
              host._label(pal, host.tr('BACKGROUND', '背景'), color: pal.accent),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final bg in const ['hills', 'sea', 'city', 'desert']) _bgTile(host, pal, bg),
              ]),
              const SizedBox(height: 18),
              host._label(pal, host.tr('SOUND', '声音'), color: pal.accent),
              const SizedBox(height: 8),
              host._panel(
                pal,
                Column(children: [
                  _row(host, pal,
                      title: host.tr('Sound effects', '音效'),
                      sub: host.tr('done chime · coin · calm bell', '完成、金币、静心提示音'),
                      value: host._sfxOn,
                      swKey: const ValueKey('sfxSwitch'),
                      onChanged: (v) {
                        host._setSfx(v);
                        setState(() {});
                      }),
                  Divider(height: 20, color: pal.line),
                  _row(host, pal,
                      title: host.tr('Haptic feedback', '触感反馈'),
                      sub: host.tr('a little buzz on complete / buy', '完成、购买时轻震一下'),
                      value: host._hapticsOn,
                      swKey: const ValueKey('hapticsSwitch'),
                      onChanged: (v) {
                        host._setHaptics(v);
                        setState(() {});
                      }),
                ]),
              ),
              const SizedBox(height: 18),
              host._label(pal, host.tr('BACKGROUND & REMINDERS', '后台与提醒'), color: pal.accent),
              const SizedBox(height: 8),
              host._panel(
                pal,
                _row(host, pal,
                    title: host.tr('Keep running in the background', '后台常驻'),
                    sub: host.tr(
                        'a low-priority notification keeps the reminder alarms armed, and restarts after a reboot',
                        '一条低优先级通知让提醒闹钟保持就绪，开机后自动恢复'),
                    value: host._keepAliveOn,
                    swKey: const ValueKey('keepAliveSwitch'),
                    onChanged: (v) {
                      host._setKeepAlive(v);
                      setState(() {});
                    }),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => _sysCall('exactAlarm'),
                  child: Text(host.tr('ALLOW EXACT ALARMS', '允许精准闹钟')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => _sysCall('batteryExempt'),
                  child: Text(host.tr('IGNORE BATTERY OPTIMISATION', '忽略电池优化')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => _sysCall('appSettings'),
                  child: Text(host.tr('APP SETTINGS (AUTOSTART)', '应用设置（自启动）')),
                ),
              ]),
              const SizedBox(height: 6),
              Text(
                  host.tr(
                      'exact alarms: ${host._bgStatus['exactAlarm'] == true ? 'allowed' : 'not allowed'} · battery optimisation: ${host._bgStatus['batteryExempt'] == true ? 'ignored' : 'on'}',
                      '精准闹钟：${host._bgStatus['exactAlarm'] == true ? '已允许' : '未允许'} · 电池优化：${host._bgStatus['batteryExempt'] == true ? '已忽略' : '开启'}'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
              const SizedBox(height: 18),
              host._label(pal, host.tr('LANGUAGE', '语言'), color: pal.accent),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: host._zh
                      ? OutlinedButton(
                          onPressed: () {
                            host._lang('en');
                            setState(() {});
                          },
                          child: const Text('English'))
                      : FilledButton(
                          onPressed: () {
                            host._lang('en');
                            setState(() {});
                          },
                          child: const Text('English')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: host._zh
                      ? FilledButton(
                          onPressed: () {
                            host._lang('zh');
                            setState(() {});
                          },
                          child: const Text('中文'))
                      : OutlinedButton(
                          onPressed: () {
                            host._lang('zh');
                            setState(() {});
                          },
                          child: const Text('中文')),
                ),
              ]),
              const SizedBox(height: 18),
              host._label(pal, host.tr('DATA', '数据'), color: pal.accent),
              const SizedBox(height: 4),
              Text(
                  host.tr(
                      'everything stays on this phone — no account, no server. To move to another device, copy the sync code here and paste it there (newer copy wins).',
                      '所有数据都在本机 — 无账号、无服务器。换设备时：在这里复制同步码，到另一台粘贴（较新的一份生效）。'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => host._syncCopy(),
                  child: Text(host.tr('COPY SYNC CODE', '复制同步码')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () async {
                    await host._syncPaste();
                    setState(() {});
                  },
                  child: Text(host.tr('PASTE SYNC CODE', '粘贴同步码')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => host._exportData(),
                  child: Text(host.tr('EXPORT', '导出')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () => host._importData(),
                  child: Text(host.tr('IMPORT', '导入')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () {
                    host._loadDemo();
                    setState(() {});
                  },
                  child: Text(host.tr('DEMO', '示例')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () {
                    host._resetData();
                    setState(() {});
                  },
                  child: Text(host.tr('RESET', '重置')),
                ),
              ]),
              const SizedBox(height: 18),
              host._label(pal, host.tr('CLOUD SYNC — WEBDAV', '云端同步 — WebDAV'), color: pal.accent),
              const SizedBox(height: 4),
              Text(
                  host.tr(
                      'One JSON file on a WebDAV server (坚果云 / Nextcloud / ownCloud) keeps all your devices in step. Newer copy wins; it also syncs when the app comes back to the foreground.',
                      '一个 WebDAV 服务器（坚果云 / Nextcloud / ownCloud）上的 JSON 文件让多台设备保持同步。较新的一份生效；App 回到前台时也会自动同步。'),
                  style: TextStyle(fontFamily: 'Fusion', fontSize: 11, color: pal.dim)),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('syncUrlField'),
                controller: _urlCtl,
                style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.text),
                decoration: InputDecoration(
                    hintText: 'https://dav.jianguoyun.com/dav/PIXODO/',
                    hintStyle: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('syncUserField'),
                    controller: _userCtl,
                    style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.text),
                    decoration: InputDecoration(
                        hintText: host.tr('user / email', '账号 / 邮箱'),
                        hintStyle: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('syncPassField'),
                    controller: _passCtl,
                    obscureText: true,
                    style: TextStyle(fontFamily: 'Fusion', fontSize: 13, color: pal.text),
                    decoration: InputDecoration(
                        hintText: host.tr('app password', '应用密码'),
                        hintStyle: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton(
                  key: const ValueKey('davSyncButton'),
                  onPressed: _syncing ? null : _runDavSync,
                  child: Text(_syncing ? host.tr('SYNCING…', '同步中…') : host.tr('SYNC NOW', '立即同步')),
                ),
                OutlinedButton(
                  style: host._tinyStyle(pal, outlined: true),
                  onPressed: () async {
                    await host._setSyncConfig(_urlCtl.text, _userCtl.text, _passCtl.text);
                    if (!mounted) return;
                    host._toast(host.tr('saved — auto-sync is on', '已保存 — 自动同步已开启'));
                  },
                  child: Text(host.tr('SAVE', '保存')),
                ),
              ]),
              const SizedBox(height: 18),
              host._label(pal, host.tr('STATS', '统计'), color: pal.accent),
              const SizedBox(height: 8),
              host._panel(
                pal,
                Row(children: [
                  _stat(pal, '${host._tasks().where((t) => t['done'] == true).length}', host.tr('done', '完成')),
                  _stat(pal, '${host._effortTotal()}', host.tr('effort', '努力格')),
                  _stat(pal, '${host._crops().length}', host.tr('crops', '作物')),
                  _stat(pal, '${(host._state['owned'] as List? ?? const []).length}', host.tr('things', '家具')),
                ]),
              ),
              const SizedBox(height: 18),
              host._label(pal, host.tr('ABOUT', '关于'), color: pal.accent),
              const SizedBox(height: 8),
              host._panel(
                pal,
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('PIXODO 2.2', style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
                  const SizedBox(height: 4),
                  Text(host.tr('A pixel todo built around the psychology of starting.',
                          '像素待办 · 基于「如何开始」的心理学。'),
                      style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: host._tinyStyle(pal, outlined: true),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => _WhyPage(host: host))),
                    child: Text(host.tr('WHY IT WORKS', '为什么有用')),
                  ),
                ]),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

class _WhyPage extends StatelessWidget {
  final _PixodoShellState host;
  const _WhyPage({required this.host});

  static const List<List<String>> _items = [
    [
      '2-minute start',
      '两分钟启动',
      'Procrastination is mood repair, not laziness. A start small enough to agree to lowers the cost of beginning.',
      '拖延是情绪回避，不是懒。小到能答应的开始，把启动成本降到最低。',
    ],
    [
      'One NOW, not forty',
      '一次只给一件事',
      "Motivation = Expectancy x Value / (Impulsiveness x Delay) — Steel's temporal motivation theory. Tiny steps raise Expectancy, a why-line raises Value, starting now cuts Delay, one task at a time cuts Impulsiveness.",
      '动机 = 期望 × 价值 / (冲动 × 延迟)（Steel 的时间动机理论）。小步骤提期望、why 提价值、现在就做降延迟、一次一件降冲动。',
    ],
    [
      'when / where',
      '何时 / 何地',
      'If-then plans (Gollwitzer) turn an intention into a cue: "after lunch, at my desk".',
      '执行意图（Gollwitzer）把打算绑到一个场景上：「午饭后，在书桌前」。',
    ],
    [
      'One next step in view',
      '眼前只有下一步',
      'Unfinished tasks stay on the mind (Zeigarnik effect). Keep one in sight, not the whole pile.',
      '没做完的事会一直挂在脑子里（蔡格尼克效应）。只把一条下一步留在眼前，而不是一整堆。',
    ],
    [
      'Effort counts',
      '努力也算数',
      'Reinforced effort generalises (learned industriousness). Two minutes is logged whether the task is finished or not.',
      '被认可的努力会泛化（习得勤奋）。两分钟也会记一格，完成与否都算。',
    ],
    [
      'No red marks',
      '不留红叉',
      'Self-forgiveness beats self-blame: carried tasks stay quiet, and LET GO costs nothing.',
      '自我宽恕比自责有用：拖了的任务安静地待着，LET GO 不扣任何东西。',
    ],
    [
      'Coins are a progress signal',
      '金币是进度信号',
      '1 finished task = 1 coin, 10 calm minutes = 1 coin. Small, fixed, effort-based — no lottery, no streak you can lose. Coins buy a room, not a rank.',
      '1 件完成 = 1 金币，静心 10 分钟 = 1 金币。小、固定、按努力给 —— 没有抽奖、没有断签。金币换的是房间，不是排名。',
    ],
    [
      'The room is the progress bar',
      '房间就是进度条',
      'It starts empty and fills with things you paid for with effort (progress principle). The shop shows how far the next thing is (goal gradient).',
      '房间一开始是空的，用努力一件件填满（进步原则）。商店会告诉你下一件还差多少（目标梯度）。',
    ],
    [
      'Calm is bundled with coins',
      '静心绑着金币',
      'A hard-to-start habit is tied to something you want (temptation bundling). Every 10 minutes a coin drops into the jar while you breathe.',
      '难开始的习惯绑上想要的东西（诱惑捆绑）。每坐满 10 分钟，一枚金币掉进罐子。',
    ],
    [
      'Spaced recall',
      '间隔回忆',
      'Retrieving an answer at widening intervals beats rereading. Say it before you peek.',
      '间隔越来越长地主动回忆，比反复看更有效。先自己答，再看答案。',
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final pal = host._pal;
    final zh = host._zh;
    return Scaffold(
      backgroundColor: pal.bg,
      appBar: AppBar(
        backgroundColor: pal.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: pal.text),
        title: Text(host.tr('WHY IT WORKS', '为什么有用'),
            style: TextStyle(fontFamily: 'Fusion', fontSize: 20, letterSpacing: 2.5, color: pal.text)),
      ),
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: DotsPainter(pal.dots))),
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            Text(host.tr('Small design choices, each backed by a bit of research.',
                    '每个小设计，背后都有一点研究依据。'),
                style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.dim)),
            const SizedBox(height: 10),
            for (var i = 0; i < _items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: host._panel(
                  pal,
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text('${(i + 1).toString().padLeft(2, '0')} ',
                          style: TextStyle(fontFamily: 'Fusion', fontSize: 12, color: pal.accent)),
                      Expanded(
                        child: Text(zh ? _items[i][1] : _items[i][0],
                            style: TextStyle(fontFamily: 'Fusion', fontSize: 15, color: pal.text)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(zh ? _items[i][3] : _items[i][2],
                        style: TextStyle(fontFamily: 'Fusion', fontSize: 12.5, color: pal.dim, height: 1.45)),
                  ]),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

