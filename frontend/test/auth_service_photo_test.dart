import 'dart:io';

import 'package:finflow_app/services/api_client.dart';
import 'package:finflow_app/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

Map<String, dynamic> _me({String? url}) => {
      'data': {
        'user': {
          'id_user': 1,
          'username': 'reyan',
          'foto_profil': url == null ? null : 'foto-profil/a.jpg',
          'foto_profil_url': url,
        },
      },
    };

void main() {
  late Directory tmp;
  late String photoPath;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('finflow_photo_');
    photoPath = (File('${tmp.path}${Platform.pathSeparator}foto.jpg')
          ..writeAsBytesSync([1, 2, 3]))
        .path;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('uploadProfilePhoto mengunggah lalu mengambil user terbaru', () async {
    final calls = <String>[];
    String? body;
    final auth = AuthService(ApiClient(
      client: MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.method == 'POST') {
          body = req.body;
          return jsonResponse(
              {'data': {'foto_profil': 'foto-profil/a.jpg'}}, 200);
        }
        return jsonResponse(
            _me(url: 'http://10.0.2.2:8000/storage/foto-profil/a.jpg'), 200);
      }),
      tokenStorage: FakeTokenStorage(),
    ));

    final user = await auth.uploadProfilePhoto(photoPath);

    expect(calls.length, 2);
    expect(calls[0], startsWith('POST'));
    expect(calls[0], endsWith('/profil/foto-profil'));
    expect(calls[1], startsWith('GET'));
    expect(calls[1], endsWith('/me'));
    expect(body, contains('name="foto_profil"'));
    expect(user.profilePhoto,
        'http://10.0.2.2:8000/storage/foto-profil/a.jpg');
  });

  test('removeProfilePhoto memanggil DELETE lalu foto menjadi kosong',
      () async {
    final calls = <String>[];
    final auth = AuthService(ApiClient(
      client: MockClient((req) async {
        calls.add('${req.method} ${req.url.path}');
        if (req.method == 'DELETE') {
          return jsonResponse({'success': true, 'message': 'ok'}, 200);
        }
        return jsonResponse(_me(), 200);
      }),
      tokenStorage: FakeTokenStorage(),
    ));

    final user = await auth.removeProfilePhoto();

    expect(calls[0], startsWith('DELETE'));
    expect(calls[0], endsWith('/profil/foto-profil'));
    expect(user.profilePhoto, isNull);
  });

  test('upload ditolak server (422): error diteruskan, /me tidak dipanggil',
      () async {
    var meCalled = false;
    final auth = AuthService(ApiClient(
      client: MockClient((req) async {
        if (req.method == 'GET') meCalled = true;
        return jsonResponse({
          'message': 'The given data was invalid.',
          'errors': {
            'foto_profil': ['Ukuran foto maksimal 2 MB.'],
          },
        }, 422);
      }),
      tokenStorage: FakeTokenStorage(),
    ));

    await expectLater(
      auth.uploadProfilePhoto(photoPath),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Ukuran foto maksimal 2 MB.')),
    );
    expect(meCalled, false);
  });
}