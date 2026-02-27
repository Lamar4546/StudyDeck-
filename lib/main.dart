import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:app_links/app_links.dart';
import 'screens/login_page.dart';
import 'services/auth_service.dart';
import 'services/gemini_service.dart';
import 'services/profile_service.dart';
import 'screens/humanizer_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://vwacesyoucqsezfgjfok.supabase.co',
    anonKey: 'sb_publishable_a8PjGTitVSPlSOBuu6zmtA_VsVlvSjq',
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );
  runApp(const StudyDeckApp());
}

final supabase = Supabase.instance.client;
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(ThemeMode.light);

// ─── Colours ──────────────────────────────────────────────────────────────────
const kPrimary   = Color(0xFF5B5BD6);
const kSecondary = Color(0xFFE54666);
const kTeal      = Color(0xFF12A594);
const kAmber     = Color(0xFFF76B15);
const kSurface   = Color(0xFFF9F9FB);
const kDarkBg    = Color(0xFF111113);
const kDarkCard  = Color(0xFF1C1C1F);

// ─── App ──────────────────────────────────────────────────────────────────────
class StudyDeckApp extends StatelessWidget {
  const StudyDeckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (_, mode, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'StudyDeck',
        themeMode: mode,
        theme: _light(),
        darkTheme: _dark(),
        home: const AuthGate(),
      ),
    );
  }

  ThemeData _light() => ThemeData(
    brightness: Brightness.light,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: kPrimary,
      brightness: Brightness.light,
    ).copyWith(primary: kPrimary, secondary: kSecondary, surface: kSurface),
    scaffoldBackgroundColor: kSurface,
    fontFamily: 'SF Pro Display',
    appBarTheme: const AppBarTheme(
      backgroundColor: kSurface,
      foregroundColor: Color(0xFF111113),
      elevation: 0,
      centerTitle: true,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        color: Color(0xFF111113),
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
  );

  ThemeData _dark() => ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: kPrimary,
      brightness: Brightness.dark,
    ).copyWith(primary: kPrimary, secondary: kSecondary, surface: kDarkCard),
    scaffoldBackgroundColor: kDarkBg,
    fontFamily: 'SF Pro Display',
    appBarTheme: const AppBarTheme(
      backgroundColor: kDarkBg,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
      ),
    ),
    cardTheme: CardThemeData(
      color: kDarkCard,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
  );
}

// ─── Auth Gate ────────────────────────────────────────────────────────────────
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  @override
  void initState() {
    super.initState();
    _initLinks();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _initLinks() async {
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null) await _handle(uri);
    } catch (_) {}
    _sub = _appLinks.uriLinkStream.listen(
          (uri) async => await _handle(uri),
      onError: (_) {},
    );
  }

  Future<void> _handle(Uri uri) async {
    if (!uri.toString().contains('io.supabase.studydeck')) return;
    try { await supabase.auth.getSessionFromUrl(uri); } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snap.data?.session != null ? const MainScreen() : const LoginPage();
      },
    );
  }
}

// ─── Main Screen — iOS-style bottom nav ──────────────────────────────────────
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _idx = 0;
  String? _avatarUrl;

  final _pages = const [
    HomeScreen(),
    FlashcardsScreen(),
    UploadScreen(),
    HumanizerScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    try {
      final p = await ProfileService().getProfile();
      if (mounted) setState(() => _avatarUrl = p['avatar_url']);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? kDarkCard : Colors.white;
    final border = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);

    return Scaffold(
      body: IndexedStack(index: _idx, children: _pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(top: BorderSide(color: border, width: 0.5)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                _navItem(0, Icons.house_rounded, Icons.house_rounded, 'Home'),
                _navItem(1, Icons.rectangle_outlined, Icons.rectangle_rounded, 'Cards'),
                _navItem(2, Icons.add_circle_outline_rounded, Icons.add_circle_rounded, 'Upload'),
                _navItem(3, Icons.auto_fix_high_outlined, Icons.auto_fix_high_rounded, 'AI'),
                _avatarNavItem(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, IconData activeIcon, String label) {
    final isActive = _idx == index;
    final color = isActive ? kPrimary : const Color(0xFF8E8E93);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _idx = index),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isActive ? activeIcon : icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                  fontSize: 10,
                  color: color,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  letterSpacing: -0.2,
                )),
          ],
        ),
      ),
    );
  }

  Widget _avatarNavItem() {
    final isActive = _idx == 4;
    final color = isActive ? kPrimary : const Color(0xFF8E8E93);

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _idx = 4),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isActive ? kPrimary : const Color(0xFF8E8E93),
                  width: isActive ? 2 : 1,
                ),
              ),
              child: ClipOval(
                child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                    ? Image.network(_avatarUrl!, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _defaultAvatar(color))
                    : _defaultAvatar(color),
              ),
            ),
            const SizedBox(height: 2),
            Text('Profile',
                style: TextStyle(
                  fontSize: 10,
                  color: color,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  letterSpacing: -0.2,
                )),
          ],
        ),
      ),
    );
  }

  Widget _defaultAvatar(Color color) => Container(
    color: color.withValues(alpha: 0.1),
    child: Icon(Icons.person_rounded, size: 16, color: color),
  );
}

