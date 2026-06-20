import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/colors.dart';

// ─── Main Social Screen ───────────────────────────────────────────────────────
class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key});
  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: kPrimary,
          labelColor: kPrimary,
          unselectedLabelColor: const Color(0xFF8E8E93),
          indicatorWeight: 2,
          tabs: const [
            Tab(text: 'Discover'),
            Tab(text: 'My Shared'),
            Tab(text: 'Import'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [_DiscoverTab(), _MySharedTab(), _ImportTab()],
      ),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────
final _db = Supabase.instance.client;

String? get _uid => _db.auth.currentUser?.id;

void _snack(BuildContext ctx, String msg, Color color) {
  if (!ctx.mounted) return;
  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: color,
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ));
}

// ─── Discover Tab ─────────────────────────────────────────────────────────────
class _DiscoverTab extends StatefulWidget {
  const _DiscoverTab();
  @override
  State<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends State<_DiscoverTab> {
  List<Map<String, dynamic>> _decks = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _db
          .from('shared_decks')
          .select('id, title, description, share_code, clone_count, owner_id, '
          'profiles!owner_id(username, avatar_url)')
          .eq('is_public', true)
          .order('clone_count', ascending: false)
          .limit(50);
      if (mounted) {
        setState(() {
          _decks = List<Map<String, dynamic>>.from(data);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(context, 'Could not load decks: $e', kSecondary);
      }
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_q.isEmpty) return _decks;
    final q = _q.toLowerCase();
    return _decks.where((d) {
      final title = (d['title'] ?? '').toString().toLowerCase();
      final owner =
      ((d['profiles'] as Map?)?['username'] ?? '').toString().toLowerCase();
      final desc = (d['description'] ?? '').toString().toLowerCase();
      return title.contains(q) || owner.contains(q) || desc.contains(q);
    }).toList();
  }

  Future<void> _import(Map<String, dynamic> deck) async {
    final uid = _uid;
    if (uid == null) {
      _snack(context, 'Please sign in again', kSecondary);
      return;
    }
    if (deck['owner_id'] == uid) {
      _snack(context, 'This is your own deck', kSecondary);
      return;
    }
    final code = (deck['share_code'] ?? '').toString();
    if (code.isEmpty) {
      _snack(context, 'This deck has no share code yet', kSecondary);
      return;
    }
    try {
      await _db.rpc('clone_shared_deck', params: {'p_share_code': code});
      if (mounted) {
        _snack(context, 'Imported "${deck['title']}" ✅', kTeal);
        _load();
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().contains('own deck')
            ? 'You cannot import your own deck'
            : 'Import failed: $e';
        _snack(context, msg, kSecondary);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(children: [
      // Search bar
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDark ? Colors.white10 : Colors.black12),
          ),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
              hintText: 'Search decks or users...',
              prefixIcon:
              Icon(Icons.search_rounded, color: Color(0xFF8E8E93)),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ),

      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _filtered.isEmpty
            ? Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.explore_outlined,
                  size: 56,
                  color: Colors.grey.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              const Text('No decks shared yet',
                  style: TextStyle(
                      fontSize: 16, color: Color(0xFF8E8E93))),
              const SizedBox(height: 8),
              const Text('Go to "My Shared" to share your first deck!',
                  style: TextStyle(
                      fontSize: 13, color: Color(0xFF8E8E93))),
            ],
          ),
        )
            : RefreshIndicator(
          onRefresh: _load,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: _filtered.length,
            itemBuilder: (_, i) =>
                _deckCard(_filtered[i], isDark),
          ),
        ),
      ),
    ]);
  }

  Widget _deckCard(Map<String, dynamic> d, bool isDark) {
    final uid = _uid;
    final owner = (d['profiles'] as Map?) ?? {};
    final title = (d['title'] ?? 'Untitled').toString();
    final desc = (d['description'] ?? '').toString();
    final code = (d['share_code'] ?? '').toString();
    final clones = d['clone_count'] ?? 0;
    final isOwn = uid != null && d['owner_id'] == uid;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? []
            : [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [kPrimary, Color(0xFF7B74FF)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.style_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF111113))),
                  Text('by ${owner['username'] ?? 'Unknown'}',
                      style: const TextStyle(
                          color: Color(0xFF8E8E93), fontSize: 12)),
                ]),
          ),
          if (code.isNotEmpty) _badge(Icons.tag_rounded, code, kTeal),
        ]),

        if (desc.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? Colors.white70 : Colors.black54)),
        ],

        const SizedBox(height: 12),
        Row(children: [
          _badge(Icons.download_rounded, '$clones imports', kPrimary),
          const Spacer(),
          if (!isOwn)
            ElevatedButton(
              onPressed: () => _import(d),
              style: ElevatedButton.styleFrom(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(fontSize: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Import'),
            )
          else
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: kTeal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: const Text('Yours',
                  style: TextStyle(
                      color: kTeal,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ),
        ]),
      ]),
    );
  }

  Widget _badge(IconData icon, String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: color, size: 12),
      const SizedBox(width: 4),
      Text(text,
          style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600)),
    ]),
  );
}

