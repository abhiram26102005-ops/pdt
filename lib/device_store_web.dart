import 'dart:convert';

import 'package:web/web.dart' as web;

import 'data.dart';
import 'domain.dart';

Future<DeviceStore> openDeviceStore() async => BrowserStore();

class BrowserStore implements DeviceStore {
  @override
  Future<Json?> read(String key) async {
    final value = web.window.localStorage.getItem('skill-exchange:$key');
    return value == null ? null : jsonDecode(value) as Json;
  }

  @override
  Future<void> write(String key, Json value) async {
    web.window.localStorage.setItem('skill-exchange:$key', jsonEncode(value));
  }
}