// ─── Shared Widgets ───────────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final Color? color;
  const _Card({required this.child, this.padding, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? (isDark ? kDarkCard : Colors.white),
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12, offset: const Offset(0, 2)),
        ],
      ),
      child: child,
    );
  }
}

// ─── Home Screen ──────────────────────────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ps = ProfileService();
  Map<String, dynamic>? _stats;
  List<Map<String, dynamic>> _decks = [];
  String _username = '';
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        _ps.getProfile(), _ps.getUserStats(), _ps.getDecks()
      ]);
      if (mounted) setState(() {
        _username = (r[0] as Map)['username'] ?? 'Student';
        _stats = r[1] as Map<String, dynamic>;
        _decks = r[2] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  String _fmt(int s) {
    if (s == 0) return '0m';
    final h = s ~/ 3600; final m = (s % 3600) ~/ 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 120,
              backgroundColor: isDark ? kDarkBg : kSurface,
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                title: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Good ${_greeting()} 👋',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black45,
                          fontWeight: FontWeight.w400,
                        )),
                    Text(_username,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : kDarkBg,
                          letterSpacing: -0.5,
                        )),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList(delegate: SliverChildListDelegate([
                // Stats row
                Row(children: [
                  Expanded(child: _statTile(Icons.rectangle_rounded, 'Cards',
                      '${_stats?['total_cards'] ?? 0}', kPrimary)),
                  const SizedBox(width: 10),
                  Expanded(child: _statTile(Icons.timer_outlined, 'This Week',
                      _fmt(_stats?['week_seconds'] ?? 0), kSecondary)),
                  const SizedBox(width: 10),
                  Expanded(child: _statTile(Icons.local_fire_department_rounded,
                      'Streak', '${_stats?['streak_days'] ?? 0}d', kAmber)),
                ]),

                const SizedBox(height: 24),

                // Score banner
                _Card(
                  padding: const EdgeInsets.all(20),
                  color: kPrimary,
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Average Score', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text('${_stats?['avg_score'] ?? 0}%',
                          style: const TextStyle(color: Colors.white, fontSize: 36,
                              fontWeight: FontWeight.w700, letterSpacing: -1)),
                      const SizedBox(height: 8),
                      Text('${_stats?['mastered_cards'] ?? 0} cards mastered',
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ])),
                    Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.emoji_events_rounded,
                          color: Colors.white, size: 32),
                    ),
                  ]),
                ),

                const SizedBox(height: 24),

                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('Your Decks',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : kDarkBg, letterSpacing: -0.4)),
                ]),
                const SizedBox(height: 12),

                if (_decks.isEmpty)
                  _Card(
                    padding: const EdgeInsets.all(32),
                    child: Column(children: [
                      Icon(Icons.rectangle_outlined, size: 48, color: Colors.grey[300]),
                      const SizedBox(height: 12),
                      Text('No decks yet', style: TextStyle(color: Colors.grey[500], fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text('Tap Upload to create your first deck',
                          style: TextStyle(color: Colors.grey[400], fontSize: 13)),
                    ]),
                  )
                else
                  ..._decks.map((d) {
                    final count = (d['flashcards'] as List?)?.isNotEmpty == true
                        ? (d['flashcards'][0]['count'] ?? 0) : 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _Card(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(children: [
                          Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: kPrimary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.rectangle_rounded, color: kPrimary, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(d['title'] ?? 'Untitled',
                                style: TextStyle(fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white : kDarkBg, fontSize: 15)),
                            Text('$count cards',
                                style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 13)),
                          ])),
                          const Icon(Icons.chevron_right, color: Color(0xFF8E8E93), size: 20),
                        ]),
                      ),
                    );
                  }),
              ])),
            ),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'morning';
    if (h < 17) return 'afternoon';
    return 'evening';
  }

  Widget _statTile(IconData icon, String label, String value, Color color) {
    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
            color: color, letterSpacing: -0.5)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF8E8E93))),
      ]),
    );
  }
}

