import 'dart:convert';

import 'package:finflow_app/services/ai_service.dart';
import 'package:finflow_app/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

AiService _service(MockClient client) => AiService(
      ApiClient(client: client, tokenStorage: FakeTokenStorage()),
    );

void main() {
  test('ask mengirim pertanyaan ke /ai/tanya dan mengembalikan jawaban',
      () async {
    String? method;
    String? path;
    Map<String, dynamic>? body;
    final service = _service(MockClient((req) async {
      method = req.method;
      path = req.url.path;
      body = jsonDecode(req.body) as Map<String, dynamic>;
      return jsonResponse({
        'data': {'jawaban': 'Pengeluaranmu **Rp 150.000**'},
      }, 200);
    }));

    final answer = await service.ask('Berapa pengeluaranku?');

    expect(answer.text, 'Pengeluaranmu **Rp 150.000**');
    expect(answer.offTopic, false);
    expect(method, 'POST');
    expect(path, endsWith('/ai/tanya'));
    expect(body, {'pertanyaan': 'Berapa pengeluaranku?'});
  });

  test('layanan AI sibuk (503) menjadi ApiException dengan pesan server',
      () async {
    final service = _service(MockClient((_) async => jsonResponse(
          {'success': false, 'message': 'Layanan AI sedang sibuk.'}, 503)));

    expect(
      () => service.ask('halo'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Layanan AI sedang sibuk.')
          .having((e) => e.statusCode, 'statusCode', 503)),
    );
  });

  test('gagal terhubung menjadi pesan yang ramah', () async {
    final service =
        _service(MockClient((_) async => throw Exception('offline')));

    expect(
      () => service.ask('halo'),
      throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', contains('Tidak dapat terhubung'))),
    );
  });

    test('jawaban di luar topik ditandai offTopic', () async {
    final service = _service(MockClient((_) async => jsonResponse({
          'data': {
            'jawaban': 'Maaf, aku hanya bisa membantu seputar keuanganmu.',
            'di_luar_topik': true,
          },
        }, 200)));

    final answer = await service.ask('siapa juara piala dunia 2026');

    expect(answer.offTopic, true);
    expect(answer.text, startsWith('Maaf'));
  });
}