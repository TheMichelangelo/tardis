@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stem_laboratory/data/material_cache.dart';

@JS('document')
external _Document get _document;

extension type _Document(JSObject _) implements JSObject {
  external _Element createElement(String name);
  external _Element? querySelector(String selector);
  external _Element get head;
}

extension type _Element(JSObject _) implements JSObject {
  external void setAttribute(String name, String value);
  external String? getAttribute(String name);
  external void appendChild(_Element child);
  external void remove();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final location = BrowserPlatformLocation();
  const path = 'src/data/lesson-1/diagram.png';

  setUp(() {
    final originalUrl = Uri.base.toString();
    final originalBase = _document.querySelector('base');
    final originalHref = originalBase?.getAttribute('href');
    final base = originalBase ?? _document.createElement('base');
    if (originalBase == null) _document.head.appendChild(base);
    base.setAttribute('href', '/tardis/');
    addTearDown(() {
      location.replaceState(null, '', originalUrl);
      if (originalBase == null) {
        base.remove();
      } else {
        base.setAttribute('href', originalHref ?? '/');
      }
    });
  });

  for (final route in [
    '/tardis/',
    '/tardis/?lessonCode=5010004',
    '/tardis/class/5',
    '/tardis/class/5/module/stem/lesson/lesson-1',
  ]) {
    test('public material URL respects base href at $route', () {
      location.replaceState(null, '', route);
      expect(MaterialCache.remoteUri(path), Uri.base.resolve('/tardis/$path'));
    });
  }

  test('unbundled image loads from public materials on a lesson route',
      () async {
    location.replaceState(
        null, '', '/tardis/class/5/module/stem/lesson/lesson-1');
    final expectedUri = Uri.base.resolve('/tardis/$path');
    final image = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aD1sAAAAASUVORK5CYII=');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (_) async => null);
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final client = MockClient((request) async {
      expect(request.url, expectedUri);
      return http.Response.bytes(image, 200,
          headers: {'content-type': 'image/png'});
    });
    addTearDown(client.close);
    final bytes = await http.runWithClient(
        () => MaterialCache.readBytes(path), () => client);
    expect(bytes, image);
  });
}
