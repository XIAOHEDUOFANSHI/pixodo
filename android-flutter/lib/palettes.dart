import 'dart:ui';
import 'package:flutter/painting.dart' show HSLColor;

/// One colour system for the whole app: UI chrome, dot grid and the 3D room.
class Palette {
  final String id;
  final String name;
  final Color bg, surface, line, edge, text, dim, accent, ink, hot, cyan, green, red, purple, dots;
  final Color roomWall, roomWall2, roomFloor, roomFloor2;

  const Palette({
    required this.id,
    required this.name,
    required this.bg,
    required this.surface,
    required this.line,
    required this.edge,
    required this.text,
    required this.dim,
    required this.accent,
    required this.ink,
    required this.hot,
    required this.cyan,
    required this.green,
    required this.red,
    required this.purple,
    required this.dots,
    required this.roomWall,
    required this.roomWall2,
    required this.roomFloor,
    required this.roomFloor2,
  });
}

Color _c(String hex) {
  final h = hex.replaceFirst('#', '');
  return Color(int.parse('FF$h', radix: 16));
}

Palette _p(
  String id,
  String name,
  String bg, String surface, String line, String edge,
  String text, String dim, String accent, String ink,
  String hot, String cyan, String green, String red, String purple, String dots,
  String rw, String rw2, String rf, String rf2,
) =>
    Palette(
      id: id, name: name, bg: _c(bg), surface: _c(surface), line: _c(line), edge: _c(edge),
      text: _c(text), dim: _c(dim), accent: _c(accent), ink: _c(ink), hot: _c(hot),
      cyan: _c(cyan), green: _c(green), red: _c(red), purple: _c(purple), dots: _c(dots),
      roomWall: _c(rw), roomWall2: _c(rw2), roomFloor: _c(rf), roomFloor2: _c(rf2),
    );

final List<Palette> kPalettes = [
  _p('night', 'TOKYO NIGHT', '#16161e', '#1a1b26', '#24283b', '#3b4261', '#c0caf5', '#565f89', '#7aa2f7', '#16161e', '#ff9e64', '#7dcfff', '#9ece6a', '#f7768e', '#bb9af7', '#1b2031', '#1f2335', '#262c45', '#2b3049', '#232842'),
  _p('day', 'TOKYO DAY', '#e1e2e7', '#d9dce8', '#c4c8da', '#8f98c0', '#3760bf', '#848cb5', '#2e7de9', '#e1e2e7', '#b15c00', '#007197', '#587539', '#f52a65', '#9854f1', '#d4d8e6', '#d4d8e6', '#c6cbe0', '#c4c8da', '#b3b8cf'),
  _p('gb', 'GAME BOY', '#9bbc0f', '#8bac0f', '#86a70f', '#306230', '#0f380f', '#306230', '#0f380f', '#9bbc0f', '#306230', '#306230', '#0f380f', '#0f380f', '#306230', '#8bac0f', '#9bbc0f', '#8bac0f', '#86a70f', '#7a9a0e'),
  _p('amber', 'AMBER CRT', '#0b0906', '#14110a', '#231c10', '#5a431c', '#ffb000', '#8a6412', '#ffb000', '#0b0906', '#ff8c00', '#ffd166', '#c9a227', '#ff5c33', '#d18b1f', '#1a1408', '#221a0c', '#2b2110', '#1d1608', '#241b0d'),
  _p('arcade', 'NEON ARCADE', '#0d0d12', '#15151f', '#22222f', '#3b3b52', '#e6e6ff', '#5c5c7a', '#fcee0a', '#0d0d12', '#ff2a6d', '#05d9e8', '#3dff8b', '#ff2a6d', '#b967ff', '#171724', '#1c1b2e', '#262444', '#191826', '#201e33'),
  _p('sakura', 'SAKURA', '#fdf0f4', '#f9e3ec', '#f1cfdb', '#d48aa8', '#5b2c43', '#b48a9b', '#d64e7e', '#fff5f8', '#d64e7e', '#8a7fbe', '#7e9c6a', '#d64e7e', '#a86bb5', '#f4d9e3', '#f7dbe6', '#fbdde9', '#f3e2ea', '#ead3de'),
  _p('moss', 'MOSS', '#101a14', '#16231b', '#1f3227', '#3f5f4a', '#cfe4c8', '#6a8a76', '#8fbf8a', '#101a14', '#e2b04a', '#7fd3c4', '#8fbf8a', '#d97a6b', '#b9a4d8', '#182a21', '#1b2a20', '#233528', '#18241c', '#1f2d23'),
  _p('matcha', 'MATCHA LATTE', '#f3eee0', '#ebe4d0', '#ddd3b8', '#a8b483', '#2f3a25', '#8b9573', '#7d9a4f', '#f7f4e8', '#b8792f', '#5c8e7f', '#6f9a4a', '#c85a44', '#9a86b8', '#e7dfc9', '#e9e2cb', '#ded5bb', '#d6caa9', '#c9bb98'),
  _p('fubuki', 'SAKURA FUBUKI', '#1a1218', '#241822', '#33222e', '#5c3c50', '#f3dfe9', '#8d6d80', '#ff8ab8', '#1a1218', '#ffb4d0', '#9fd8ee', '#9ad6a8', '#ff6f91', '#c59bff', '#2c1c27', '#261823', '#33213a', '#1f141d', '#281a24'),
  _p('cinnabar', 'INK & CINNABAR', '#f5f0e4', '#ede6d5', '#ddd2b9', '#9c8f78', '#2b241b', '#8b7f69', '#c8372d', '#f8f4e9', '#c8372d', '#3d6b74', '#5d7a4f', '#c8372d', '#7c5a7a', '#e6ddc9', '#eee6d3', '#e2d8c2', '#dccfb2', '#d0c1a2'),
  _p('dosblue', 'DOS BLUE', '#0000aa', '#00008c', '#1a1aa8', '#6a6ad0', '#f0f0ff', '#8f8fe6', '#55ffff', '#00006a', '#ffff55', '#55ffff', '#55ff55', '#ff5555', '#ff55ff', '#1a1ab4', '#000086', '#000072', '#00005e', '#000052'),
];

