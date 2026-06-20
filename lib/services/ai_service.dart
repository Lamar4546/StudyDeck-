import 'dart:convert';
import 'package:http/http.dart' as http;
import '../screens/humanizer_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// ─── HuggingFaceService ───────────────────────────────────────────────────────
// Drop-in replacement for GeminiService / AIService.
// Save as: lib/services/ai_service.dart
//
// All other files keep their existing imports — the typedefs at the
// bottom make GeminiService() and AIService() both resolve here.

class HuggingFaceService {
  static final _apiKey = dotenv.env['HUGGINGFACE_API_KEY']!;
  static const _model  = 'moonshotai/Kimi-K2-Instruct';

  // HuggingFace serverless inference — OpenAI-compatible chat completions
  static const _url = 'https://router.huggingface.co/v1/chat/completions';

  // ─── Core chat helper ───────────────────────────────────────────────────

  Future<String> _chat(
      String systemPrompt,
      String userMessage, {
        int maxTokens = 1500,
        double temperature = 0.7,
      }) async {
    final response = await http
        .post(
      Uri.parse(_url),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': _model,
        'max_tokens': maxTokens,
        'temperature': temperature,
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {'role': 'user', 'content': userMessage},
        ],
      }),
    )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      String msg = 'AI error (${response.statusCode})';
      try {
        final err = jsonDecode(response.body);
        msg = err['error']?['message'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }

    final data = jsonDecode(response.body);
    final content = data['choices']?[0]?['message']?['content'];
    if (content == null) throw Exception('Empty response from AI');
    return (content as String).trim();
  }

  // ─── JSON flashcard parser ──────────────────────────────────────────────

  List<Map<String, String>> _parseCards(String text) {
    final cleaned = text
        .replaceAll(RegExp(r'```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```\s*', multiLine: true), '')
        .trim();

    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']') + 1;
    if (start == -1 || end == 0) {
      throw Exception('Could not parse flashcards — please try again');
    }

    final List<dynamic> parsed = jsonDecode(cleaned.substring(start, end));
    return parsed
        .map((e) => {
      'question': (e['question'] ?? '').toString().trim(),
      'answer': (e['answer'] ?? '').toString().trim(),
    })
        .where((c) => c['question']!.isNotEmpty && c['answer']!.isNotEmpty)
        .toList();
  }

  // ─── Generate Flashcards from Notes ────────────────────────────────────

  Future<List<Map<String, String>>> generateFlashcards(
      String notesText, {
        int count = 10,
      }) async {
    if (notesText.trim().isEmpty) throw Exception('No text to generate from');

    final text =
    notesText.length > 10000 ? notesText.substring(0, 10000) : notesText;

    const sys =
        'You are an expert study assistant. Return ONLY a valid JSON array — '
        'no markdown, no code fences, no explanation. '
        'Each object must have exactly two string fields: "question" and "answer".';

    final raw = await _chat(
      sys,
      'Generate exactly $count high-quality flashcards from these notes:\n\n$text',
      maxTokens: count * 130,
    );
    return _parseCards(raw);
  }

  // ─── Generate Flashcards from Topic (positional) ───────────────────────
  // Used by upload_screen.dart and notes_screen.dart

  Future<List<Map<String, String>>> generateFlashcardsFromTopic(
      String topic,
      int count,
      ) =>
      generateFromTopic(topic: topic, count: count);

  // ─── Generate Flashcards from Topic (named params) ─────────────────────
  // Used by generate_flashcards_page.dart

  Future<List<Map<String, String>>> generateFromTopic({
    required String topic,
    int count = 10,
    String difficulty = 'Mixed',
  }) async {
    if (topic.trim().isEmpty) throw Exception('Please enter a topic');

    const diffGuide = {
      'Beginner': 'Focus on basic definitions and simple concepts only.',
      'Mixed': 'Cover a range from basic definitions to deeper concepts.',
      'Advanced':
      'Focus on complex concepts, edge cases, and deep understanding.',
      'Exam Prep':
      'Focus on commonly tested facts, formulas, and exam-style questions.',
    };

    const sys =
        'You are an expert study assistant. Return ONLY a valid JSON array — '
        'no markdown, no code fences, no explanation. '
        'Each object must have exactly two string fields: "question" and "answer".';

    final raw = await _chat(
      sys,
      'Generate exactly $count flashcards about: "$topic"\n'
          'Difficulty: ${diffGuide[difficulty] ?? diffGuide["Mixed"]!}',
      maxTokens: count * 130,
    );
    return _parseCards(raw);
  }

  // ─── Summarize Notes ────────────────────────────────────────────────────
  // Returns a plain text string — NOT a flashcard list

  Future<String> summarizeNotes(String notesText) async {
    if (notesText.trim().isEmpty) return '';

    final text =
    notesText.length > 10000 ? notesText.substring(0, 10000) : notesText;

    const sys =
        'You are a study assistant. Summarize notes into 4-5 concise bullet points. '
        'Start each bullet with •. '
        'Return plain text only — no markdown headers, no bold, just the bullets.';

    return _chat(sys, 'Summarize:\n\n$text', maxTokens: 400);
  }

  // ─── Humanize Text ──────────────────────────────────────────────────────
  // Accepts HumanizeStyle enum — matches humanizer_screen.dart exactly

  Future<String> humanizeText(String aiText, HumanizeStyle style) async {
    if (aiText.trim().isEmpty) throw Exception('No text to rewrite');

    final styleGuide = {
      HumanizeStyle.casual:
      'Conversational and friendly. Use contractions, vary sentence length, '
          'sound like a knowledgeable friend.',
      HumanizeStyle.academic:
      'Scholarly but not robotic. Natural academic transitions, engaged and thoughtful.',
      HumanizeStyle.professional:
      'Clear, direct, confident. Active voice. '
          'No buzzwords like "leverage" or "synergy".',
      HumanizeStyle.creative:
      'Vivid, personality-driven, memorable. Varied rhythm, rhetorical punch.',
      HumanizeStyle.simple:
      'Plain language. Short sentences. One idea each. No jargon.',
    };

    const sys =
        'You are a skilled writer who rewrites AI-generated text to sound '
        'completely human. Preserve the exact meaning. '
        'Return ONLY the rewritten text — no intro, no commentary, no quotes.';

    final raw = await _chat(
      sys,
      'Rewrite this text to sound completely human-written.\n\n'
          'Style: ${style.label} — ${styleGuide[style]}\n\n'
          'Remove if present: "It is important to note", "In conclusion", '
          '"Furthermore", "It is worth mentioning", "Notably", "As an AI".\n\n'
          'Text:\n$aiText',
      maxTokens: 2000,
      temperature: 0.8,
    );
    return raw;
  }
}

// ─── Aliases ─────────────────────────────────────────────────────────────────
// Existing files use GeminiService() or AIService() — both work with no changes.
typedef GeminiService = HuggingFaceService;
typedef AIService = HuggingFaceService;