class Flashcard {
  final String id;
  final String question;
  final String answer;
  final String deckId;
  bool isKnown;

  Flashcard({
    required this.id,
    required this.question,
    required this.answer,
    required this.deckId,
    this.isKnown = false,
  });

  factory Flashcard.fromMap(Map<String, dynamic> map) {
    return Flashcard(
      id: map['id'] ?? DateTime.now().toString(),
      question: map['question'] ?? '',
      answer: map['answer'] ?? '',
      deckId: map['deck_id'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'question': question,
      'answer': answer,
      'deck_id': deckId,
      'is_known': isKnown,
    };
  }
}