/// Chinese display names, shown when the app language is 中文.
const Map<String, String> kZhNames = {
  'night': '东京夜', 'day': '东京夜·日', 'gb': 'Game Boy 绿磷', 'amber': '琥珀终端',
  'arcade': '霓虹街机', 'sakura': '樱花粉', 'moss': '苔藓绿',
  'matcha': '抹茶拿铁', 'fubuki': '樱吹雪', 'cinnabar': '纸墨朱砂', 'dosblue': 'DOS 蓝',
};

String paletteLabel(Palette p, bool zh) => zh ? (kZhNames[p.id] ?? p.name) : p.name;

Palette paletteFor(String id) => kPalettes.firstWhere((p) => p.id == id, orElse: () => kPalettes.first);
// ------------------------------------------------------------------ room scenes

/// Room lighting scenes: [id, English name, 中文].
const List<List<String>> kRoomScenes = [
  ['night', 'NIGHT', '夜晚'],
  ['dusk', 'DUSK', '黄昏'],
  ['dawn', 'DAWN', '黎明'],
  ['day', 'DAY', '白天'],
];

Color _mixc(Color a, Color b, double t) => Color.lerp(a, b, t)!;

Color _lighten(Color c, double amt) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + amt).clamp(0.0, 1.0)).toColor();
}

/// The room palette for a lighting scene. Only the four room colours change;
/// the UI chrome stays on the theme palette.
Palette roomScenePalette(Palette p, String scene) {
  if (scene == 'night' || scene.isEmpty) return p;
  Color wall, wall2, floor, floor2;
  switch (scene) {
    case 'dusk':
      wall = _lighten(_mixc(p.roomWall, p.hot, 0.22), 0.03);
      wall2 = _lighten(_mixc(p.roomWall2, p.hot, 0.26), 0.02);
      floor = _mixc(p.roomFloor, p.hot, 0.18);
      floor2 = _mixc(p.roomFloor2, p.hot, 0.22);
      break;
    case 'dawn':
      wall = _lighten(_mixc(p.roomWall, p.purple, 0.18), 0.05);
      wall2 = _lighten(_mixc(p.roomWall2, p.purple, 0.22), 0.04);
      floor = _mixc(p.roomFloor, p.purple, 0.14);
      floor2 = _mixc(p.roomFloor2, p.purple, 0.18);
      break;
    case 'day':
      wall = _lighten(p.roomWall, 0.16);
      wall2 = _lighten(p.roomWall2, 0.14);
      floor = _lighten(p.roomFloor, 0.12);
      floor2 = _lighten(p.roomFloor2, 0.10);
      break;
    default:
      return p;
  }
  return Palette(
    id: p.id, name: p.name,
    bg: p.bg, surface: p.surface, line: p.line, edge: p.edge,
    text: p.text, dim: p.dim, accent: p.accent, ink: p.ink,
    hot: p.hot, cyan: p.cyan, green: p.green, red: p.red, purple: p.purple, dots: p.dots,
    roomWall: wall, roomWall2: wall2, roomFloor: floor, roomFloor2: floor2,
  );
}

// ------------------------------------------------------------------ furniture tints

/// Hue offsets for the furniture colourways (index 0 = the original colours).
const List<double> kTintHues = [0, 38, 82, 135, 190, 245];

/// Recolour a furniture box colour to colourway [tint] (0 = unchanged).
Color tintColor(Color c, int tint) {
  if (tint <= 0) return c;
  final t = tint % kTintHues.length;
  final h = HSLColor.fromColor(c);
  final s = h.saturation < 0.12 ? h.saturation : (h.saturation * 1.05).clamp(0.0, 1.0);
  return h.withHue((h.hue + kTintHues[t]) % 360).withSaturation(s).toColor();
}
