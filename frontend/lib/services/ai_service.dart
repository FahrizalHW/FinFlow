import 'api_client.dart';
import '../config/api_config.dart';

class AiService {
  AiService(this._api);
  final ApiClient _api;

  /// Mengirim pertanyaan ke backend dan mengembalikan jawabannya.
  /// Jawaban dibuat sepenuhnya oleh backend; teks tebal ditandai **seperti ini**.
  Future<String> ask(String question) async {
        final res = await _api.post(
      '/ai/tanya',
      body: {'pertanyaan': question},
      timeout: ApiConfig.aiTimeout,
    ) as Map<String, dynamic>;
    final data = res['data'] as Map<String, dynamic>;
    return data['jawaban'] as String;
  }
}