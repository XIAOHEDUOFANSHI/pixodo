import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';

typedef _StrNative = Pointer<Utf8> Function();
typedef _StrDart = Pointer<Utf8> Function();

typedef _DayNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _DayDart = Pointer<Utf8> Function(Pointer<Utf8>);

typedef _DispatchNative = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _DispatchDart = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);

typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);

/// Thin FFI wrapper around `libpixodo_core.so` (built from rust/pixodo_core).
/// All rules (coins, calm settlement, recall scheduling, room model) live in Rust.
class Core {
  static Core? _instance;
  static Core get instance => _instance ??= Core._();

  late final DynamicLibrary _lib;
  late final _StrDart _new = _lib.lookupFunction<_StrNative, _StrDart>('pixodo_new');
  late final _DayDart _demo = _lib.lookupFunction<_DayNative, _DayDart>('pixodo_demo');
  late final _DispatchDart _dispatch = _lib.lookupFunction<_DispatchNative, _DispatchDart>('pixodo_dispatch');
  late final _StrDart _catalog = _lib.lookupFunction<_StrNative, _StrDart>('pixodo_catalog');
  late final _FreeDart _free = _lib.lookupFunction<_FreeNative, _FreeDart>('pixodo_free');

  Core._() {
    _lib = DynamicLibrary.open('libpixodo_core.so');
  }

  String _take(Pointer<Utf8> p) {
    if (p == nullptr) return '';
    try {
      return p.toDartString();
    } finally {
      _free(p);
    }
  }

  Map<String, dynamic> newState() => (jsonDecode(_take(_new())) as Map).cast<String, dynamic>();

  Map<String, dynamic> demo(String day) {
    final d = day.toNativeUtf8();
    try {
      return (jsonDecode(_take(_demo(d))) as Map).cast<String, dynamic>();
    } finally {
      calloc.free(d);
    }
  }

  Map<String, dynamic> dispatch(Map<String, dynamic> state, Map<String, dynamic> cmd) {
    final s = jsonEncode(state).toNativeUtf8();
    final c = jsonEncode(cmd).toNativeUtf8();
    try {
      final out = _take(_dispatch(s, c));
      return (jsonDecode(out) as Map).cast<String, dynamic>();
    } finally {
      calloc.free(s);
      calloc.free(c);
    }
  }

  Map<String, dynamic> catalog() => (jsonDecode(_take(_catalog())) as Map).cast<String, dynamic>();
}