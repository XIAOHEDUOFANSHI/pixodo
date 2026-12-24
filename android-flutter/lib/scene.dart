import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'palettes.dart';

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// Paint a palette colour at partial alpha.
Color _a(Color c, double alpha) => c.withValues(alpha: alpha.clamp(0.0, 1.0));

/// Collects rectangles into one Path per colour, so a scene is a dozen
/// drawPath calls instead of hundreds of drawRect calls.
class _Ink {
  final Map<int, Path> _paths = <int, Path>{};
  final Map<int, Color> _colors = <int, Color>{};

  void rect(Color c, double x, double y, double w, double h) {
    if (w <= 0 || h <= 0 || c.a <= 0) return;
    final key = c.toARGB32();
    _paths
        .putIfAbsent(key, () {
          _colors[key] = c;
          return Path();
        })
        .addRect(Rect.fromLTWH(x.floorToDouble(), y.floorToDouble(), w, h));
  }

  /// A blocky disc (rows of rects with a round-ish outline).
  void disc(Offset center, double r, Color color, {double unit = 4}) {
    final n = math.max(1, (r / unit).floor());
    for (var dy = -n; dy <= n; dy++) {
      final t = (dy * dy) / ((n + 0.5) * (n + 0.5));
      final half = (math.sqrt(math.max(0.0, 1 - t)) * (n + 0.5)).floor();
      rect(color, center.dx + (-half - 0.5) * unit, center.dy + (dy - 0.5) * unit,
          (2 * half + 1) * unit, unit);
    }
  }

  void flush(Canvas canvas) {
    for (final e in _paths.entries) {
      canvas.drawPath(
          e.value,
          Paint()
            ..color = _colors[e.key]!
            ..isAntiAlias = false);
    }
  }
}

// ------------------------------------------------------------------ backgrounds

/// Animated pixel landscape behind the pages. [bg] picks the scene:
/// hills | sea | city | desert.
class LandscapePainter extends CustomPainter {
  final Palette pal;
  final double phase; // 0..1 loop
  final String bg;

  LandscapePainter({required this.pal, required this.phase, this.bg = 'hills'});

  void _stars(_Ink ink, Size s) {
    final w = s.width, h = s.height;
    final rnd = math.Random(11);
    // three fixed brightness levels so the stars batch into three paths
    final levels = [_a(pal.text, 0.10), _a(pal.text, 0.20), _a(pal.text, 0.34)];
    for (var i = 0; i < 34; i++) {
      final x = rnd.nextDouble() * w;
      final y = rnd.nextDouble() * h * 0.42;
      final base = rnd.nextDouble();
      final tw = 0.5 + 0.5 * math.sin(phase * 2 * math.pi * (1 + (i % 3)) + base * 6.3);
      final li = tw < 0.33 ? 0 : (tw < 0.66 ? 1 : 2);
      final sz = (i % 4 == 0) ? 3.0 : 2.0;
      ink.rect(levels[li], x, y, sz, sz);
    }
  }

  void _moon(_Ink ink, Size s) {
    final mx = s.width * 0.82, my = s.height * 0.105;
    ink.disc(Offset(mx, my), 16, _a(pal.hot, 0.85), unit: 3.2);
    ink.disc(Offset(mx + 7, my - 4), 13, pal.bg, unit: 3.2);
  }

  void _ridge(_Ink ink, Size size, double baseY, double amp, double freq, double phaseK,
      Color c, double step) {
    for (double x = 0; x < size.width; x += step) {
      final t = (x / size.width) * freq + phase * phaseK;
      final y = baseY -
          amp * (0.55 + 0.45 * math.sin(2 * math.pi * t)) -
          amp * 0.35 * (0.5 + 0.5 * math.sin(2 * math.pi * (t * 2 + 0.4)));
      final yy = y.floorToDouble();
      ink.rect(c, x, yy, step + 0.5, size.height - yy);
    }
  }

  void _pine(_Ink ink, double x, double baseY, double hgt, Color c) {
    ink.rect(c, x - 1.5, baseY - hgt * 0.22, 3, hgt * 0.22);
    const tiers = 3;
    final tierH = hgt * 0.26;
    for (var i = 0; i < tiers; i++) {
      final top = baseY - hgt + i * tierH * 0.95;
      final ww = 6.0 + i * 5.0;
      const rows = 3;
      for (var r = 0; r < rows; r++) {
        final len = ww * (r + 1) / rows;
        ink.rect(c, x - len / 2, top + r * tierH / rows, len, tierH / rows + 0.5);
      }
    }
  }