// ─── My Shared Tab ────────────────────────────────────────────────────────────
class _MySharedTab extends StatefulWidget {
  const _MySharedTab();
  @override
  State<_MySharedTab> createState() => _MySharedTabState();
}

class _MySharedTabState extends State<_MySharedTab> {
  List<Map<String, dynamic>> _shared = [], _myDecks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) return;
    setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _db
            .from('shared_decks')
            .select()
            .eq('owner_id', uid)
            .order('created_at', ascending: false),
        _db
            .from('decks')
            .select('id, title')
            .eq('user_id', uid)
            .order('created_at', ascending: false),
      ]);
      if (mounted) {
        setState(() {
          _shared = List<Map<String, dynamic>>.from(r[0]);
          _myDecks = List<Map<String, dynamic>>.from(r[1]);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(context, 'Could not load your shared decks', kSecondary);
      }
    }
  }

  Future<void> _share(Map<String, dynamic> deck) async {
    final uid = _uid;
    if (uid == null) {
      _snack(context, 'Please sign in again', kSecondary);
      return;
    }

    // Prevent duplicate shares
    final isAlreadyShared = _shared.any((s) => s['deck_id'] == deck['id']);
    if (isAlreadyShared) {
      _snack(context, 'This deck is already shared', kTeal);
      return;
    }

    final descCtrl = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          title: Text('Share "${deck['title']}"',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Makes your deck discoverable by the community.',
                style:
                TextStyle(color: Color(0xFF8E8E93), fontSize: 13)),
            const SizedBox(height: 14),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              maxLength: 200,
              decoration: InputDecoration(
                hintText: 'Description (optional)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Share')),
          ],
        ),
      );

      if (ok != true) return;

      final profile = await _db
          .from('profiles')
          .select('username')
          .eq('id', uid)
          .maybeSingle();
      final username = profile?['username'] ?? 'Student';

      await _db.from('shared_decks').insert({
        'deck_id': deck['id'],
        'owner_id': uid,
        'owner_username': username,
        'title': deck['title'],
        'description': descCtrl.text.trim(),
        'is_public': true,
      });

      if (mounted) {
        _snack(context, 'Deck shared! 🌍', kTeal);
        _load();
      }
    } catch (e) {
      if (mounted) _snack(context, 'Share failed: $e', kSecondary);
    } finally {
      descCtrl.dispose();
    }
  }

  Future<void> _unshare(String sharedId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Unshare deck?'),
        content: const Text(
            'Others will no longer be able to find or import it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: kSecondary),
              child: const Text('Unshare')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _db.from('shared_decks').delete().eq('id', sharedId);
      if (mounted) _load();
    } catch (e) {
      if (mounted) _snack(context, 'Unshare failed: $e', kSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          // Currently shared decks
          if (_shared.isNotEmpty) ...[
            _sectionLabel('Currently Shared'),
            const SizedBox(height: 10),
            ..._shared.map((s) => _sharedCard(s, isDark)),
            const SizedBox(height: 20),
          ],

          // Share a deck
          _sectionLabel('Share a Deck'),
          const SizedBox(height: 10),

          if (_myDecks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                  child: Text('Create some decks first!',
                      style: TextStyle(color: Color(0xFF8E8E93)))),
            )
          else
            ..._myDecks.map((d) {
              final isShared =
              _shared.any((s) => s['deck_id'] == d['id']);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: isDark ? kDarkCard : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: kPrimary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.style_rounded,
                        color: kPrimary, size: 20),
                  ),
                  title: Text(
                    d['title'] ?? '',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? Colors.white
                            : const Color(0xFF111113)),
                  ),
                  trailing: isShared
                      ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: kTeal.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12)),
                      child: const Text('Shared',
                          style: TextStyle(
                              color: kTeal,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)))
                      : ElevatedButton(
                      onPressed: () => _share(d),
                      style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          textStyle: const TextStyle(fontSize: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(10))),
                      child: const Text('Share')),
                ),
              );
            }),
        ]),
      ),
    );
  }

  Widget _sharedCard(Map<String, dynamic> s, bool isDark) {
    final code = (s['share_code'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kTeal.withValues(alpha: 0.25)),
      ),
      child:
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(s['title'] ?? '',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? Colors.white
                          : const Color(0xFF111113)))),
          IconButton(
            icon: const Icon(Icons.link_off_rounded,
                color: kSecondary, size: 20),
            tooltip: 'Unshare',
            onPressed: () => _unshare(s['id']),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          GestureDetector(
            onTap: code.isEmpty
                ? null
                : () {
              Clipboard.setData(ClipboardData(text: code));
              _snack(context,
                  'Code copied! Share it with friends 📋', kTeal);
            },
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: kTeal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.tag_rounded, color: kTeal, size: 14),
                const SizedBox(width: 4),
                Text(
                  code.isEmpty ? 'Generating...' : code,
                  style: const TextStyle(
                      color: kTeal,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: 2),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.copy_rounded, color: kTeal, size: 13),
              ]),
            ),
          ),
          const Spacer(),
          Text('${s['clone_count'] ?? 0} imports',
              style: const TextStyle(
                  color: Color(0xFF8E8E93), fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget _sectionLabel(String t) => Text(t.toUpperCase(),
      style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF8E8E93),
          letterSpacing: 0.6));
}

