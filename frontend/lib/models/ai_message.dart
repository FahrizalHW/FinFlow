/// Satu pesan di halaman Tanya AI.
class AiMessage {
  final String text;
  final bool fromUser; // true = pesan user, false = jawaban AI

  const AiMessage({required this.text, required this.fromUser});
}