  void _hills(_Ink ink, Size s) {
    final w = s.width, h = s.height;
    _stars(ink, s);
    _moon(ink, s);

    // clouds drifting slowly
    for (var i = 0; i < 3; i++) {
      final cx = (((i * 0.33 + phase * (i + 1)) % 1.0) * (w + 220)) - 110;
      final cy = h * (0.13 + i * 0.085);
      final cw = 66.0 + i * 20;
      final col = _mix(pal.bg, pal.text, 0.10 + 0.04 * i);
      ink.rect(col, cx, cy + 6, cw, 8);
      ink.rect(col, cx + cw * 0.15, cy, cw * 0.42, 8);
      ink.rect(col, cx + cw * 0.52, cy - 4, cw * 0.28, 10);
    }

    // ridges, far to near
    _ridge(ink, s, h * 0.76, h * 0.15, 2.0, 1, _mix(pal.bg, pal.purple, 0.20), 10);
    _ridge(ink, s, h * 0.84, h * 0.11, 3.0, 1, _mix(pal.bg, pal.accent, 0.18), 8);
    _ridge(ink, s, h * 0.92, h * 0.07, 4.0, 1, _mix(pal.bg, pal.cyan, 0.14), 8);

    // pine silhouettes along the near ridge
    final rnd2 = math.Random(23);
    final treeColor = _mix(pal.bg, pal.green, 0.30);
    for (var i = 0; i < 22; i++) {
      final x = rnd2.nextDouble() * w;
      final hh = 14.0 + rnd2.nextDouble() * 26.0;
      _pine(ink, x, h * 0.955, hh, treeColor);
    }

    // a warm ground line
    ink.rect(_mix(pal.bg, pal.hot, 0.16), 0, h * 0.955, w, 3);

    // fireflies (three brightness levels)
    final ff = [_a(pal.hot, 0.25), _a(pal.hot, 0.45), _a(pal.hot, 0.65)];
    for (var i = 0; i < 8; i++) {
      final fx = (0.08 + 0.11 * i) * w + math.sin(phase * 2 * math.pi + i) * 10;
      final fy = h * 0.72 + 18 * math.sin(phase * 2 * math.pi * 2 + i * 1.7);
      final lvl = (0.5 + 0.5 * math.sin(phase * 2 * math.pi * 3 + i)) * 2.99;
      ink.rect(ff[lvl.toInt()], fx, fy, 2, 2);
    }
  }

