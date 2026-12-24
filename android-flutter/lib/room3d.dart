import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show Vertices, VertexMode;
import 'dart:ui' show PointMode;
import 'package:flutter/material.dart';

import 'palettes.dart';

/// A voxel box. The room model comes from the Rust core (`pixodo_catalog`).
class VoxBox {
  final double x0, y0, z0, x1, y1, z1;
  final Color color;
  const VoxBox(this.x0, this.y0, this.z0, this.x1, this.y1, this.z1, this.color);

  factory VoxBox.fromJson(Map<String, dynamic> m) => VoxBox(
        (m['x0'] as num).toDouble(),
        (m['y0'] as num).toDouble(),
        (m['z0'] as num).toDouble(),
        (m['x1'] as num).toDouble(),
        (m['y1'] as num).toDouble(),
        (m['z1'] as num).toDouble(),
        _hex(m['c'] as String? ?? '#888888'),
      );

  double get sortKey => x0 + x1 + z0 + z1;

  /// Same box, recoloured to furniture colourway [tint] (0 = keep).
  VoxBox withTint(int tint) => tint <= 0 ? this : VoxBox(x0, y0, z0, x1, y1, z1, tintColor(color, tint));
}

Color _hex(String h) {
  h = h.replaceFirst('#', '');
  return Color(int.parse('FF$h', radix: 16));
}

Color shade(Color c, double f) => Color.fromARGB(
      255,
      (c.r * 255 * f).round().clamp(0, 255),
      (c.g * 255 * f).round().clamp(0, 255),
      (c.b * 255 * f).round().clamp(0, 255),
    );

class _Cam {
  final double ca, sa, cp, sp;
  double s = 1, cx = 0, cy = 0;
  _Cam(double yawDeg, double pitchDeg)
      : ca = math.cos(yawDeg * math.pi / 180),
        sa = math.sin(yawDeg * math.pi / 180),
        cp = math.cos(pitchDeg * math.pi / 180),
        sp = math.sin(pitchDeg * math.pi / 180);

  List<double> flat(double x, double y, double z) =>
      [x * ca - z * sa, (x * sa + z * ca) * sp - y * cp];

  Offset pt(double x, double y, double z) {
    final f = flat(x, y, z);
    return Offset(cx + f[0] * s, cy + f[1] * s);
  }

  void fit(List<List<double>> pts, Size size, double pad) {
    double minx = 1e9, maxx = -1e9, miny = 1e9, maxy = -1e9;
    for (final p in pts) {
      final f = flat(p[0], p[1], p[2]);
      minx = math.min(minx, f[0]);
      maxx = math.max(maxx, f[0]);
      miny = math.min(miny, f[1]);
      maxy = math.max(maxy, f[1]);
    }
    final sx = (size.width - pad * 2) / math.max(0.001, maxx - minx);
    final sy = (size.height - pad * 2) / math.max(0.001, maxy - miny);
    s = math.min(sx, sy);
    cx = size.width / 2 - (minx + maxx) / 2 * s;
    cy = size.height / 2 - (miny + maxy) / 2 * s;
  }
}

void _poly(Canvas canvas, _Cam cam, List<List<double>> pts, Color color) {
  final p = Path()..moveTo(cam.pt(pts[0][0], pts[0][1], pts[0][2]).dx, cam.pt(pts[0][0], pts[0][1], pts[0][2]).dy);
  for (var i = 1; i < pts.length; i++) {
    final o = cam.pt(pts[i][0], pts[i][1], pts[i][2]);
    p.lineTo(o.dx, o.dy);
  }
  p.close();
  canvas.drawPath(p, Paint()..color = color..isAntiAlias = false);
  canvas.drawPath(
    p,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..isAntiAlias = false,
  );
}

int _boxCmp(VoxBox a, VoxBox b) {
  final k = a.sortKey.compareTo(b.sortKey);
  return k != 0 ? k : a.y1.compareTo(b.y1);
}

