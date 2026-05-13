import 'package:supabase_flutter/supabase_flutter.dart';

class SocialService {
  final _db = Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;

  // ─── Discover shared decks ────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getDiscoverDecks({
    String? subject,
    String? search,
    int limit = 20,
    int offset = 0,
  }) async {
    // Build query — filter by subject if provided
    final List<dynamic> data;
    if (subject != null && subject != 'All') {
      data = await _db
          .from('shared_decks')
          .select('''
            id, deck_id, owner_username, description, subject,
            clone_count, like_count, shared_at,
            decks!inner(title, flashcards(count))
          ''')
          .eq('is_public', true)
          .eq('subject', subject)
          .order('like_count', ascending: false)
          .range(offset, offset + limit - 1);
    } else {
      data = await _db
          .from('shared_decks')
          .select('''
            id, deck_id, owner_username, description, subject,
            clone_count, like_count, shared_at,
            decks!inner(title, flashcards(count))
          ''')
          .eq('is_public', true)
          .order('like_count', ascending: false)
          .range(offset, offset + limit - 1);
    }

    // Filter by search client-side for simplicity
    if (search != null && search.isNotEmpty) {
      final s = search.toLowerCase();
      return (data).where((d) {
        final title = (d['decks']?['title'] ?? '').toString().toLowerCase();
        final owner = (d['owner_username'] ?? '').toString().toLowerCase();
        final desc = (d['description'] ?? '').toString().toLowerCase();
        return title.contains(s) || owner.contains(s) || desc.contains(s);
      }).map((e) => Map<String, dynamic>.from(e)).toList();
    }

    return List<Map<String, dynamic>>.from(data);
  }

  // ─── Share a deck ─────────────────────────────────────────────────────────

  Future<void> shareDeck({
    required String deckId,
    required String ownerUsername,
    required String description,
    required String subject,
  }) async {
    // Check not already shared
    final existing = await _db
        .from('shared_decks')
        .select('id')
        .eq('deck_id', deckId)
        .eq('owner_id', _uid)
        .maybeSingle();

    if (existing != null) {
      // Update existing share
      await _db.from('shared_decks').update({
        'description': description,
        'subject': subject,
        'is_public': true,
      }).eq('id', existing['id']);
      return;
    }

    await _db.from('shared_decks').insert({
      'deck_id': deckId,
      'owner_id': _uid,
      'owner_username': ownerUsername,
      'description': description,
      'subject': subject,
    });
  }

  Future<void> unshare(String sharedDeckId) async {
    await _db.from('shared_decks')
        .delete()
        .eq('id', sharedDeckId)
        .eq('owner_id', _uid);
  }

  // ─── Clone a shared deck ──────────────────────────────────────────────────

  Future<String> cloneDeck(String sharedDeckId) async {
    final result = await _db.rpc(
      'clone_shared_deck',
      params: {'p_shared_deck_id': sharedDeckId},
    );
    return result.toString();
  }

  // ─── Likes ────────────────────────────────────────────────────────────────

  Future<bool> toggleLike(String sharedDeckId) async {
    final existing = await _db
        .from('deck_likes')
        .select('id')
        .eq('shared_deck_id', sharedDeckId)
        .eq('user_id', _uid)
        .maybeSingle();

    if (existing != null) {
      await _db.from('deck_likes').delete().eq('id', existing['id']);
      await _db.from('shared_decks').update(
          {'like_count': _db.rpc('decrement', params: {'x': 1})})
          .eq('id', sharedDeckId);
      return false; // unliked
    } else {
      await _db.from('deck_likes').insert({
        'shared_deck_id': sharedDeckId,
        'user_id': _uid,
      });
      // Increment like count
      await _db.rpc('increment_like', params: {'deck_id': sharedDeckId});
      return true; // liked
    }
  }

  Future<Set<String>> getLikedDeckIds() async {
    final data = await _db
        .from('deck_likes')
        .select('shared_deck_id')
        .eq('user_id', _uid);
    return (data as List)
        .map((d) => d['shared_deck_id'].toString())
        .toSet();
  }

  // ─── Check if user already shared a deck ─────────────────────────────────

  Future<Map<String, dynamic>?> getMySharedDeck(String deckId) async {
    return await _db
        .from('shared_decks')
        .select()
        .eq('deck_id', deckId)
        .eq('owner_id', _uid)
        .maybeSingle();
  }

  // ─── Notifications ────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final data = await _db
        .from('user_notifications')
        .select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false)
        .limit(50);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<int> getUnreadCount() async {
    final data = await _db
        .from('user_notifications')
        .select('id')
        .eq('user_id', _uid)
        .eq('is_read', false);
    return (data as List).length;
  }

  Future<void> markAllRead() async {
    await _db
        .from('user_notifications')
        .update({'is_read': true})
        .eq('user_id', _uid);
  }
}