  void _sea(_Ink ink, Size s) {
    final w = s.width, h = s.height;
    _stars(ink, s);
    _moon(ink, s);
    final horizon = h * 0.70;

    // water: two depth bands
    ink.rect(_mix(pal.bg, pal.cyan, 0.16), 0, horizon, w, h - horizon);
    ink.rect(_mix(pal.bg, pal.cyan, 0.22), 0, horizon + (h - horizon) * 0.45, w,
        (h - horizon) * 0.55 + 1);

    // moon reflection, broken into dashes that wobble
    final mx = w * 0.82;
    for (var k = 0; k < 8; k++) {
      final yy = horizon + 6 + k * ((h - horizon) / 9.5);
      final ww = (24 - k * 1.8) * (1 + 0.18 * math.sin(phase * 2 * math.pi * 2 + k * 1.1));
      ink.rect(_a(pal.hot, 0.30 - k * 0.026), mx - ww / 2 + math.sin(phase * 6.3 + k) * 3, yy,
          ww, 3);
    }

    // wave dashes, drifting at different speeds
    for (var k = 0; k < 6; k++) {
      final yy = horizon + 14 + k * ((h - horizon) / 7.6);
      final shift = (phase * (90 + k * 26)) % 48;
      for (var x = -48.0 + shift; x < w + 48; x += 48) {
        final len = 10.0 + ((k * 3 + ((x + 48) / 48).floor()) % 4) * 6;
        ink.rect(_a(pal.text, 0.05 + k * 0.012), x, yy, len, 2);
      }
    }

    // a small lantern boat on the horizon, rocking on the swell
    final bob = math.sin(phase * 2 * math.pi * 6) * 1.6;
    final bx = w * 0.20, by = horizon + bob;
    final hull = _a(pal.text, 0.30);
    ink.rect(hull, bx, by - 4, 36, 4);
    ink.rect(hull, bx + 6, by, 24, 4);
    ink.rect(_a(pal.text, 0.18), bx + 16, by - 30, 3, 26);
    ink.rect(_a(pal.text, 0.22), bx + 19, by - 27, 13, 17);
    final flick = math.sin(phase * 2 * math.pi * 22) > -0.3 ? 0.88 : 0.35;
    ink.rect(_a(pal.hot, flick), bx + 24, by - 12, 4, 4);
    // the lantern's reflection under the boat
    ink.rect(_a(pal.hot, 0.20 * flick), bx + 22 + math.sin(phase * 6.3) * 2, by + 5, 8, 2);

    // a second, smaller sail far off to the right
    final sx2 = w * 0.62 + math.sin(phase * 2 * math.pi * 2) * 3;
    final sy2 = horizon - 6 + math.sin(phase * 2 * math.pi * 5 + 1.3) * 1.2;
    ink.rect(_a(pal.text, 0.16), sx2, sy2, 14, 2);
    ink.rect(_a(pal.text, 0.18), sx2 + 5, sy2 - 9, 2, 9);
    ink.rect(_a(pal.text, 0.14), sx2 + 7, sy2 - 8, 6, 6);

    // a shooting star that crosses the sky once per loop
    final k = (phase * 1.0) % 1.0;
    if (k < 0.06) {
      final p = k / 0.06;
      final x0 = w * (0.14 + 0.42 * p), y0 = h * (0.08 + 0.12 * p);
      for (var i = 0; i < 6; i++) {
        ink.rect(_a(pal.text, 0.55 * (1 - i / 6) * (1 - p)),
            x0 - i * 4 * 1.3, y0 - i * 4 * 0.4, 4, 2);
      }
      ink.rect(_a(pal.text, 0.85 * (1 - p)), x0, y0, 3, 3);
    }
  }

  void _city(_Ink ink, Size s) {
    final w = s.width, h = s.height;
    _stars(ink, s);
    _moon(ink, s);
    final ground = h * 0.88;
    final rnd = math.Random(29);
    final litHot = _a(pal.hot, 0.70);
    final litCyan = _a(pal.cyan, 0.55);
    final bodyA = _mix(pal.bg, pal.purple, 0.14);
    final bodyB = _mix(pal.bg, pal.purple, 0.20);
    final bodyC = _mix(pal.bg, pal.accent, 0.15);
    final bodies = [bodyA, bodyB, bodyC];

    var x = -8.0;
    var i = 0;
    while (x < w) {
      final bw = 24.0 + rnd.nextInt(30);
      final bh = 46.0 + rnd.nextInt(math.max(10, (h * 0.42).round()));
      final y = ground - bh;
      final col = bodies[i % 3];
      ink.rect(col, x, y, bw, bh);
      // roof light strip
      ink.rect(_a(pal.text, 0.14), x, y, bw, 2);
      // windows — a few of them switch on / off over time
      for (var wy = y + 7; wy < ground - 10; wy += 11) {
        for (var wx = x + 5; wx < x + bw - 5; wx += 9) {
          final r = rnd.nextInt(100);
          final flick = math.sin(phase * 2 * math.pi * 5 + wx * 0.21 + wy * 0.13 + i * 0.7) > 0.55;
          if (r < 18) {
            ink.rect(flick ? _a(litHot, 0.30) : litHot, wx, wy, 4, 5);
          } else if (r < 34) {
            ink.rect(flick ? _a(litCyan, 0.25) : litCyan, wx, wy, 4, 5);
          } else if (r < 44) {
            ink.rect(flick ? _a(litHot, 0.45) : _a(pal.text, 0.05), wx, wy, 4, 5);
          } else if (r < 50) {
            ink.rect(_a(pal.text, 0.07), wx, wy, 4, 5);
          }
        }
      }
      // antenna with a blinking light on every third building
      if (i % 3 == 1) {
        ink.rect(col, x + bw / 2 - 1, y - 16, 2, 16);
        final blink = math.sin(phase * 2 * math.pi * 4 + i) > 0;
        ink.rect(blink ? _a(pal.red, 0.95) : _a(pal.red, 0.25), x + bw / 2 - 3, y - 20, 5, 5);
      }
      x += bw + 2;
      i++;
    }
    ink.rect(_mix(pal.bg, pal.purple, 0.24), 0, ground, w, h - ground + 1);
    // a road line
    ink.rect(_a(pal.text, 0.10), 0, ground + (h - ground) * 0.55, w, 2);

    // cars: two lanes of lights crossing the street at different speeds
    for (var lane = 0; lane < 2; lane++) {
      final yy = ground + (h - ground) * (lane == 0 ? 0.30 : 0.72);
      for (var c = 0; c < 3; c++) {
        final speed = lane == 0 ? 0.35 + c * 0.08 : -(0.42 + c * 0.07);
        var fx = ((phase * speed * 4 + c * 0.37 + lane * 0.21) % 1.0);
        if (fx < 0) fx += 1.0;
        final x = fx * (w + 120) - 60;
        final body = _mix(pal.bg, pal.text, 0.22);
        ink.rect(body, x, yy - 7, 26, 7);
        ink.rect(body, x + 6, yy - 11, 14, 4);
        if (lane == 0) {
          ink.rect(_a(pal.hot, 0.95), x + 24, yy - 5, 4, 3); // headlight
        } else {
          ink.rect(_a(pal.red, 0.90), x, yy - 5, 3, 3); // tail light
        }
      }
    }

    // a small drone blinking across the sky
    final dx = (((phase * 1.0) % 1.0) * (w + 60)) - 30;
    final dy = h * 0.22 + math.sin(phase * 2 * math.pi * 5) * 8;
    ink.rect(_a(pal.text, 0.35), dx, dy, 4, 2);
    ink.rect(math.sin(phase * 2 * math.pi * 18) > 0 ? _a(pal.red, 0.95) : _a(pal.red, 0.15),
        dx + 1, dy - 2, 2, 2);
  }