/// Batched box drawing: every face of every box becomes two triangles in one
/// drawVertices call (vertex colours -> flat-shaded quad). ~5x faster than
/// drawing 2 paths per face.
void _drawBoxesFast(Canvas canvas, _Cam cam, List<VoxBox> boxes) {
  // sort: flat floor decals first, then far -> near; ties by height
  final flat = <VoxBox>[];
  final solid = <VoxBox>[];
  for (final b in boxes) {
    (b.y1 <= 0.25 ? flat : solid).add(b);
  }
  flat.sort(_boxCmp);
  solid.sort(_boxCmp);

  final pos = <Offset>[];
  final col = <Color>[];
  void edge(VoxBox b) {
    // +z face, +x face, top face
    final z0 = cam.pt(b.x0, b.y0, b.z1), z1 = cam.pt(b.x1, b.y0, b.z1);
    final z2 = cam.pt(b.x1, b.y1, b.z1), z3 = cam.pt(b.x0, b.y1, b.z1);
    final c1 = shade(b.color, 0.84);
    pos..add(z0)..add(z1)..add(z2)..add(z0)..add(z2)..add(z3);
    col..add(c1)..add(c1)..add(c1)..add(c1)..add(c1)..add(c1);

    final x1 = cam.pt(b.x1, b.y0, b.z0), x2 = cam.pt(b.x1, b.y1, b.z0);
    final x3 = cam.pt(b.x1, b.y1, b.z1), x4 = cam.pt(b.x1, b.y0, b.z1);
    final c2 = shade(b.color, 0.62);
    pos..add(x1)..add(x2)..add(x3)..add(x1)..add(x3)..add(x4);
    col..add(c2)..add(c2)..add(c2)..add(c2)..add(c2)..add(c2);

    final t0 = cam.pt(b.x0, b.y1, b.z0), t1 = cam.pt(b.x1, b.y1, b.z0);
    final t2 = cam.pt(b.x1, b.y1, b.z1), t3 = cam.pt(b.x0, b.y1, b.z1);
    pos..add(t0)..add(t1)..add(t2)..add(t0)..add(t2)..add(t3);
    col..add(b.color)..add(b.color)..add(b.color)..add(b.color)..add(b.color)..add(b.color);
  }

  for (final b in flat) {
    edge(b);
  }
  for (final b in solid) {
    edge(b);
  }
  if (pos.isEmpty) return;
  final verts = ui.Vertices(ui.VertexMode.triangles, pos, colors: col);
  canvas.drawVertices(verts, BlendMode.srcOver, Paint()..color = const Color(0xFFFFFFFF));
}

/// The whole room: two back walls, tiled floor, skirting and the owned furniture.
class RoomPainter extends CustomPainter {
  final Palette pal;
  final List<VoxBox> owned;

  /// Boxes of a just-bought item: they drop from above and bounce into place.
  final List<VoxBox> anim;
  final double animT; // 0..1
  final double w, d, h, yaw, pitch;

