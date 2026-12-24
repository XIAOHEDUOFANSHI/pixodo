// Unit test for the WebDAV sync client against a real local HttpServer.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixodo/sync.dart';

void main() {
  test('WebDAV: 404 on missing file, PUT then GET round-trips with Basic auth', () async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = null; // flutter_test mocks HTTP by default; use the real socket
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final files = <String, String>{};
    final authSeen = <String>[];
    server.listen((HttpRequest req) async {
      authSeen.add(req.headers.value(HttpHeaders.authorizationHeader) ?? '');
      final path = req.uri.path;
      if (req.method == 'GET') {
        if (!files.containsKey(path)) {
          req.response.statusCode = 404;
        } else {
          req.response.write(files[path]);
        }
      } else if (req.method == 'PUT') {
        files[path] = await utf8.decoder.bind(req).join();
        req.response.statusCode = 201;
      }
      await req.response.close();
    });
    try {
      final cfg = DavConfig('http://127.0.0.1:${server.port}/dav/pixodo/', 'me@example.com', 'app-pass');
      expect(cfg.fileUrl, 'http://127.0.0.1:${server.port}/dav/pixodo/pixodo.json');

      expect(await davGet(cfg), isNull); // nothing there yet

      final payload = jsonEncode({'tasks': [], 'coins': 7, 'updatedAt': 1234});
      await davPut(cfg, payload);
      expect(await davGet(cfg), payload);
      expect(authSeen.first, startsWith('Basic '));
      expect(base64Decode(authSeen.first.substring(6)), utf8.encode('me@example.com:app-pass'));

      // a full file url is used as is (no suffix appended)
      final direct = DavConfig('http://127.0.0.1:${server.port}/dav/state.json', 'u', 'p');
      expect(await davGet(direct), isNull);
    } finally {
      await server.close(force: true);
      HttpOverrides.global = previous;
    }
  });
}