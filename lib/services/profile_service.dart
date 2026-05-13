import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;
  String get _uid => _supabase.auth.currentUser!.id;

  // ─── Get Profile ──────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getProfile() async {
    final user = _supabase.auth.currentUser!;
    final meta = user.userMetadata ?? {};

    final data = await _supabase
        .from('profiles')
        .select()
        .eq('id', _uid)
        .maybeSingle();

    // Username: DB row first, then OAuth metadata, then email prefix
    String username = (data?['username'] ?? '').toString().trim();
    if (username.isEmpty) {
      username = ((meta['full_name'] ?? meta['name'] ?? meta['username'] ??
          user.email?.split('@').first ?? 'Student') as String).trim();
    }

    final email = (data?['email'] ?? user.email ?? '').toString();

    // Avatar: DB row first (user's custom upload), then Google picture
    String avatarUrl = (data?['avatar_url'] ?? '').toString();
    if (avatarUrl.isEmpty) {
      avatarUrl = ((meta['avatar_url'] ?? meta['picture'] ?? '') as String);
    }

    // If no profile row, create one now so future updates work
    if (data == null) {
      try {
        await _supabase.from('profiles').upsert({
          'id': _uid,
          'username': username,
          'email': email,
          'avatar_url': avatarUrl,
        });
      } catch (_) {}
    }

    return {
      'username': username,
      'email': email,
      'avatar_url': avatarUrl,
      'notifications_enabled': data?['notifications_enabled'] ?? true,
    };
  }

  // ─── Update Username ──────────────────────────────────────────────────────
  // Uses UPSERT so it works whether or not a profile row exists

  Future<void> updateUsername(String username) async {
    if (username.trim().isEmpty) return;
    final name = username.trim();

    // Upsert — works even if the profile row doesn't exist yet
    await _supabase.from('profiles').upsert(
      {'id': _uid, 'username': name},
      onConflict: 'id',
    );

    // Best-effort update of auth metadata
    try {
      await _supabase.auth.updateUser(
        UserAttributes(data: {'username': name, 'full_name': name}),
      );
    } catch (_) {}
  }

  // ─── Update Email ─────────────────────────────────────────────────────────

  Future<void> updateEmail(String email) async {
    // Sends confirmation email — user must click before change takes effect
    await _supabase.auth.updateUser(UserAttributes(email: email));
    try {
      await _supabase.from('profiles').upsert(
        {'id': _uid, 'email': email},
        onConflict: 'id',
      );
    } catch (_) {}
  }

  // ─── Update Password ──────────────────────────────────────────────────────

  Future<void> updatePassword(String newPassword) async {
    await _supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  // ─── Update Notifications ─────────────────────────────────────────────────

  Future<void> updateNotifications(bool enabled) async {
    await _supabase.from('profiles').upsert(
      {'id': _uid, 'notifications_enabled': enabled},
      onConflict: 'id',
    );
  }

  // ─── Upload Avatar ────────────────────────────────────────────────────────

  Future<String> uploadAvatar(Uint8List bytes, String extension) async {
    // Normalize extension
    String ext = extension.toLowerCase();
    if (ext == 'jpeg' || ext == 'heic' || ext == 'heif') ext = 'jpg';

    // Path is just uid.ext — stored in the root of the 'avatars' bucket
    // Do NOT add subfolder or you get double-path bugs
    final path = '$_uid.$ext';
    final contentType = ext == 'png'  ? 'image/png'
        : ext == 'webp' ? 'image/webp'
        : 'image/jpeg';

    // Upload with upsert=true to overwrite existing photo
    await _supabase.storage.from('avatars').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );

    // Cache-buster on URL so the new image shows immediately
    final publicUrl = _supabase.storage.from('avatars').getPublicUrl(path);
    final url = '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

    // Save URL to profile row
    await _supabase.from('profiles').upsert(
      {'id': _uid, 'avatar_url': url},
      onConflict: 'id',
    );

    return url;
  }

  // ─── Stats ────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getUserStats() async {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    try {
      final results = await Future.wait([
        _supabase.from('decks').select('id').eq('user_id', _uid),
        _supabase.from('flashcards').select('id, is_known').eq('user_id', _uid),
        _supabase.from('study_sessions')
            .select('duration_seconds, cards_reviewed, cards_correct')
            .eq('user_id', _uid)
            .gte('studied_at', weekStart.toIso8601String()),
        _supabase.from('study_sessions')
            .select('duration_seconds, cards_reviewed, cards_correct, studied_at')
            .eq('user_id', _uid)
            .order('studied_at', ascending: false),
      ]);

      final decks      = results[0] as List;
      final flashcards = results[1] as List;
      final weekSess   = results[2] as List;
      final allSess    = results[3] as List;

      int weekSecs = 0, weekCards = 0, totalRev = 0, totalCorr = 0;
      for (final s in weekSess) {
        weekSecs  += (s['duration_seconds'] as int? ?? 0);
        weekCards += (s['cards_reviewed']   as int? ?? 0);
      }
      for (final s in allSess) {
        totalRev  += (s['cards_reviewed'] as int? ?? 0);
        totalCorr += (s['cards_correct']  as int? ?? 0);
      }

      return {
        'deck_count':           decks.length,
        'total_cards':          flashcards.length,
        'mastered_cards':       flashcards.where((f) => f['is_known'] == true).length,
        'week_seconds':         weekSecs,
        'week_cards_reviewed':  weekCards,
        'total_cards_reviewed': totalRev,
        'avg_score': totalRev > 0 ? ((totalCorr / totalRev) * 100).round() : 0,
        'streak_days':          _calcStreak(allSess),
      };
    } catch (_) {
      // study_sessions may not exist yet — return safe defaults
      return {
        'deck_count': 0, 'total_cards': 0, 'mastered_cards': 0,
        'week_seconds': 0, 'week_cards_reviewed': 0,
        'total_cards_reviewed': 0, 'avg_score': 0, 'streak_days': 0,
      };
    }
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
    while (days.contains('${check.year}-${check.month}-${check.day}')) {
      streak++;
      check = check.subtract(const Duration(days: 1));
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

  Future<void> saveFlashcards(String deckId, List<Map<String, String>> cards) async {
    if (cards.isEmpty) return;
    final rows = cards.map((c) => {
      'deck_id':  deckId,
      'user_id':  _uid,
      'question': c['question'] ?? '',
      'answer':   c['answer']   ?? '',
    }).toList();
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
    await _supabase.from('flashcards')
        .update({'is_known': isKnown}).eq('id', cardId);
  }

  Future<void> deleteDeck(String deckId) async {
    await _supabase.from('decks')
        .delete().eq('id', deckId).eq('user_id', _uid);
  }
}