  RoomPainter({
    required this.pal,
    required this.owned,
    required this.w,
    required this.d,
    required this.h,
    required this.yaw,
    this.pitch = 31,
    this.anim = const [],
    this.animT = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cam = _Cam(yaw, pitch);
    cam.fit([
      [0, 0, 0], [w, 0, 0], [0, 0, d], [w, 0, d],
      [0, h, 0], [w, h, 0], [0, h, d], [w, h, d],
    ], size, 6);

    // back walls, inner faces
    _poly(canvas, cam, [[0, 0, 0], [w, 0, 0], [w, h, 0], [0, h, 0]], shade(pal.roomWall, 1.0));
    _poly(canvas, cam, [[0, 0, 0], [0, 0, d], [0, h, d], [0, h, 0]], shade(pal.roomWall2, 0.82));

    // rim light along the top edges
    final paint = Paint()
      ..isAntiAlias = false
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(cam.pt(0, h, 0), cam.pt(w, h, 0), paint..color = shade(pal.roomWall, 1.55));
    canvas.drawLine(cam.pt(0, h, 0), cam.pt(0, h, d), paint..color = shade(pal.roomWall2, 1.25));

    // wallpaper dots — one path per wall (was one drawRect per dot)
    final dotPathA = Path();
    for (double wy = 0.7; wy < h; wy += 0.85) {
      for (double wx = 0.5; wx < w; wx += 0.85) {
        final o = cam.pt(wx, wy, 0);
        dotPathA.addRect(Rect.fromLTWH(o.dx.floorToDouble(), o.dy.floorToDouble(), 1, 1));
      }
    }
    canvas.drawPath(dotPathA, Paint()..color = shade(pal.roomWall, 1.22)..isAntiAlias = false);
    final dotPathB = Path();
    for (double wy = 0.7; wy < h; wy += 0.85) {
      for (double wz = 0.5; wz < d; wz += 0.85) {
        final o = cam.pt(0, wy, wz);
        dotPathB.addRect(Rect.fromLTWH(o.dx.floorToDouble(), o.dy.floorToDouble(), 1, 1));
      }
    }
    canvas.drawPath(dotPathB, Paint()..color = shade(pal.roomWall2, 0.95)..isAntiAlias = false);

    // floor tiles (checker) — two batched paths instead of 144 stroked quads
    final floorA = Path();
    final floorB = Path();
    for (var i = 0; i < w; i++) {
      for (var j = 0; j < d; j++) {
        final p0 = cam.pt(i.toDouble(), 0, j.toDouble());
        final p1 = cam.pt(i + 1.0, 0, j.toDouble());
        final p2 = cam.pt(i + 1.0, 0, j + 1.0);
        final p3 = cam.pt(i.toDouble(), 0, j + 1.0);
        ((i + j) % 2 == 0 ? floorA : floorB)
          ..moveTo(p0.dx, p0.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p3.dx, p3.dy)
          ..close();
      }
    }
    canvas.drawPath(floorA, Paint()..color = pal.roomFloor..isAntiAlias = false);
    canvas.drawPath(floorB, Paint()..color = pal.roomFloor2..isAntiAlias = false);

    // skirting + furniture, sorted far -> near
    final shell = [
      VoxBox(0, 0, 0, w, 0.28, 0.22, pal.roomWall),
      VoxBox(0, 0, 0, 0.22, 0.28, d, pal.roomWall2),
    ];
    _drawBoxesFast(canvas, cam, [...shell, ...owned]);

    // a newly bought item drops from above, bounces once or twice, and flashes
    if (anim.isNotEmpty && animT > 0 && animT < 1) {
      final e = _bounceOut(animT);
      final dy = -(1 - e) * size.height * 0.55;
      canvas.save();
      canvas.translate(0, dy);
      _drawBoxesFast(canvas, cam, anim);
      canvas.restore();

      // accent outline around the landing zone, fading out
      double x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
      for (final b in anim) {
        for (final c in [
          [b.x0, b.y0, b.z0], [b.x0, b.y0, b.z1], [b.x1, b.y0, b.z0], [b.x1, b.y0, b.z1],
          [b.x0, b.y1, b.z0], [b.x0, b.y1, b.z1], [b.x1, b.y1, b.z0], [b.x1, b.y1, b.z1],
        ]) {
          final o = cam.pt(c[0], c[1], c[2]);
          x0 = math.min(x0, o.dx); x1 = math.max(x1, o.dx);
          y0 = math.min(y0, o.dy); y1 = math.max(y1, o.dy);
        }
      }
      final r = Rect.fromLTRB(x0 - 3, y0 - 3 + dy, x1 + 3, y1 + 3 + dy);
      final flash = (1 - animT).clamp(0.0, 1.0);
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..isAntiAlias = false
          ..color = pal.accent.withValues(alpha: 0.9 * flash),
      );
    }
  }

  @override
  bool shouldRepaint(covariant RoomPainter old) =>
      old.yaw != yaw ||
      old.pal.id != pal.id ||
      old.owned.length != owned.length ||
      old.owned != owned ||
      old.animT != animT ||
      old.anim.length != anim.length;
}

