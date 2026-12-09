import 'dart:async';

import 'package:finflow_app/screens/auth/login_screen.dart';
import 'package:finflow_app/services/api_client.dart';
import 'package:finflow_app/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

/// Membuka LoginScreen dengan AppState yang memakai client palsu.
Future<void> _bukaLogin(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler,
) async {
  final state = AppState(
    apiClient: ApiClient(
      client: MockClient(handler),
      tokenStorage: FakeTokenStorage(),
    ),
  );
  addTearDown(state.dispose);

  await tester.pumpWidget(
    AppStateScope(
      appState: state,
      child: const MaterialApp(home: LoginScreen()),
    ),
  );
}

Finder get _kolomUsername => find.byType(TextFormField).at(0);
Finder get _kolomPassword => find.byType(TextFormField).at(1);
Finder get _tombolMasuk => find.text('Masuk');

void main() {
  testWidgets('menampilkan logo, dua kolom, tombol Masuk, dan link Daftar',
      (tester) async {
    await _bukaLogin(tester, (_) async => jsonResponse({}, 200));

    expect(find.text('FinFlow'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(_tombolMasuk, findsOneWidget);
    expect(find.text('Daftar Sini'), findsOneWidget);
  });

  testWidgets('form kosong: muncul dua pesan validasi, server tidak dipanggil',
      (tester) async {
    var calls = 0;
    await _bukaLogin(tester, (_) async {
      calls++;
      return jsonResponse({}, 200);
    });

    await tester.tap(_tombolMasuk);
    await tester.pump();

    expect(find.text('Username harus diisi'), findsOneWidget);
    expect(find.text('Password harus diisi'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('hanya username diisi: pesan validasi password saja',
      (tester) async {
    await _bukaLogin(tester, (_) async => jsonResponse({}, 200));

    await tester.enterText(_kolomUsername, 'reyan');
    await tester.tap(_tombolMasuk);
    await tester.pump();

    expect(find.text('Username harus diisi'), findsNothing);
    expect(find.text('Password harus diisi'), findsOneWidget);
  });

  testWidgets('password disembunyikan, ikon mata membukanya', (tester) async {
    await _bukaLogin(tester, (_) async => jsonResponse({}, 200));

    EditableText kolom() => tester.widget<EditableText>(
          find.descendant(
            of: _kolomPassword,
            matching: find.byType(EditableText),
          ),
        );

    expect(kolom().obscureText, true);

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pump();

    expect(kolom().obscureText, false);
  });

  testWidgets('login ditolak server: snackbar menampilkan pesan server',
      (tester) async {
    await _bukaLogin(
      tester,
      (_) async =>
          jsonResponse({'message': 'Username atau password salah.'}, 422),
    );

    await tester.enterText(_kolomUsername, 'reyan');
    await tester.enterText(_kolomPassword, 'salah');
    await tester.tap(_tombolMasuk);
    await tester.pump(); // mulai request
    await tester.pump(const Duration(milliseconds: 300)); // snackbar muncul

    expect(find.text('Username atau password salah.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget); // tetap di Login
  });

  testWidgets('server mati: pesan koneksi tampil, bukan crash',
      (tester) async {
    await _bukaLogin(tester, (_) async => throw Exception('offline'));

    await tester.enterText(_kolomUsername, 'reyan');
    await tester.enterText(_kolomPassword, 'rahasia');
    await tester.tap(_tombolMasuk);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Tidak dapat terhubung'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('saat loading: spinner tampil dan tombol tidak bisa ditekan lagi',
      (tester) async {
    var calls = 0;
    final jawaban = Completer<http.Response>();
    await _bukaLogin(tester, (_) {
      calls++;
      return jawaban.future;
    });

    await tester.enterText(_kolomUsername, 'reyan');
    await tester.enterText(_kolomPassword, 'rahasia');
    await tester.tap(_tombolMasuk);
    await tester.pump(); // JANGAN pumpAndSettle: spinner animasi terus

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_tombolMasuk, findsNothing); // teks diganti spinner

    // Tekan tombol saat loading: tidak boleh mengirim request kedua.
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);

    // Selesaikan request dengan gagal supaya tidak berpindah layar.
    jawaban.complete(jsonResponse({'message': 'Username atau password salah.'}, 422));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(_tombolMasuk, findsOneWidget);
  });
}