  void _cactus(_Ink ink, double x, double baseY, double hh, Color c) {
    final tw = math.max(3.0, hh * 0.15);
    ink.rect(c, x - tw / 2, baseY - hh, tw, hh);
    final armH = tw * 0.72;
    final armLen = tw * 1.7;
    // left arm
    ink.rect(c, x - tw / 2 - armLen, baseY - hh * 0.60, armLen, tw * 0.6);
    ink.rect(c, x - tw / 2 - armLen, baseY - hh * 0.60 - armH, tw * 0.6, armH + tw * 0.5);
    // right arm
    ink.rect(c, x + tw / 2, baseY - hh * 0.48, armLen * 0.9, tw * 0.6);
    ink.rect(c, x + tw / 2 + armLen * 0.9 - tw * 0.6, baseY - hh * 0.48 - armH, tw * 0.6,
        armH + tw * 0.5);
  }

  void _desert(_Ink ink, Size s) {
    final w = s.width, h = s.height;
    _stars(ink, s);

    // a big low sun
    final sx = w * 0.78, sy = h * 0.14;
    ink.disc(Offset(sx, sy), 34, _a(pal.hot, 0.28), unit: 4);
    ink.disc(Offset(sx, sy), 24, _a(pal.hot, 0.80), unit: 4);
    ink.disc(Offset(sx - 5, sy - 5), 12, _a(pal.hot, 0.95), unit: 4);

    // dunes
    _ridge(ink, s, h * 0.78, h * 0.10, 1.6, 1, _mix(pal.bg, pal.hot, 0.14), 10);
    _ridge(ink, s, h * 0.86, h * 0.08, 2.4, 1, _mix(pal.bg, pal.hot, 0.24), 9);
    _ridge(ink, s, h * 0.94, h * 0.05, 3.0, 1, _mix(pal.bg, pal.hot, 0.34), 9);

    // cacti on the near dune
    final cc = _mix(pal.bg, pal.green, 0.34);
    _cactus(ink, w * 0.20, h * 0.965, 40, cc);
    _cactus(ink, w * 0.68, h * 0.975, 26, cc);
    _cactus(ink, w * 0.86, h * 0.955, 18, _mix(pal.bg, pal.green, 0.22));

    // a few drifting dust motes
    for (var i = 0; i < 5; i++) {
      final x = ((0.15 * i + phase * (0.3 + 0.1 * i)) % 1.0) * w;
      final y = h * (0.68 + 0.05 * i) + 6 * math.sin(phase * 6.3 + i);
      ink.rect(_a(pal.hot, 0.22), x, y, 2, 2);
    }

    // a tumbleweed rolling across the near dune
    final tk = (phase * 1.0) % 1.0;
    final tx = tk * (w + 60) - 30;
    final ty = h * 0.930 + math.sin(tk * math.pi * 6) * 3;
    final twc = _mix(pal.bg, pal.hot, 0.42);
    final spin = (tk * 30) % 8;
    for (var i = 0; i < 5; i++) {
      final dx = ((i * 3 + spin) % 9) - 4;
      ink.rect(twc, tx + dx, ty - 4 + (i % 3) * 3, 3, 3);
    }
    ink.rect(twc, tx - 5, ty - 2, 11, 2);

    // a camel caravan walking along the far dune, swaying with each step
    final cw = _mix(pal.bg, pal.hot, 0.30);
    for (var c = 0; c < 2; c++) {
      final cx = w * (0.30 + c * 0.16) + math.sin(phase * 2 * math.pi * 2) * 14 + c * 6;
      final cy = h * 0.865;
      final step = math.sin(phase * 2 * math.pi * 16 + c) * 1.5;
      ink.rect(cw, cx, cy - 12, 22, 7); // body
      ink.rect(cw, cx + 5, cy - 20, 8, 8); // hump
      ink.rect(cw, cx + 19, cy - 18, 5, 9); // neck/head
      ink.rect(cw, cx + 2 + step, cy - 5, 3, 6); // legs
      ink.rect(cw, cx + 9 - step, cy - 5, 3, 6);
      ink.rect(cw, cx + 15 + step, cy - 5, 3, 6);
    }

    // the big low sun pulsing a little
    // (already drawn above; add a pulsing glow ring here)
    ink.disc(Offset(w * 0.78, h * 0.14), 40 + 4 * math.sin(phase * 2 * math.pi * 3),
        _a(pal.hot, 0.10), unit: 4);

    // a dust devil spinning in the middle distance
    final ddx = w * 0.47 + math.sin(phase * 2 * math.pi * 2) * 20;
    for (var i = 0; i < 6; i++) {
      final yy = h * 0.84 - i * 9;
      final kk = (8 - i).toDouble();
      final ox = math.sin(phase * 2 * math.pi * 10 + i * 1.1) * (i + 1) * 1.6;
      ink.rect(_a(pal.hot, 0.16), ddx + ox - kk / 2, yy, kk, 3);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = _Ink();
    switch (bg) {
      case 'sea':
        _sea(ink, size);
        break;
      case 'city':
        _city(ink, size);
        break;
      case 'desert':
        _desert(ink, size);
        break;
      default:
        _hills(ink, size);
    }
    ink.flush(canvas);
  }

  @override
  bool shouldRepaint(covariant LandscapePainter old) =>
      old.phase != phase || old.pal.id != pal.id || old.bg != bg;
}

// ------------------------------------------------------------------ coins & jar

const Color kCoinGold = Color(0xFFE0AF68);
const Color kCoinRim = Color(0xFFB98A2E);
const Color kCoinLight = Color(0xFFF5D28A);
const Color kCoinHole = Color(0xFF9C7526);

/// A square pixel coin: dark rim, gold field, a shiny corner and a square hole.
/// [spin] squashes it horizontally so it reads as turning while it falls.
void paintSquareCoin(Canvas canvas, Offset c, double size, double spin, double alpha,
    {bool dim = false, int tone = 0}) {
  final sx = math.cos(spin);
  final k = sx.abs() < 0.20 ? (sx < 0 ? -0.20 : 0.20) : sx;
  final u = size / 5;
  var gold = dim ? _mix(kCoinGold, kCoinRim, 0.35) : kCoinGold;
  var light = dim ? _mix(kCoinLight, kCoinGold, 0.5) : kCoinLight;
  if (tone > 0) {
    gold = _mix(gold, kCoinLight, 0.18);
    light = _mix(light, Colors.white, 0.10);
  } else if (tone < 0) {
    gold = _mix(gold, kCoinRim, 0.22);
    light = _mix(light, kCoinGold, 0.35);
  }

  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.scale(k, 1.0);
  Paint p(Color col) => Paint()
    ..color = col.withValues(alpha: alpha)
    ..isAntiAlias = false;
  canvas.drawRect(Rect.fromLTWH(-2.5 * u, -2.5 * u, 5 * u, 5 * u), p(kCoinRim));
  canvas.drawRect(Rect.fromLTWH(-1.5 * u, -1.5 * u, 3 * u, 3 * u), p(gold));
  canvas.drawRect(Rect.fromLTWH(-0.5 * u, -0.5 * u, u, u), p(kCoinHole));
  canvas.drawRect(Rect.fromLTWH(-1.5 * u, -1.5 * u, u, u), p(light));
  canvas.drawRect(Rect.fromLTWH(0.5 * u, 0.5 * u, u, u), p(kCoinHole));
  canvas.restore();
}

/// Square glass jar with square coins heaped inside it.
/// [coins] is how many coins are in the heap; when [dropT] is in 0..1 a
/// coin spins its way down to the top of the heap.
class JarPainter extends CustomPainter {
  final Palette pal;
  final int coins;
  final double dropT;

