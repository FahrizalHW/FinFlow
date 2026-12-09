/// Satu pesan di halaman Tanya AI.
class AiMessage {
  final String text;
  final bool fromUser; // true = pesan user, false = jawaban AI
  final bool isError; // true = pesan kegagalan, bukan jawaban AI

  const AiMessage({
    required this.text,
    required this.fromUser,
    this.isError = false,
  });
}