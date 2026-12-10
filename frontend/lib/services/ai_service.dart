import '../config/api_config.dart';
import 'api_client.dart';

/// Jawaban dari backend. [offTopic] true bila pertanyaan di luar topik keuangan.
class AiAnswer {
  const AiAnswer({required this.text, this.offTopic = false});

  final String text;
  final bool offTopic;
}

class AiService {
  AiService(this._api);
  final ApiClient _api;

  /// Mengirim pertanyaan ke backend dan mengembalikan jawabannya.
  /// Jawaban dibuat sepenuhnya oleh backend; teks tebal ditandai **seperti ini**.
  Future<AiAnswer> ask(String question) async {
    final res = await _api.post(
      '/ai/tanya',
      body: {'pertanyaan': question},
      timeout: ApiConfig.aiTimeout,
    ) as Map<String, dynamic>;
    final data = res['data'] as Map<String, dynamic>;
    return AiAnswer(
      text: data['jawaban'] as String,
      offTopic: data['di_luar_topik'] == true,
    );
  }
}