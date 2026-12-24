import 'dart:convert';
import 'dart:io';

/// Minimal WebDAV client for the multi-device sync: one JSON file on a
/// WebDAV server (坚果云, Nextcloud, ownCloud ...) holds the state.
/// No account of our own, no third-party SDK.
class DavConfig {
  final String url; // folder url (…/pixodo/) or a full file url (…/pixodo.json)
  final String user;
  final String pass;
  const DavConfig(this.url, this.user, this.pass);

  bool get enabled => url.trim().isNotEmpty;

  String get fileUrl {
    var u = url.trim();
    if (u.endsWith('/')) u += 'pixodo.json';
    return u;
  }
}

class DavException implements Exception {
  final String message;
  DavException(this.message);
  @override
  String toString() => message;
}

String _basic(String user, String pass) =>
    'Basic ${base64Encode(utf8.encode('$user:$pass'))}';

/// GET the state file. Returns null when the file does not exist yet (404).
Future<String?> davGet(DavConfig c) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(Uri.parse(c.fileUrl));
    if (c.user.isNotEmpty) {
      req.headers.set(HttpHeaders.authorizationHeader, _basic(c.user, c.pass));
    }
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 404) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DavException('HTTP ${res.statusCode}');
    }
    return body;
  } finally {
    client.close(force: true);
  }
}

/// PUT (create/overwrite) the state file.
Future<void> davPut(DavConfig c, String body) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.openUrl('PUT', Uri.parse(c.fileUrl));
    if (c.user.isNotEmpty) {
      req.headers.set(HttpHeaders.authorizationHeader, _basic(c.user, c.pass));
    }
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    final bytes = utf8.encode(body);
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    await res.drain<void>();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DavException('HTTP ${res.statusCode}');
    }
  } finally {
    client.close(force: true);
  }
}