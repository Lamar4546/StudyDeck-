import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _uid => _supabase.auth.currentUser!.id;

  // ─── Get Profile (handles Google/Apple sign-in names too) ─────────────────

  Future<Map<String, dynamic>> getProfile() async {
    // First try the profiles table
    final data = await _supabase
        .from('profiles')
        .select()
        .eq('id', _uid)
        .maybeSingle();

    final user = _supabase.auth.currentUser!;
    final meta = user.userMetadata ?? {};

    // Build a merged profile — table data takes priority,
    // fall back to OAuth provider data (Google/Apple)
    String username = data?['username'] ?? '';
    if (username.isEmpty) {
      // Google puts name in 'full_name' or 'name'
      username = meta['full_name'] ??
          meta['name'] ??
          meta['username'] ??
          user.email?.split('@').first ??
          'Student';
      // Save it back so it shows next time
      if (data != null) {
        await _supabase
            .from('profiles')
            .update({'username': username})
            .eq('id', _uid);
      }
    }

    String email = data?['email'] ?? user.email ?? '';
    String? avatarUrl = data?['avatar_url'];

    // Google provides a profile picture
    if (avatarUrl == null || avatarUrl.isEmpty) {
      avatarUrl = meta['avatar_url'] ?? meta['picture'] ?? '';
    }

    return {
      'username': username,
      'email': email,
      'avatar_url': avatarUrl,
      'notifications_enabled': data?['notifications_enabled'] ?? true,
    };
  }

  // ─── Update Profile ───────────────────────────────────────────────────────

  Future<void> updateUsername(String username) async {
    await Future.wait([
      _supabase.from('profiles').update({'username': username}).eq('id', _uid),
      _supabase.auth.updateUser(UserAttributes(data: {'username': username})),
    ] as Iterable<Future<dynamic>>);
  }

  Future<void> updateEmail(String email) async {
    await _supabase.auth.updateUser(UserAttributes(email: email));
    await _supabase.from('profiles').update({'email': email}).eq('id', _uid);
  }

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> updateNotifications(bool enabled) async {
    await _supabase
        .from('profiles')
        .update({'notifications_enabled': enabled})
        .eq('id', _uid);
  }

  // ─── Avatar Upload ────────────────────────────────────────────────────────

  Future<String> uploadAvatar(Uint8List bytes, String extension) async {
    final path = 'avatars/$_uid.$extension';

    await _supabase.storage.from('avatars').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(
        contentType: 'image/$extension',
        upsert: true, // overwrite existing
      ),
    );

    final url = _supabase.storage.from('avatars').getPublicUrl(path);

    // Save URL to profile
    await _supabase
        .from('profiles')
        .update({'avatar_url': url})
        .eq('id', _uid);

    return url;
  }

  // ─── Stats ────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getUserStats() async {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));

    final results = await Future.wait([
      _supabase.from('decks').select('id').eq('user_id', _uid),
      _supabase.from('flashcards').select('id, is_known').eq('user_id', _uid),
      _supabase
          .from('study_sessions')
          .select('duration_seconds, cards_reviewed, cards_correct')
          .eq('user_id', _uid)
          .gte('studied_at', weekStart.toIso8601String()),
      _supabase
          .from('study_sessions')
          .select('duration_seconds, cards_reviewed, cards_correct, studied_at')
          .eq('user_id', _uid)
          .order('studied_at', ascending: false),
    ]);

    final decks = results[0] as List;
    final flashcards = results[1] as List;
    final weekSessions = results[2] as List;
    final allSessions = results[3] as List;

    int weekSeconds = 0, weekCards = 0;
    for (final s in weekSessions) {
      weekSeconds += (s['duration_seconds'] as int? ?? 0);
      weekCards += (s['cards_reviewed'] as int? ?? 0);
    }

    int totalReviewed = 0, totalCorrect = 0;
    for (final s in allSessions) {
      totalReviewed += (s['cards_reviewed'] as int? ?? 0);
      totalCorrect += (s['cards_correct'] as int? ?? 0);
    }

    return {
      'deck_count': decks.length,
      'total_cards': flashcards.length,
      'mastered_cards': flashcards.where((f) => f['is_known'] == true).length,
      'week_seconds': weekSeconds,
      'week_cards_reviewed': weekCards,
      'total_cards_reviewed': totalReviewed,
      'avg_score': totalReviewed > 0
          ? ((totalCorrect / totalReviewed) * 100).round()
          : 0,
      'streak_days': _calcStreak(allSessions),
    };
  }

  int _calcStreak(List sessions) {
    if (sessions.isEmpty) return 0;
    final days = <String>{};
    for (final s in sessions) {
      final d = DateTime.parse(s['studied_at']).toLocal();
      days.add('${d.year}-${d.month}-${d.day}');
    }
    int streak = 0;
    var check = DateTime.now();
    while (true) {
      final key = '${check.year}-${check.month}-${check.day}';
      if (days.contains(key)) {
        streak++;
        check = check.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  // ─── Decks & Flashcards ───────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getDecks() async {
    final data = await _supabase
        .from('decks')
        .select('*, flashcards(count)')
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<String> createDeck(String title) async {
    final result = await _supabase
        .from('decks')
        .insert({'user_id': _uid, 'title': title})
        .select('id')
        .single();
    return result['id'] as String;
  }

  Future<void> saveFlashcards(
      String deckId, List<Map<String, String>> cards) async {
    final rows = cards
        .map((c) => {
      'deck_id': deckId,
      'user_id': _uid,
      'question': c['question'],
      'answer': c['answer'],
    })
        .toList();
    await _supabase.from('flashcards').insert(rows);
  }

  Future<List<Map<String, dynamic>>> getFlashcardsForDeck(String deckId) async {
    final data = await _supabase
        .from('flashcards')
        .select()
        .eq('deck_id', deckId)
        .eq('user_id', _uid);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> markCardKnown(String cardId, bool isKnown) async {
    await _supabase
        .from('flashcards')
        .update({'is_known': isKnown})
        .eq('id', cardId);
  }
}