  JarPainter({required this.pal, required this.coins, this.dropT = 1});

  // The jar is laid out on a 32 x 40 block grid (canvas aspect 0.8 = 32/40).
  static const int _gridW = 32;
  static const double _coinSize = 4.2; // in grid units

  /// Row sizes of the heap template, bottom row first. 35 coins fit in the jar.
  static const List<int> _rowCaps = [6, 5, 5, 4, 4, 3, 3, 2, 2, 1];
  static const int capacity = 35;

  static double _h(int i) {
    var x = (i + 1) * 1103515245 + 12345;
    x = (x ^ (x >> 15)) * 2246822519;
    x = x ^ (x >> 13);
    return (x & 0xFFFF) / 65535.0;
  }

  /// The heap template: a *fixed* mound of coin slots on the 32 x 40 grid.
  /// Coin i always lands in slot i, so adding a coin never moves the ones already there.
  /// Every row sits in the gaps of the row below (fixed step, centred rows) -> one mound.
  static final List<List<double>> _heap = () {
    const innerL = 3.6, innerR = 28.4, bottom = 37.4, cs = _coinSize;
    const step = (innerR - innerL - cs) / 5; // the 6-coin bottom row
    final center = (innerL + innerR) / 2;
    final out = <List<double>>[];
    var idx = 0;
    for (var row = 0; row < _rowCaps.length; row++) {
      final cap = _rowCaps[row];
      final span = (cap - 1) * step;
      for (var k = 0; k < cap; k++) {
        final x0 = center - span / 2 + k * step;
        final jx = (_h(idx * 31 + 11) - 0.5) * step * 0.16;
        final jy = (_h(idx * 17 + 3) - 0.5) * cs * 0.18;
        final y0 = bottom - cs / 2 - row * cs * 0.74 + jy;
        out.add([x0 + jx, y0]);
        idx++;
      }
    }
    return out;
  }();