// ─── Flashcards Screen ────────────────────────────────────────────────────────
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key});
  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  final _ps = ProfileService();
  List<Map<String, dynamic>> _decks = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _ps.getDecks();
      if (mounted) setState(() { _decks = d; _loading = false; });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _decks.isEmpty
          ? _empty()
          : RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _decks.length,
          itemBuilder: (_, i) {
            final d = _decks[i];
            final count = (d['flashcards'] as List?)?.isNotEmpty == true
                ? (d['flashcards'][0]['count'] ?? 0) : 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Card(
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  leading: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [kPrimary, Color(0xFF7B74FF)]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.rectangle_rounded,
                        color: Colors.white, size: 22),
                  ),
                  title: Text(d['title'] ?? 'Untitled',
                      style: TextStyle(fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : kDarkBg)),
                  subtitle: Text('$count cards',
                      style: const TextStyle(color: Color(0xFF8E8E93),
                          fontSize: 13)),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: kPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Study',
                        style: TextStyle(color: kPrimary,
                            fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(
                      builder: (_) => StudyDeckPage(
                        deckId: d['id'],
                        deckTitle: d['title'] ?? 'Untitled',
                      ),
                    ));
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(
            color: kPrimary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.rectangle_outlined, color: kPrimary, size: 40),
        ),
        const SizedBox(height: 20),
        const Text('No flashcard decks yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text('Upload notes to generate your first deck',
            style: TextStyle(color: Color(0xFF8E8E93), fontSize: 14)),
      ]),
    );
  }
}

// ─── Study Deck Page ──────────────────────────────────────────────────────────
class StudyDeckPage extends StatefulWidget {
  final String deckId;
  final String deckTitle;
  const StudyDeckPage({super.key, required this.deckId, required this.deckTitle});
  @override
  State<StudyDeckPage> createState() => _StudyDeckPageState();
}

class _StudyDeckPageState extends State<StudyDeckPage> {
  final _ps = ProfileService();
  List<Map<String, dynamic>> _cards = [];
  int _current = 0;
  bool _flipped = false;
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final c = await _ps.getFlashcardsForDeck(widget.deckId);
      if (mounted) setState(() { _cards = c; _loading = false; });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.deckTitle),
        actions: [
          if (_cards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text('${_current + 1}/${_cards.length}',
                  style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14))),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cards.isEmpty
          ? const Center(child: Text('No cards in this deck'))
          : Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_current + 1) / _cards.length,
              backgroundColor: isDark ? Colors.white12 : Colors.black12,
              valueColor: const AlwaysStoppedAnimation(kPrimary),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 32),

          // Flashcard
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _flipped = !_flipped),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _flipped
                    ? _cardFace('Answer', _cards[_current]['answer'] ?? '',
                    kTeal, key: const ValueKey('back'))
                    : _cardFace('Question', _cards[_current]['question'] ?? '',
                    kPrimary, key: const ValueKey('front')),
              ),
            ),
          ),

          const SizedBox(height: 8),
          Text('Tap card to flip',
              style: TextStyle(color: Colors.grey[400], fontSize: 13)),
          const SizedBox(height: 24),

          // Navigation
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.close_rounded, color: kSecondary),
                label: const Text('Skip',
                    style: TextStyle(color: kSecondary)),
                onPressed: _current < _cards.length - 1
                    ? () => setState(() { _current++; _flipped = false; })
                    : null,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kSecondary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                icon: const Icon(Icons.check_rounded),
                label: const Text('Got it'),
                onPressed: () async {
                  await _ps.markCardKnown(_cards[_current]['id'], true);
                  if (_current < _cards.length - 1) {
                    setState(() { _current++; _flipped = false; });
                  } else {
                    _showDone();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: kTeal,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _cardFace(String label, String text, Color color, {Key? key}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.1),
              blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600,
                    fontSize: 13, letterSpacing: 0.5)),
          ),
          const SizedBox(height: 24),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : kDarkBg,
                height: 1.5,
              )),
        ],
      ),
    );
  }

  void _showDone() {
    showDialog(context: context, builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Deck Complete! 🎉',
          style: TextStyle(fontWeight: FontWeight.w700)),
      content: const Text('You\'ve gone through all cards in this deck.'),
      actions: [
        TextButton(onPressed: () {
          Navigator.pop(context);
          setState(() { _current = 0; _flipped = false; });
        }, child: const Text('Restart')),
        ElevatedButton(
            onPressed: () { Navigator.pop(context); Navigator.pop(context); },
            child: const Text('Done')),
      ],
    ));
  }
}

