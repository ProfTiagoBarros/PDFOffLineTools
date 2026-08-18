// Ligação com o núcleo Rust via dart:ffi puro.
//
// Escrito à mão de propósito. O spike testa a toolchain nativa; introduzir
// flutter_rust_bridge aqui acrescentaria geração de código e versão de ponte
// como possíveis causas de falha. O FRB entra na v1.

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final class _Thumbnail extends Struct {
  external Pointer<Uint8> data;
  @Int32()
  external int len;
  @Int32()
  external int width;
  @Int32()
  external int height;
}

typedef _VersionC = Pointer<Utf8> Function();
typedef _PdfiumOkC = Int32 Function();
typedef _PdfiumOk = int Function();
typedef _FreeStringC = Void Function(Pointer<Utf8>);
typedef _FreeString = void Function(Pointer<Utf8>);
typedef _FreeBufferC = Void Function(Pointer<Uint8>, Int32);
typedef _FreeBuffer = void Function(Pointer<Uint8>, int);
typedef _PageCountC = Int32 Function(Pointer<Utf8>);
typedef _PageCount = int Function(Pointer<Utf8>);
typedef _RenderC = Int32 Function(Pointer<Utf8>, Int32, Int32, Pointer<_Thumbnail>);
typedef _Render = int Function(Pointer<Utf8>, int, int, Pointer<_Thumbnail>);
typedef _MergeC = Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef _Merge = int Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>);
typedef _InterleaveC = Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Int32, Pointer<Utf8>);
typedef _Interleave = int Function(Pointer<Utf8>, Pointer<Utf8>, int, Pointer<Utf8>);

class PdfKitException implements Exception {
  final String message;
  final int code;
  PdfKitException(this.message, this.code);
  @override
  String toString() => 'PdfKitException($code): $message';
}

class Thumbnail {
  final Uint8List bgra;
  final int width;
  final int height;
  Thumbnail(this.bgra, this.width, this.height);
}

class PdfKit {
  PdfKit._(this._lib)
      : _version = _lib.lookupFunction<_VersionC, _VersionC>('pdfkit_version'),
        _lastError = _lib.lookupFunction<_VersionC, _VersionC>('pdfkit_last_error'),
        _pdfiumOk = _lib.lookupFunction<_PdfiumOkC, _PdfiumOk>('pdfkit_pdfium_ok'),
        _freeString = _lib.lookupFunction<_FreeStringC, _FreeString>('pdfkit_free_string'),
        _freeBuffer = _lib.lookupFunction<_FreeBufferC, _FreeBuffer>('pdfkit_free_buffer'),
        _pageCount = _lib.lookupFunction<_PageCountC, _PageCount>('pdfkit_page_count'),
        _render = _lib.lookupFunction<_RenderC, _Render>('pdfkit_render_thumbnail'),
        _merge = _lib.lookupFunction<_MergeC, _Merge>('pdfkit_merge'),
        _interleave = _lib.lookupFunction<_InterleaveC, _Interleave>('pdfkit_interleave');

  final DynamicLibrary _lib;
  final _VersionC _version;
  final _VersionC _lastError;
  final _PdfiumOk _pdfiumOk;
  final _FreeString _freeString;
  final _FreeBuffer _freeBuffer;
  final _PageCount _pageCount;
  final _Render _render;
  final _Merge _merge;
  final _Interleave _interleave;

  static PdfKit? _instance;

  static PdfKit get instance => _instance ??= PdfKit._(_openLibrary());

  static DynamicLibrary _openLibrary() {
    if (Platform.isAndroid || Platform.isLinux) {
      return DynamicLibrary.open('libpdfkit_spike.so');
    }
    if (Platform.isWindows) {
      return DynamicLibrary.open('pdfkit_spike.dll');
    }
    if (Platform.isMacOS) {
      return DynamicLibrary.open('libpdfkit_spike.dylib');
    }
    throw UnsupportedError('plataforma não coberta pelo spike');
  }

  String _consumeString(Pointer<Utf8> p) {
    if (p == nullptr) return '';
    final s = p.toDartString();
    _freeString(p);
    return s;
  }

  /// Lança se o código de retorno for negativo, trazendo a mensagem do Rust.
  int _check(int code) {
    if (code < 0) {
      final msg = _consumeString(_lastError());
      throw PdfKitException(msg.isEmpty ? 'erro sem mensagem' : msg, code);
    }
    return code;
  }

  String version() => _consumeString(_version());

  /// Confirma que o libpdfium.so carregou. É o primeiro sinal verde do spike.
  bool pdfiumOk() => _check(_pdfiumOk()) == 1;

  int pageCount(String path) {
    final p = path.toNativeUtf8();
    try {
      return _check(_pageCount(p));
    } finally {
      calloc.free(p);
    }
  }

  Thumbnail renderThumbnail(String path, int pageIndex, int targetWidth) {
    final p = path.toNativeUtf8();
    final out = calloc<_Thumbnail>();
    try {
      _check(_render(p, pageIndex, targetWidth, out));
      final t = out.ref;
      // Cópia para memória do Dart antes de devolver o buffer ao Rust.
      final bytes = Uint8List.fromList(t.data.asTypedList(t.len));
      _freeBuffer(t.data, t.len);
      return Thumbnail(bytes, t.width, t.height);
    } finally {
      calloc.free(out);
      calloc.free(p);
    }
  }

  int merge(String a, String b, String out) {
    final pa = a.toNativeUtf8(), pb = b.toNativeUtf8(), po = out.toNativeUtf8();
    try {
      return _check(_merge(pa, pb, po));
    } finally {
      calloc.free(pa);
      calloc.free(pb);
      calloc.free(po);
    }
  }

  int interleave(String a, String b, {required bool reverseB, required String out}) {
    final pa = a.toNativeUtf8(), pb = b.toNativeUtf8(), po = out.toNativeUtf8();
    try {
      return _check(_interleave(pa, pb, reverseB ? 1 : 0, po));
    } finally {
      calloc.free(pa);
      calloc.free(pb);
      calloc.free(po);
    }
  }
}