double _bounceOut(double t) {
  const n1 = 7.5625, d1 = 2.75;
  if (t < 1 / d1) return n1 * t * t;
  if (t < 2 / d1) {
    t -= 1.5 / d1;
    return n1 * t * t + 0.75;
  }
  if (t < 2.5 / d1) {
    t -= 2.25 / d1;
    return n1 * t * t + 0.9375;
  }
  t -= 2.625 / d1;
  return n1 * t * t + 0.984375;
}

class _Particle {
  final double angle, speed;
  final double size;
  final int colorIndex;
  const _Particle(this.angle, this.speed, this.size, this.colorIndex);
}

/// Pixel confetti when a task is completed ("the block shatters").
class BurstPainter extends CustomPainter {
  final double t; // 0..1
  final Offset origin;
  final List<Color> colors;
  BurstPainter({required this.t, required this.origin, required this.colors});

  static final List<_Particle> _parts = () {
    final r = math.Random(42);
    return List<_Particle>.generate(36, (_) {
      final ang = r.nextDouble() * math.pi * 2;
      final sp = 55 + r.nextDouble() * 200;
      final size = 3.0 + r.nextInt(3) * 2;
      return _Particle(ang, sp, size, r.nextInt(6));
    });
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty) return;
    final paint = Paint()..isAntiAlias = false;
    for (final p in _parts) {
      final x = origin.dx + math.cos(p.angle) * p.speed * t;
      final y = origin.dy + math.sin(p.angle) * p.speed * t + 150 * t * t;
      final a = (1 - t).clamp(0.0, 1.0);
      paint.color = colors[p.colorIndex % colors.length].withValues(alpha: 0.95 * a);
      canvas.drawRect(Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), p.size, p.size), paint);
    }
  }

  @override
  bool shouldRepaint(covariant BurstPainter old) => old.t != t;
}

/// Shop thumbnail: only the item's boxes, fitted to the tile.
class ThumbPainter extends CustomPainter {
  final List<VoxBox> boxes;
  ThumbPainter(this.boxes);

  @override
  void paint(Canvas canvas, Size size) {
    if (boxes.isEmpty) return;
    final cam = _Cam(45, 31);
    final pts = <List<double>>[];
    for (final b in boxes) {
      pts.addAll([
        [b.x0, b.y0, b.z0], [b.x1, b.y1, b.z1], [b.x0, b.y1, b.z0], [b.x1, b.y0, b.z1],
        [b.x0, b.y0, b.z1], [b.x1, b.y1, b.z0],
      ]);
    }
    cam.fit(pts, size, 4);
    _drawBoxesFast(canvas, cam, boxes);
  }

  @override
  bool shouldRepaint(covariant ThumbPainter old) => old.boxes != boxes;
}

/// Dot-grid background — one batched drawRawPoints call instead of tens of
/// thousands of drawRect calls (a 1080px-wide screen has ~32k dots).
class DotsPainter extends CustomPainter {
  final Color color;
  DotsPainter(this.color);

  static Float32List? _cache;
  static int _cacheKey = -1;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final key = (w.ceil() << 22) ^ h.ceil();
    var pts = _cache;
    if (pts == null || _cacheKey != key) {
      final list = <double>[];
      for (double y = 4; y < h; y += 8) {
        for (double x = 4; x < w; x += 8) {
          list
            ..add(x.floorToDouble() + 0.8)
            ..add(y.floorToDouble() + 0.8);
        }
      }
      pts = Float32List.fromList(list);
      _cache = pts;
      _cacheKey = key;
    }
    canvas.drawRawPoints(
        PointMode.points,
        pts,
        Paint()
          ..color = color
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.square
          ..style = PaintingStyle.stroke
          ..isAntiAlias = false);
  }

  @override
  bool shouldRepaint(covariant DotsPainter old) => old.color != color;
}
