import 'package:finflow_app/services/api_client.dart';
import 'package:finflow_app/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

AppState _state(MockClient client) {
  final state = AppState(
    apiClient: ApiClient(client: client, tokenStorage: FakeTokenStorage()),
  );
  addTearDown(state.dispose);
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Tanya AI', () {
    test('sukses: pertanyaan dan jawaban masuk ke daftar pesan', () async {
      final state = _state(MockClient((_) async => jsonResponse({
            'data': {'jawaban': 'Total **Rp 150.000**'},
          }, 200)));

      await state.sendAiMessage('Berapa pengeluaranku?');

      final m = state.aiMessages;
      expect(m.map((e) => e.fromUser), [true, false]);
      expect(m.last.text, 'Total **Rp 150.000**');
      expect(m.last.isError, false);
      expect(state.isAiSending, false);
    });

    test('server error: pesan server ditampilkan dan ditandai isError',
        () async {
      final state = _state(MockClient((_) async => jsonResponse(
          {'message': 'Layanan AI sedang sibuk.'}, 503)));

      await state.sendAiMessage('halo');

      expect(state.aiMessages.last.isError, true);
      expect(state.aiMessages.last.text, 'Layanan AI sedang sibuk.');
      expect(state.isAiSending, false);
    });

    test('tanpa koneksi: pesan error jujur, BUKAN jawaban contoh', () async {
      final state =
          _state(MockClient((_) async => throw Exception('offline')));

      await state.sendAiMessage('halo');

      final last = state.aiMessages.last;
      expect(last.isError, true);
      expect(last.text, contains('Tidak dapat terhubung'));
      expect(last.text, isNot(contains('50.000')));
    });

    test('jawaban server tidak sesuai format: pesan umum + isError', () async {
      final state = _state(MockClient((_) async => jsonResponse({
            'data': <String, dynamic>{}, // tidak ada field "jawaban"
          }, 200)));

      await state.sendAiMessage('halo');

      expect(state.aiMessages.last.isError, true);
      expect(state.aiMessages.last.text,
          'Jawaban dari server tidak dapat dibaca.');
    });

    test('pertanyaan kosong diabaikan dan tidak memanggil server', () async {
      var calls = 0;
      final state = _state(MockClient((_) async {
        calls++;
        return jsonResponse({'data': {'jawaban': 'x'}}, 200);
      }));

      await state.sendAiMessage('   ');

      expect(state.aiMessages, isEmpty);
      expect(calls, 0);
    });

        test('di luar topik: ditandai isOffTopic, bukan isError', () async {
      final state = _state(MockClient((_) async => jsonResponse({
            'data': {
              'jawaban': 'Maaf, aku hanya bisa membantu seputar keuanganmu.',
              'di_luar_topik': true,
            },
          }, 200)));

      await state.sendAiMessage('siapa juara piala dunia 2026');

      expect(state.aiMessages.last.isOffTopic, true);
      expect(state.aiMessages.last.isError, false);
      expect(state.isAiSending, false);
    });
  });

  group('Chart', () {
    test('loadChart sukses mengisi chartResult dari server', () async {
      final state = _state(MockClient((_) async => jsonResponse({
            'data': {
              'bulan': '2026-11',
              'daftar_bulan': ['2026-11'],
              'total': 150000,
              'jumlah_transaksi': 1,
              'total_pemasukan': 0,
              'total_pengeluaran': 150000,
              'kategori': [
                {
                  'id_kategori': 3,
                  'nama_kategori': 'Makanan',
                  'jenis': 'pengeluaran',
                  'total': 150000,
                  'persen': 100,
                },
              ],
            },
          }, 200)));

      await state.loadChart();

      expect(state.chartResult, isNotNull);
      expect(state.chartResult!.categories.single.name, 'Makanan');
      expect(state.chartError, isNull);
      expect(state.isChartLoading, false);
    });

    test('loadChart gagal: tidak ada data contoh, hanya pesan error',
        () async {
      final state = _state(
          MockClient((_) async => jsonResponse({'message': 'Server error'}, 500)));

      await state.loadChart();

      expect(state.chartResult, isNull);
      expect(state.chartError, 'Server error');
      expect(state.isChartLoading, false);
    });
  });
}