// ─── Upload Screen ────────────────────────────────────────────────────────────
class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});
  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _gemini = GeminiService();
  final _ps = ProfileService();
  String? _fileName;
  bool _busy = false;
  String _status = '';
  String? _summary;
  List<Map<String, String>> _cards = [];

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx', 'doc'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;

    final file = result.files.single;
    setState(() {
      _fileName = file.name;
      _busy = true;
      _status = 'Reading file...';
      _cards = [];
      _summary = null;
    });

    try {
      String text = '';
      final ext = file.extension?.toLowerCase() ?? '';

      if (ext == 'txt') {
        text = utf8.decode(file.bytes!);
      } else if (ext == 'pdf') {
        // Extract text from PDF bytes using basic extraction
        text = _extractTextFromBytes(file.bytes!, ext);
      } else if (ext == 'docx' || ext == 'doc') {
        text = _extractTextFromBytes(file.bytes!, ext);
      }

      if (text.trim().isEmpty) {
        throw Exception(
            'Could not extract text from this file. '
                'Please try a .txt file or copy-paste your notes instead.');
      }

      setState(() => _status = '✨ Generating flashcards with AI...');

      final results = await Future.wait([
        _gemini.summarizeNotes(text),
        _gemini.generateFlashcards(text),
      ]);

      setState(() {
        _summary = results[0] as String;
        _cards = results[1] as List<Map<String, String>>;
        _busy = false;
        _status = '';
      });
    } catch (e) {
      setState(() { _busy = false; _status = ''; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: kSecondary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ));
      }
    }
  }

  // Basic text extraction for PDF/DOCX (extracts readable ASCII strings)
  String _extractTextFromBytes(Uint8List bytes, String ext) {
    try {
      final raw = utf8.decode(bytes, allowMalformed: true);

      final matches = RegExp(r'[A-Za-z0-9 ]{5,}')
          .allMatches(raw)
          .map((m) => m.group(0)!)
          .toList();

      return matches.join(' ');
    } catch (_) {
      return '';
    }
  }
  Future<void> _save() async {
    if (_cards.isEmpty || _fileName == null) return;
    setState(() { _busy = true; _status = 'Saving deck...'; });
    try {
      final title = _fileName!
          .replaceAll(RegExp(r'\.(txt|pdf|docx|doc)$', caseSensitive: false), '')
          .replaceAll('_', ' ');
      final id = await _ps.createDeck(title);
      await _ps.saveFlashcards(id, _cards);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Deck saved! ✅'),
          backgroundColor: kTeal,
          behavior: SnackBarBehavior.floating,
        ));
        setState(() { _cards = []; _summary = null; _fileName = null; });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: kSecondary));
    } finally {
      if (mounted) setState(() { _busy = false; _status = ''; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Upload Notes')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Upload area
          GestureDetector(
            onTap: _busy ? null : _pick,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: isDark ? kDarkCard : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _fileName != null
                      ? kPrimary
                      : (isDark ? Colors.white12 : Colors.black12),
                  width: _fileName != null ? 1.5 : 1,
                ),
              ),
              child: Column(children: [
                Container(
                  width: 64, height: 64,
                  decoration: BoxDecoration(
                    color: kPrimary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.upload_file_rounded,
                      color: kPrimary, size: 32),
                ),
                const SizedBox(height: 16),
                Text(_fileName ?? 'Choose a file',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _fileName != null ? kPrimary
                          : (isDark ? Colors.white : kDarkBg),
                    )),
                const SizedBox(height: 6),
                Text('PDF, DOCX, or TXT supported',
                    style: TextStyle(fontSize: 13, color: Colors.grey[500])),
              ]),
            ),
          ),

          if (_busy) ...[
            const SizedBox(height: 24),
            _Card(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kPrimary),
                ),
                const SizedBox(width: 16),
                Text(_status, style: const TextStyle(fontWeight: FontWeight.w500)),
              ]),
            ),
          ],

          if (_summary != null) ...[
            const SizedBox(height: 24),
            Text('Summary', style: TextStyle(fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : kDarkBg)),
            const SizedBox(height: 10),
            _Card(
              padding: const EdgeInsets.all(16),
              child: Text(_summary!,
                  style: TextStyle(height: 1.6, fontSize: 14,
                      color: isDark ? Colors.white70 : Colors.black87)),
            ),
          ],

          if (_cards.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('${_cards.length} Flashcards',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : kDarkBg)),
              ElevatedButton(
                onPressed: _busy ? null : _save,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  textStyle: const TextStyle(fontSize: 14),
                ),
                child: const Text('Save Deck'),
              ),
            ]),
            const SizedBox(height: 10),
            ..._cards.asMap().entries.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Card(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Card ${e.key + 1}',
                      style: const TextStyle(color: kPrimary, fontSize: 12,
                          fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  Text('Q: ${e.value['question']}',
                      style: TextStyle(fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : kDarkBg)),
                  const SizedBox(height: 6),
                  Text('A: ${e.value['answer']}',
                      style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14)),
                ]),
              ),
            )),
          ],
        ]),
      ),
    );
  }
}