  /// Heap positions in grid units for the first [n] coins (bottom of the mound first).
  static List<List<double>> heapUnits(int n) => _heap.sublist(0, math.min(n, _heap.length));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final u = w / _gridW;
    final ink = _Ink();

    final frame = _a(_mix(pal.text, pal.cyan, 0.30), 0.90);
    final lidCol = _mix(pal.text, pal.cyan, 0.42);
    final glass = _mix(pal.bg, pal.cyan, 0.07);
    final shine = _a(pal.text, 0.16);
    final shine2 = _a(pal.text, 0.09);

    // ---- the square jar ----
    // glass interior
    ink.rect(glass, 3 * u, 5 * u, 26 * u, 33 * u);
    // frame: left / right / bottom edges (1 unit thick) + top rim
    ink.rect(frame, 2 * u, 4 * u, u, 35 * u);
    ink.rect(frame, 29 * u, 4 * u, u, 35 * u);
    ink.rect(frame, 2 * u, 38 * u, 28 * u, u);
    ink.rect(frame, 2 * u, 4 * u, 28 * u, u);
    // lid: a slab on top, slightly narrower than the body, with a highlight
    ink.rect(lidCol, 5 * u, 1 * u, 22 * u, 3 * u);
    ink.rect(_a(pal.text, 0.60), 7 * u, 1 * u, 6 * u, u);
    ink.rect(_a(pal.bg, 0.35), 5 * u, 3 * u, 22 * u, u);
    // glass shine stripes
    ink.rect(shine, 4 * u, 8 * u, u, 15 * u);
    ink.rect(shine2, 5.2 * u, 6.5 * u, 0.8 * u, 5 * u);
    ink.rect(shine, 26 * u, 28 * u, 0.8 * u, 6 * u);
    // a little level scale on the left inside edge
    for (var i = 0; i < 4; i++) {
      ink.rect(_a(pal.text, 0.14), 3.4 * u, (34 - i * 8) * u, 1.4 * u, 2);
    }

