import 'dart:convert';

import 'package:finflow_app/services/token_storage.dart';
import 'package:http/http.dart' as http;

/// Penyimpanan token palsu di memori, supaya tes tidak menyentuh Keystore.
class FakeTokenStorage extends TokenStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async => value = token;
  @override
  Future<void> clear() async => value = null;
}

/// Membuat respons HTTP berisi JSON, seperti yang dikirim Laravel.
http.Response jsonResponse(Object body, int status) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );