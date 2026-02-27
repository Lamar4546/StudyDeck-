import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../screens/humanizer_screen.dart';

class GeminiService {
  static const String _apiKey = 'AIzaSyCDw9tHDSwcpe7smkHa8Kip_9lQxW6ed6Q';

  // Use gemini-1.5-flash-latest — always resolves to the current available version
  late final GenerativeModel _model;

  GeminiService() {
    _model = GenerativeModel(
      model: 'gemini-1.5-flash-latest',
      apiKey: _apiKey,
    );
  }

  // ─── Generate Flashcards ──────────────────────────────────────────────────

  Future<List<Map<String, String>>> generateFlashcards(String notesText) async {
    if (notesText.trim().isEmpty) throw Exception('No text to generate from');

    // Truncate to avoid token limits
    final truncated = notesText.length > 8000
        ? notesText.substring(0, 8000)
        : notesText;

    final prompt = '''
You are a study assistant. Generate exactly 10 high-quality flashcards from the notes below.
Return ONLY a valid JSON array. No markdown, no code fences, no explanation.
Each object must have exactly two string fields: "question" and "answer".

Example output:
[{"question":"What is photosynthesis?","answer":"The process by which plants convert sunlight into glucose using CO2 and water."}]

Notes:
$truncated
''';

    try {
      final response = await _model.generateContent([Content.text(prompt)]);
      final text = (response.text ?? '').trim();
      final start = text.indexOf('[');
      final end = text.lastIndexOf(']') + 1;
      if (start == -1 || end == 0) throw Exception('No JSON array in response');
      final List<dynamic> parsed = jsonDecode(text.substring(start, end));
      return parsed.map((item) => {
        'question': (item['question'] ?? '').toString(),
        'answer': (item['answer'] ?? '').toString(),
      }).toList();
    } catch (e) {
      throw Exception('Failed to generate flashcards: $e');
    }
  }

  // ─── Summarize Notes ──────────────────────────────────────────────────────

  Future<String> summarizeNotes(String notesText) async {
    final truncated = notesText.length > 8000
        ? notesText.substring(0, 8000)
        : notesText;

    final prompt = '''
Summarize the following study notes in 4-5 concise bullet points.
Start each bullet with •
Return plain text only — no markdown headers, no bold, just the bullets.

Notes:
$truncated
''';
    try {
      final response = await _model.generateContent([Content.text(prompt)]);
      return (response.text ?? 'Could not generate summary.').trim();
    } catch (e) {
      throw Exception('Failed to summarize: $e');
    }
  }

  // ─── Humanize Text ────────────────────────────────────────────────────────

  Future<String> humanizeText(String aiText, HumanizeStyle style) async {
    final styleMap = {
      HumanizeStyle.casual:
      'Conversational and friendly. Use contractions, vary sentence length, sound like a knowledgeable friend.',
      HumanizeStyle.academic:
      'Scholarly but not robotic. Natural academic transitions, engaged and thoughtful.',
      HumanizeStyle.professional:
      'Clear, direct, confident. Active voice. No buzzwords like "leverage" or "synergy".',
      HumanizeStyle.creative:
      'Vivid, personality-driven, memorable. Varied rhythm, rhetorical punch.',
      HumanizeStyle.simple:
      'Plain language. Short sentences. One idea each. No jargon whatsoever.',
    };

    final prompt = '''
Rewrite the text below so it sounds completely human-written, not AI-generated.

Style: ${style.label} — ${styleMap[style]}

Rules (strictly follow):
- Keep the exact same meaning
- Remove: "It is important to note", "In conclusion", "Furthermore", "It is worth mentioning", "As an AI"
- No robotic transitions
- Natural imperfect sentence variety
- Return ONLY the rewritten text. No intro, no explanation, no quotes.

Text:
$aiText
''';

    try {
      final response = await _model.generateContent([Content.text(prompt)]);
      return (response.text ?? '').trim();
    } catch (e) {
      throw Exception('Failed to humanize: $e');
    }
  }
}