    ink.flush(canvas);

    // ---- the coin heap ----
    final pts = heapUnits(coins);
    final cs = _coinSize * u;
    for (var i = 0; i < pts.length; i++) {
      // a little per-slot variety so the heap reads as many separate coins
      final v = i % 4;
      paintSquareCoin(canvas, Offset(pts[i][0] * u, pts[i][1] * u), cs, 0, 1.0,
          dim: v == 1, tone: v == 2 ? 1 : (v == 3 ? -1 : 0));
    }

    // ---- the falling, spinning coin ----
    if (dropT >= 0 && dropT < 1) {
      final t = dropT;
      final target = heapUnits(coins + 1);
      final ty = target.isNotEmpty ? target.last[1] * u : 30 * u;
      final tx = target.isNotEmpty ? target.last[0] * u : 16 * u;
      final startY = 0.6 * u;
      final e = t * t; // accelerates as it falls
      final cx = tx + math.sin(t * math.pi) * 1.6 * u;
      final cy = startY + (ty - startY) * e;
      paintSquareCoin(canvas, Offset(cx, cy), cs, t * math.pi * 9, 1.0);
    }
  }

  @override
  bool shouldRepaint(covariant JarPainter old) =>
      old.coins != coins || old.dropT != dropT || old.pal.id != pal.id;
}

// ------------------------------------------------------------------ farm

/// The farm field: a 4 x 3 grid of plots, each with a pixel crop.
/// Crops come from the Rust state (`crops`): {minutes, dead}.
class FarmPainter extends CustomPainter {
  final Palette pal;
  final List<Map<String, dynamic>> crops;
  final int plots;
  /// Growth 0..1 of the crop currently being grown (null = none).
  final double? growing;
  final int growingMinutes;

  FarmPainter({
    required this.pal,
    required this.crops,
    this.plots = 12,
    this.growing,
    this.growingMinutes = 25,
  });

  static const int _cols = 4;

  void _crop(Canvas canvas, Size tile, Offset origin, int minutes, double growth, bool dead) {
    final cx = origin.dx + tile.width / 2;
    final baseY = origin.dy + tile.height * 0.80;
    final k = (0.35 + 0.65 * growth.clamp(0.0, 1.0));
    final size = tile.height * 0.66 * k;

    final green = dead ? _mix(pal.dim, pal.bg, 0.30) : pal.green;
    final greenHi = dead ? _mix(pal.dim, pal.text, 0.25) : _mix(pal.green, pal.text, 0.35);
    final gold = dead ? _mix(pal.dim, pal.bg, 0.30) : _mix(pal.hot, pal.text, 0.18);
    final orange = dead ? _mix(pal.dim, pal.bg, 0.30) : Color.lerp(pal.hot, const Color(0xFFFF7A3D), 0.4)!;

    Paint p(Color c) => Paint()
      ..color = c
      ..isAntiAlias = false;

    if (dead) {
      // a short grey stub, bent over
      canvas.drawRect(Rect.fromLTWH(cx - size * 0.04, baseY - size * 0.30, size * 0.08, size * 0.30),
          p(green));
      canvas.drawRect(Rect.fromLTWH(cx + size * 0.02, baseY - size * 0.30, size * 0.22, size * 0.06),
          p(green));
      return;
    }

    // stem
    canvas.drawRect(Rect.fromLTWH(cx - size * 0.035, baseY - size * 0.55, size * 0.07, size * 0.55),
        p(green));

    if (minutes >= 60) {
      // sunflower
      final r = size * 0.30;
      _disc(canvas, Offset(cx, baseY - size * 0.62), r, p(gold));
      _disc(canvas, Offset(cx, baseY - size * 0.62), r * 0.45, p(_mix(pal.bg, pal.hot, 0.30)));
      // two leaves
      canvas.drawRect(
          Rect.fromLTWH(cx - size * 0.30, baseY - size * 0.36, size * 0.20, size * 0.09), p(green));
      canvas.drawRect(
          Rect.fromLTWH(cx + size * 0.10, baseY - size * 0.44, size * 0.22, size * 0.09), p(green));
    } else if (minutes >= 45) {
      // carrot: an orange wedge with green tops
      for (var i = 0; i < 5; i++) {
        final ww = size * (0.30 - i * 0.05);
        canvas.drawRect(
            Rect.fromLTWH(cx - ww / 2, baseY - size * 0.42 + i * size * 0.085, ww, size * 0.09),
            p(orange));
      }
      for (var i = -1; i <= 1; i++) {
        canvas.drawRect(
            Rect.fromLTWH(cx + i * size * 0.11 - size * 0.02, baseY - size * 0.55, size * 0.05,
                size * 0.14),
            p(i == 0 ? greenHi : green));
      }
    } else if (minutes >= 25) {
      // wheat: golden grains up the stalk
      for (var i = 0; i < 5; i++) {
        final yy = baseY - size * 0.30 - i * size * 0.09;
        final side = i.isEven ? -1 : 1;
        canvas.drawRect(Rect.fromLTWH(cx + side * size * 0.04 - size * 0.04, yy, size * 0.09, size * 0.08),
            p(gold));
        canvas.drawRect(
            Rect.fromLTWH(cx + side * size * 0.04 + size * 0.09 - size * 0.04, yy, size * 0.09, size * 0.08),
            p(gold));
      }
      canvas.drawRect(Rect.fromLTWH(cx - size * 0.02, baseY - size * 0.80, size * 0.04, size * 0.10),
          p(gold));
    } else {
      // sprout: two round leaves
      _disc(canvas, Offset(cx - size * 0.14, baseY - size * 0.54), size * 0.15, p(green));
      _disc(canvas, Offset(cx + size * 0.14, baseY - size * 0.54), size * 0.15, p(green));
      _disc(canvas, Offset(cx - size * 0.14, baseY - size * 0.58), size * 0.07, p(greenHi));
    }
  }