// ─── Profile Screen ───────────────────────────────────────────────────────────
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _ps = ProfileService();
  final _auth = AuthService();
  String _username = '';
  String _email = '';
  String _avatarUrl = '';
  bool _notifications = true;
  bool _loading = true;
  bool _uploadingAvatar = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _ps.getProfile();
      if (mounted) setState(() {
        _username = p['username'] ?? 'Student';
        _email = p['email'] ?? '';
        _avatarUrl = p['avatar_url'] ?? '';
        _notifications = p['notifications_enabled'] ?? true;
        _loading = false;
      });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (img == null) return;

    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await img.readAsBytes();
      final ext = img.path.split('.').last.toLowerCase();
      final url = await _ps.uploadAvatar(bytes, ext);
      setState(() { _avatarUrl = url; _uploadingAvatar = false; });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated ✅'),
              backgroundColor: kTeal));
    } catch (e) {
      setState(() => _uploadingAvatar = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'),
              backgroundColor: kSecondary));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SingleChildScrollView(
        child: Column(children: [
          // Avatar section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(children: [
              GestureDetector(
                onTap: _pickAvatar,
                child: Stack(children: [
                  Container(
                    width: 96, height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [kPrimary, Color(0xFF7B74FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: _uploadingAvatar
                        ? const CircularProgressIndicator(color: Colors.white)
                        : ClipOval(
                      child: _avatarUrl.isNotEmpty
                          ? Image.network(_avatarUrl, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _initials())
                          : _initials(),
                    ),
                  ),
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: kPrimary,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: isDark ? kDarkBg : kSurface, width: 2),
                      ),
                      child: const Icon(Icons.camera_alt_rounded,
                          color: Colors.white, size: 14),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Text(_username,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : kDarkBg)),
              const SizedBox(height: 4),
              Text(_email,
                  style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 14)),
            ]),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            child: Column(children: [
              // Account section
              _sectionLabel('Account', isDark),
              _Card(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  _tile(Icons.person_outline_rounded, 'Edit Profile', isDark,
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(
                          builder: (_) => EditProfilePage(
                            currentUsername: _username,
                            currentEmail: _email,
                            onSaved: (u, e) => setState(() {
                              _username = u; _email = e;
                            }),
                          ),
                        ));
                      }),
                  _divider(isDark),
                  _tile(Icons.lock_outline_rounded, 'Change Password', isDark,
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => const ChangePasswordPage()))),
                ]),
              ),

              const SizedBox(height: 16),
              _sectionLabel('Preferences', isDark),
              _Card(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  // Dark mode toggle
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Row(children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: kPrimary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                            color: kPrimary, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(isDark ? 'Light Mode' : 'Dark Mode',
                          style: TextStyle(fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white : kDarkBg))),
                      Switch.adaptive(
                        value: isDark,
                        activeColor: kPrimary,
                        onChanged: (v) => themeModeNotifier.value =
                        v ? ThemeMode.dark : ThemeMode.light,
                      ),
                    ]),
                  ),
                  _divider(isDark),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    child: Row(children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: kAmber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.notifications_outlined,
                            color: kAmber, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Notifications',
                          style: TextStyle(fontWeight: FontWeight.w500,
                              color: isDark ? Colors.white : kDarkBg))),
                      Switch.adaptive(
                        value: _notifications,
                        activeThumbColor: kPrimary,
                        onChanged: (v) async {
                          setState(() => _notifications = v);
                          await _ps.updateNotifications(v);
                        },
                      ),
                    ]),
                  ),
                ]),
              ),

              const SizedBox(height: 16),
              _sectionLabel('Support', isDark),
              _Card(
                padding: EdgeInsets.zero,
                child: _tile(Icons.help_outline_rounded, 'Help & Support',
                    isDark, onTap: () {}),
              ),

              const SizedBox(height: 32),

              // Sign out
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () async {
                    await _auth.signOut();
                    if (context.mounted) {
                      Navigator.pushReplacement(context, MaterialPageRoute(
                          builder: (_) => const LoginPage()));
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kSecondary),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Sign Out',
                      style: TextStyle(color: kSecondary,
                          fontWeight: FontWeight.w600, fontSize: 16)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _initials() => Center(
    child: Text(
      _username.isNotEmpty ? _username[0].toUpperCase() : 'S',
      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700,
          color: Colors.white),
    ),
  );

  Widget _sectionLabel(String text, bool isDark) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(text.toUpperCase(),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: Color(0xFF8E8E93), letterSpacing: 0.5)),
    ),
  );

  Widget _tile(IconData icon, String title, bool isDark,
      {required VoidCallback onTap}) {
    return ListTile(
      leading: Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: kPrimary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: kPrimary, size: 18),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : kDarkBg)),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFF8E8E93), size: 18),
      onTap: onTap,
    );
  }

  Widget _divider(bool isDark) => Divider(
    height: 0, indent: 60,
    color: isDark ? Colors.white12 : Colors.black38,
  );
}

