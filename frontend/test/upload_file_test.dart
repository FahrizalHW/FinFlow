import 'dart:io';

import 'package:finflow_app/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

void main() {
  late Directory tmp;
  late String photoPath;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('finflow_upload_');
    final file = File('${tmp.path}${Platform.pathSeparator}foto.jpg')
      ..writeAsBytesSync([1, 2, 3, 4]);
    photoPath = file.path;
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  ApiClient makeApi(MockClient client) =>
      ApiClient(client: client, tokenStorage: FakeTokenStorage());

  test('mengirim multipart POST dengan header Bearer, nama field, dan nama file',
      () async {
    String? method;
    String? path;
    String? auth;
    String? contentType;
    String? body;
    final api = makeApi(MockClient((req) async {
      method = req.method;
      path = req.url.path;
      auth = req.headers['Authorization'];
      contentType = req.headers['content-type'];
      body = req.body;
      return jsonResponse({'data': {'ok': true}}, 200);
    }));
    await api.saveToken('abc');

    final res = await api.uploadFile(
      '/upload-uji',
      fieldName: 'foto',
      filePath: photoPath,
    );

    expect(method, 'POST');
    expect(path, endsWith('/upload-uji'));
    expect(auth, 'Bearer abc');
    expect(contentType, startsWith('multipart/form-data'));
    expect(body, contains('name="foto"'));
    expect(body, contains('filename="foto.jpg"'));
    expect(res, {'data': {'ok': true}});
  });

  test('tanpa token, header Authorization tidak dikirim', () async {
    String? auth = 'belum-diisi';
    final api = makeApi(MockClient((req) async {
      auth = req.headers['Authorization'];
      return jsonResponse({'data': {}}, 200);
    }));

    await api.uploadFile('/upload-uji', fieldName: 'foto', filePath: photoPath);

    expect(auth, isNull);
  });

  test('401 dengan token memanggil onUnauthorized', () async {
    var called = 0;
    final api = makeApi(MockClient(
        (_) async => jsonResponse({'message': 'Unauthenticated.'}, 401)))
      ..onUnauthorized = () => called++;
    await api.saveToken('abc');

    await expectLater(
      api.uploadFile('/upload-uji', fieldName: 'foto', filePath: photoPath),
      throwsA(isA<ApiException>()
          .having((e) => e.statusCode, 'statusCode', 401)),
    );
    expect(called, 1);
  });

  test('error validasi 422 menampilkan pesan pertama', () async {
    final api = makeApi(MockClient((_) async => jsonResponse({
          'message': 'The given data was invalid.',
          'errors': {
            'foto': ['Ukuran foto maksimal 2 MB.'],
          },
        }, 422)));

    expect(
      () => api.uploadFile('/upload-uji',
          fieldName: 'foto', filePath: photoPath),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Ukuran foto maksimal 2 MB.')
          .having((e) => e.statusCode, 'statusCode', 422)),
    );
  });

  test('gagal terhubung menjadi pesan yang ramah', () async {
    final api =
        makeApi(MockClient((_) async => throw Exception('offline')));

    expect(
      () => api.uploadFile('/upload-uji',
          fieldName: 'foto', filePath: photoPath),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('Gagal mengirim foto'))),
    );
  });

  test('file foto tidak ditemukan menjadi ApiException, bukan crash', () async {
    final api = makeApi(
        MockClient((_) async => jsonResponse({'data': {}}, 200)));

    expect(
      () => api.uploadFile('/upload-uji',
          fieldName: 'foto', filePath: '${tmp.path}/tidak-ada.jpg'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('Gagal mengirim foto'))),
    );
  });
}