// ─── Import Tab ───────────────────────────────────────────────────────────────
class _ImportTab extends StatefulWidget {
  const _ImportTab();
  @override
  State<_ImportTab> createState() => _ImportTabState();
}

class _ImportTabState extends State<_ImportTab> {
  final _ctrl = TextEditingController();
  bool _searching = false, _importing = false;
  Map<String, dynamic>? _found;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final code = _ctrl.text.trim().toUpperCase();
    if (code.isEmpty) return;
    if (code.length != 8) {
      _snack(context, 'Code must be exactly 8 characters', kSecondary);
      return;
    }
    setState(() {
      _searching = true;
      _found = null;
    });
    try {
      final d = await _db
          .from('shared_decks')
          .select('*, profiles!owner_id(username)')
          .eq('share_code', code)
          .eq('is_public', true)
          .maybeSingle();
      if (mounted) {
        setState(() {
          _found = d;
          _searching = false;
        });
        if (d == null) _snack(context, 'No deck found with that code', kSecondary);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _searching = false);
        _snack(context, 'Search failed: $e', kSecondary);
      }
    }
  }

  Future<void> _doImport() async {
    if (_found == null) return;
    final uid = _uid;
    if (uid == null) {
      _snack(context, 'Please sign in again', kSecondary);
      return;
    }
    if (_found!['owner_id'] == uid) {
      _snack(context, 'You cannot import your own deck', kSecondary);
      return;
    }
    setState(() => _importing = true);
    try {
      await _db.rpc('clone_shared_deck',
          params: {'p_share_code': _found!['share_code']});
      if (mounted) {
        _snack(context, 'Imported "${_found!['title']}" ✅', kTeal);
        setState(() {
          _found = null;
          _ctrl.clear();
        });
      }
    } catch (e) {
      if (mounted) _snack(context, 'Import failed: $e', kSecondary);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const SizedBox(height: 24),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
              color: kAmber.withValues(alpha: 0.1),
              shape: BoxShape.circle),
          child: const Icon(Icons.qr_code_rounded, color: kAmber, size: 36),
        ),
        const SizedBox(height: 20),
        const Text('Import a Deck',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5)),
        const SizedBox(height: 8),
        const Text('Enter the 8-character share code\nfrom another student',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Color(0xFF8E8E93), fontSize: 14, height: 1.5)),
        const SizedBox(height: 32),

        // Code input
        Container(
          decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: isDark ? Colors.white12 : Colors.black12),
          ),
          child: TextField(
            controller: _ctrl,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            maxLength: 8,
            onChanged: (v) {
              // Force uppercase on paste
              final upper = v.toUpperCase();
              if (v != upper) {
                _ctrl.value = _ctrl.value.copyWith(text: upper);
              }
              if (_found != null) setState(() => _found = null);
            },
            onSubmitted: (_) => _search(),
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: 6),
            decoration: const InputDecoration(
              hintText: 'ABCD1234',
              counterText: '',
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(20),
              hintStyle: TextStyle(
                  fontSize: 24,
                  letterSpacing: 6,
                  color: Color(0xFF8E8E93)),
            ),
          ),
        ),

        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _searching ? null : _search,
            child: _searching
                ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
                : const Text('Find Deck',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),

        // Result card
        if (_found != null) ...[
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? kDarkCard : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: kPrimary.withValues(alpha: 0.3), width: 1.5),
            ),
            child: Column(children: [
              const Icon(Icons.check_circle_rounded,
                  color: kTeal, size: 36),
              const SizedBox(height: 12),
              Text(_found!['title'] ?? 'Untitled',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                  'by ${(_found!['profiles'] as Map?)?['username'] ?? 'Unknown'}',
                  style:
                  const TextStyle(color: Color(0xFF8E8E93))),
              if ((_found!['description'] ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_found!['description'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Color(0xFF8E8E93),
                        fontSize: 13,
                        height: 1.4)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _importing ? null : _doImport,
                  style:
                  ElevatedButton.styleFrom(backgroundColor: kTeal),
                  child: _importing
                      ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                      : const Text('Add to My Decks',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                ),
              ),
            ]),
          ),
        ],

        const SizedBox(height: 40),
      ]),
    );
  }
}