// ─── Edit Profile Page ────────────────────────────────────────────────────────
class EditProfilePage extends StatefulWidget {
  final String currentUsername;
  final String currentEmail;
  final Function(String, String) onSaved;
  const EditProfilePage({super.key, required this.currentUsername,
    required this.currentEmail, required this.onSaved});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _u;
  late final TextEditingController _e;
  final _ps = ProfileService();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _u = TextEditingController(text: widget.currentUsername);
    _e = TextEditingController(text: widget.currentEmail);
  }

  @override
  void dispose() { _u.dispose(); _e.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      if (_u.text.trim() != widget.currentUsername) await _ps.updateUsername(_u.text.trim());
      if (_e.text.trim() != widget.currentEmail) await _ps.updateEmail(_e.text.trim());
      widget.onSaved(_u.text.trim(), _e.text.trim());
      if (mounted) { Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated ✅'), backgroundColor: kTeal)); }
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: kSecondary));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 12),
          _field(_u, 'Username', Icons.person_outline_rounded),
          const SizedBox(height: 14),
          _field(_e, 'Email', Icons.email_outlined,
              type: TextInputType.emailAddress),
          const SizedBox(height: 32),
          SizedBox(width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _save,
                child: _loading
                    ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Changes'),
              )),
        ]),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon,
      {TextInputType type = TextInputType.text}) {
    return TextField(
      controller: c, keyboardType: type,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: kPrimary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kPrimary, width: 2)),
      ),
    );
  }
}

// ─── Change Password Page ─────────────────────────────────────────────────────
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _n = TextEditingController();
  final _c = TextEditingController();
  final _ps = ProfileService();
  bool _loading = false, _on = true, _oc = true;

  @override
  void dispose() { _n.dispose(); _c.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_n.text != _c.text) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Passwords do not match'),
              backgroundColor: kSecondary)); return;
    }
    if (_n.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Minimum 6 characters'),
              backgroundColor: kSecondary)); return;
    }
    setState(() => _loading = true);
    try {
      await _ps.updatePassword(_n.text);
      if (mounted) { Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed ✅'),
              backgroundColor: kTeal)); }
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: kSecondary));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change Password')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 12),
          _passField(_n, 'New Password', _on, () => setState(() => _on = !_on)),
          const SizedBox(height: 14),
          _passField(_c, 'Confirm Password', _oc, () => setState(() => _oc = !_oc)),
          const SizedBox(height: 32),
          SizedBox(width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Change Password'),
              )),
        ]),
      ),
    );
  }

  Widget _passField(TextEditingController c, String label,
      bool obscure, VoidCallback toggle) {
    return TextField(
      controller: c, obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded, color: kPrimary),
        suffixIcon: IconButton(
            icon: Icon(obscure ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            onPressed: toggle),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: kPrimary, width: 2)),
      ),
    );
  }
}