  static void _disc(Canvas canvas, Offset c, double r, Paint p) {
    const n = 3;
    final unit = r / n;
    for (var dy = -n; dy <= n; dy++) {
      final t = (dy * dy) / ((n + 0.5) * (n + 0.5));
      final half = (math.sqrt(math.max(0.0, 1 - t)) * (n + 0.5)).floor();
      canvas.drawRect(
          Rect.fromLTWH(c.dx + (-half - 0.5) * unit, c.dy + (dy - 0.5) * unit,
              (2 * half + 1) * unit, unit),
          p);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rows = (plots / _cols).ceil();
    final gap = w * 0.018;
    final tw = (w - gap * (_cols + 1)) / _cols;
    final th = (h - gap * (rows + 1)) / rows;
    final soil = _mix(pal.bg, pal.hot, 0.22);
    final soilAlt = _mix(pal.bg, pal.hot, 0.17);
    final soilTop = _mix(pal.bg, pal.hot, 0.32);

    for (var i = 0; i < plots; i++) {
      final r = i ~/ _cols, c = i % _cols;
      final x = gap + c * (tw + gap);
      final y = gap + r * (th + gap);
      // plot tile
      canvas.drawRect(Rect.fromLTWH(x, y, tw, th), Paint()..color = (r + c).isEven ? soil : soilAlt);
      canvas.drawRect(Rect.fromLTWH(x, y, tw, 2), Paint()..color = soilTop);
      canvas.drawRect(
          Rect.fromLTWH(x, y, tw, th),
          Paint()
            ..color = _a(pal.edge, 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..isAntiAlias = false);

      final origin = Offset(x, y);
      final tile = Size(tw, th);
      if (i < crops.length) {
        final cr = crops[i];
        _crop(canvas, tile, origin, (cr['minutes'] as num?)?.toInt() ?? 0, 1.0, cr['dead'] == true);
      } else if (growing != null && i == crops.length) {
        _crop(canvas, tile, origin, growingMinutes, growing!, false);
      } else {
        // seeded soil marks on an empty plot
        final pt = Paint()..color = _a(pal.bg, 0.30);
        canvas.drawRect(Rect.fromLTWH(x + tw * 0.30, y + th * 0.52, 3, 3), pt);
        canvas.drawRect(Rect.fromLTWH(x + tw * 0.62, y + th * 0.64, 3, 3), pt);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FarmPainter old) =>
      old.growing != growing ||
      old.growingMinutes != growingMinutes ||
      old.plots != plots ||
      old.pal.id != pal.id ||
      old.crops.length != crops.length ||
      old.cropsHash != cropsHash;

  int get cropsHash => crops.fold<int>(
      0, (a, c) => a * 31 + ((c['minutes'] as num?)?.toInt() ?? 0) + (c['dead'] == true ? 7 : 0));
}