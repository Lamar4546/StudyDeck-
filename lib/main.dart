import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:app_links/app_links.dart';

import 'screens/flashcard_screen.dart';

import 'screens/login_page.dart';
import 'screens/humanizer_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/social_screen.dart';
import 'screens/upload_screen.dart'; // provides GenerateFlashcardsPage via typedef
import 'screens/help_support_page.dart';
import 'services/auth_service.dart';
import 'services/profile_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  runApp(const StudyDeckApp());
}

final supabase = Supabase.instance.client;
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(ThemeMode.light);

// ─── Colour tokens ────────────────────────────────────────────────────────────
const kPrimary   = Color(0xFF5B5BD6);
const kSecondary = Color(0xFFE54666);
const kTeal      = Color(0xFF12A594);
const kAmber     = Color(0xFFF76B15);
const kSurface   = Color(0xFFF9F9FB);
const kDarkBg    = Color(0xFF111113);
const kDarkCard  = Color(0xFF1C1C1F);

// ─── App root ─────────────────────────────────────────────────────────────────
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
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        home: const AuthGate(),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kPrimary,
        brightness: brightness,
      ).copyWith(
        primary: kPrimary,
        secondary: kSecondary,
        surface: isDark ? kDarkCard : kSurface,
      ),
      scaffoldBackgroundColor: isDark ? kDarkBg : kSurface,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? kDarkBg : kSurface,
        foregroundColor: isDark ? Colors.white : kDarkBg,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : kDarkBg,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? kDarkCard : Colors.white,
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
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? kDarkCard : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kPrimary, width: 2),
        ),
      ),
    );
  }
}

// ─── Auth gate with deep link handling ───────────────────────────────────────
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
      if (uri != null) await _handleUri(uri);
    } catch (_) {}
    _sub = _appLinks.uriLinkStream.listen(
          (uri) async => await _handleUri(uri),
      onError: (_) {},
    );
  }

  Future<void> _handleUri(Uri uri) async {
    if (!uri.toString().contains('io.supabase.studydeck')) return;
    try {
      await supabase.auth.getSessionFromUrl(uri);
    } catch (e, st) {
      debugPrint('Error: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.data?.session != null) return const MainScreen();
        return const LoginPage();
      },
    );
  }
}

// ─── Main screen — clean iOS-style bottom nav ─────────────────────────────────
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _idx = 0;
  String? _avatarUrl;
  final _notesKey = GlobalKey<NotesScreenState>();

  // 6 screens: 0=Home, 1=Notes, 2=Cards, 3=Social, 4=Humanize, 5=Profile
  late final _pages = [
    const HomeScreen(),
    NotesScreen(key: _notesKey),
    const GenerateFlashcardsPage(),
    const SocialScreen(),
    const HumanizerScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    try {
      final p = await ProfileService().getProfile();
      if (mounted) setState(() => _avatarUrl = p['avatar_url'] ?? '');
    } catch (e, st) {
      debugPrint('Error: $e\n$st');
    }
  }

  // Nav items: 5 tabs + avatar = 6 total
  // Indices: 0=Home, 1=Notes, 2=Cards, 3=Social, 4=Humanize, 5=Profile(avatar)
  static const _navItems = [
    (Icons.house_outlined,      Icons.house_rounded,      'Home'),
    (Icons.edit_note_outlined,  Icons.edit_note_rounded,  'Notes'),
    (Icons.rectangle_outlined,  Icons.rectangle_rounded,  'Cards'),
    (Icons.explore_outlined,    Icons.explore_rounded,    'Social'),
    (Icons.auto_fix_high_outlined, Icons.auto_fix_high_rounded, 'AI'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? kDarkCard : Colors.white;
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
                // First 5 standard tabs
                ..._navItems.asMap().entries.map((e) => _navTab(
                  index: e.key,
                  icon: e.value.$1,
                  activeIcon: e.value.$2,
                  label: e.value.$3,
                )),
                // Profile tab with avatar
                _avatarTab(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navTab({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final active = _idx == index;
    final color  = active ? kPrimary : const Color(0xFF8E8E93);
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _idx = index);
          // Reload notes when switching to Notes tab
          if (index == 1) _notesKey.currentState?.reload();
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(active ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(
              fontSize: 9.5,
              color: color,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              letterSpacing: -0.2,
            )),
          ],
        ),
      ),
    );
  }

  Widget _avatarTab() {
    final active = _idx == 5;
    final color  = active ? kPrimary : const Color(0xFF8E8E93);
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _idx = 5),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 24, height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: active ? 2 : 1),
              ),
              child: ClipOval(
                child: _avatarUrl != null && _avatarUrl!.isNotEmpty
                    ? Image.network(_avatarUrl!, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _defaultAvatar(color))
                    : _defaultAvatar(color),
              ),
            ),
            const SizedBox(height: 2),
            Text('Profile', style: TextStyle(
              fontSize: 9.5,
              color: color,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              letterSpacing: -0.2,
            )),
          ],
        ),
      ),
    );
  }

  Widget _defaultAvatar(Color color) => Container(
    color: color.withValues(alpha: 0.1),
    child: Icon(Icons.person_rounded, size: 14, color: color),
  );
}

// ─── Shared card widget ───────────────────────────────────────────────────────
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final Color? color;
  const AppCard({super.key, required this.child, this.padding, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? (isDark ? kDarkCard : Colors.white),
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark ? [] : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12, offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─── Home screen ──────────────────────────────────────────────────────────────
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
      final results = await Future.wait([
        _ps.getProfile(), _ps.getUserStats(), _ps.getDecks(),
      ]);
      if (!mounted) return;
      setState(() {
        _username = (results[0] as Map)['username'] ?? 'Student';
        _stats    = results[1] as Map<String, dynamic>;
        _decks    = results[2] as List<Map<String, dynamic>>;
        _loading  = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtTime(int s) {
    if (s == 0) return '0m';
    final h = s ~/ 3600; final m = (s % 3600) ~/ 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'morning';
    if (h < 17) return 'afternoon';
    return 'evening';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(slivers: [
          // Collapsible header
          SliverAppBar(
            pinned: true, expandedHeight: 110,
            backgroundColor: isDark ? kDarkBg : kSurface,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Good ${_greeting()} 👋', style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white54 : Colors.black45,
                    fontWeight: FontWeight.w400,
                  )),
                  Text(_username, style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : kDarkBg,
                    letterSpacing: -0.5,
                  )),
                ],
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            sliver: SliverList(delegate: SliverChildListDelegate([

              // ── Stat row ──
              Row(children: [
                Expanded(child: _statTile(Icons.style_rounded,
                    '${_stats?['total_cards'] ?? 0}', 'Cards', kPrimary)),
                const SizedBox(width: 10),
                Expanded(child: _statTile(Icons.timer_outlined,
                    _fmtTime(_stats?['week_seconds'] ?? 0), 'This Week', kSecondary)),
                const SizedBox(width: 10),
                Expanded(child: _statTile(Icons.local_fire_department_rounded,
                    '${_stats?['streak_days'] ?? 0}d', 'Streak', kAmber)),
              ]),

              const SizedBox(height: 16),

              // ── Score banner ──
              AppCard(
                padding: const EdgeInsets.all(20),
                color: kPrimary,
                child: Row(children: [
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Average Score',
                          style: TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text('${_stats?['avg_score'] ?? 0}%', style: const TextStyle(
                        color: Colors.white, fontSize: 34,
                        fontWeight: FontWeight.w800, letterSpacing: -1,
                      )),
                      const SizedBox(height: 6),
                      Text('${_stats?['mastered_cards'] ?? 0} cards mastered',
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  )),
                  Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.emoji_events_rounded,
                        color: Colors.white, size: 28),
                  ),
                ]),
              ),

              const SizedBox(height: 24),

              // ── Quick actions ──
              Text('Quick Actions', style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : kDarkBg, letterSpacing: -0.3,
              )),
              const SizedBox(height: 12),
              Row(children: [
                _quickAction(Icons.auto_awesome_rounded, 'Generate\nCards', kPrimary,
                        () => _goToTab(2)),
                const SizedBox(width: 10),
                _quickAction(Icons.edit_note_rounded, 'Write\nNotes', kTeal,
                        () => _goToTab(1)),
                const SizedBox(width: 10),
                _quickAction(Icons.people_rounded, 'Social', kSecondary,
                        () => _goToTab(3)),
                const SizedBox(width: 10),
                _quickAction(Icons.auto_fix_high_rounded, 'Humanize\nAI', kAmber,
                        () => _goToTab(4)),
              ]),

              const SizedBox(height: 24),

              // ── Decks ──
              Text('Your Decks', style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : kDarkBg, letterSpacing: -0.3,
              )),
              const SizedBox(height: 12),

              if (_decks.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(28),
                  child: Column(children: [
                    Icon(Icons.style_outlined, size: 44, color: Colors.grey[300]),
                    const SizedBox(height: 12),
                    Text('No decks yet',
                        style: TextStyle(color: Colors.grey[500],
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text('Tap Generate Cards to create your first deck',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[400], fontSize: 13)),
                  ]),
                )
              else
                ..._decks.take(5).map((d) {
                  final count = (d['flashcards'] as List?)?.isNotEmpty == true
                      ? (d['flashcards'][0]['count'] ?? 0) : 0;
                  return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => FlashcardScreen(
                            deckId: d['id'].toString(),
                            deckTitle: d['title'] ?? 'Untitled',
                          ),
                        )),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(children: [
                        Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(
                            color: kPrimary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.style_rounded,
                              color: kPrimary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d['title'] ?? 'Untitled', style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : kDarkBg,
                              fontSize: 14,
                            )),
                            Text('$count cards', style: const TextStyle(
                                color: Color(0xFF8E8E93), fontSize: 12)),
                          ],
                        )),
                        const Icon(Icons.chevron_right,
                            color: Color(0xFF8E8E93), size: 18),
                      ]),
                    ),
                      ),
                  );
                }),
            ])),
          ),
        ]),
      ),
    );
  }

  void _goToTab(int i) {
    final state = context.findAncestorStateOfType<_MainScreenState>();
    state?.setState(() => state._idx = i);
  }

  Widget _statTile(IconData icon, String value, String label, Color color) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w800,
          color: color, letterSpacing: -0.5,
        )),
        const SizedBox(height: 1),
        Text(label, style: const TextStyle(
            fontSize: 10, color: Color(0xFF8E8E93))),
      ]),
    );
  }

  Widget _quickAction(IconData icon, String label, Color color, VoidCallback onTap) {
    return Expanded(child: GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(
            fontSize: 10.5, fontWeight: FontWeight.w600,
            color: Color(0xFF8E8E93),
          )),
        ]),
      ),
    ));
  }
}

// ─── Profile screen ───────────────────────────────────────────────────────────
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _ps   = ProfileService();
  final _auth = AuthService();
  String _username      = '';
  String _email         = '';
  String _avatarUrl     = '';
  bool   _notifications = true;
  bool   _loading       = true;
  bool   _uploadingAvatar = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final p = await _ps.getProfile();
      if (!mounted) return;
      setState(() {
        _username      = p['username']             ?? 'Student';
        _email         = p['email']                ?? '';
        _avatarUrl     = p['avatar_url']           ?? '';
        _notifications = p['notifications_enabled'] ?? true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAvatar() async {
    final img = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512, maxHeight: 512, imageQuality: 85,
    );
    if (img == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await img.readAsBytes();
      if (bytes.lengthInBytes > 2 * 1024 * 1024) { // 2MB limit
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image must be under 2MB')),
        );
        return;
      }
      // Normalize extension — iOS may give .heic which Supabase rejects
      String ext = img.path.split('.').last.toLowerCase();
      if (ext == 'heic' || ext == 'heif') ext = 'jpg';
      if (ext == 'jpeg') ext = 'jpg';
      final url = await _ps.uploadAvatar(bytes, ext);
      if (mounted) setState(() { _avatarUrl = url; _uploadingAvatar = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingAvatar = false);
        final msg = e.toString().contains('Bucket not found')
            ? 'Storage not set up. Run fix_schema.sql in Supabase first.'
            : 'Upload failed: $e';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(msg), backgroundColor: kSecondary));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SingleChildScrollView(child: Column(children: [

        // ── Avatar section ──
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Column(children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: Stack(children: [
                Container(
                  width: 88, height: 88,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [kPrimary, Color(0xFF7B74FF)],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                  ),
                  child: _uploadingAvatar
                      ? const Center(child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
                      : ClipOval(child: _avatarUrl.isNotEmpty
                      ? Image.network(_avatarUrl, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _initials())
                      : _initials()),
                ),
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    width: 26, height: 26,
                    decoration: BoxDecoration(
                      color: kPrimary, shape: BoxShape.circle,
                      border: Border.all(
                          color: isDark ? kDarkBg : kSurface, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_rounded,
                        color: Colors.white, size: 12),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Text(_username, style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : kDarkBg,
            )),
            const SizedBox(height: 3),
            Text(_email, style: const TextStyle(
                color: Color(0xFF8E8E93), fontSize: 14)),
          ]),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            _sectionHeader('Account'),
            AppCard(padding: EdgeInsets.zero, child: Column(children: [
              _tile(Icons.person_outline_rounded, 'Edit Profile', kPrimary, onTap: () async {
                await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => EditProfilePage(
                      currentUsername: _username, currentEmail: _email,
                      onSaved: (u, e) => setState(() { _username = u; _email = e; }),
                    )));
              }),
              _div(isDark),
              _tile(Icons.lock_outline_rounded, 'Change Password', kPrimary,
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => const ChangePasswordPage()))),
            ])),

            const SizedBox(height: 16),
            _sectionHeader('Preferences'),
            AppCard(padding: EdgeInsets.zero, child: Column(children: [
              _switchTile(
                icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                label: isDark ? 'Light Mode' : 'Dark Mode',
                color: kPrimary,
                value: isDark,
                onChanged: (v) => themeModeNotifier.value =
                v ? ThemeMode.dark : ThemeMode.light,
              ),
              _div(isDark),
              _switchTile(
                icon: Icons.notifications_outlined,
                label: 'Notifications',
                color: kAmber,
                value: _notifications,
                onChanged: (v) async {
                  setState(() => _notifications = v);
                  await _ps.updateNotifications(v);
                },
              ),
            ])),

            const SizedBox(height: 16),
            _sectionHeader('Support'),
            AppCard(padding: EdgeInsets.zero, child:
            _tile(Icons.help_outline_rounded, 'Help & Support', kTeal,
                onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => const HelpSupportPage()))),
            ),

            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity, height: 50,
              child: OutlinedButton(
                onPressed: () async {
                  await _auth.signOut();
                  if (context.mounted) Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                        (_) => false,
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kSecondary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Sign Out', style: TextStyle(
                    color: kSecondary, fontWeight: FontWeight.w600, fontSize: 16)),
              ),
            ),
          ]),
        ),
      ])),
    );
  }

  Widget _initials() => Center(child: Text(
    _username.isNotEmpty ? _username[0].toUpperCase() : 'S',
    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700,
        color: Colors.white),
  ));

  Widget _sectionHeader(String t) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(t.toUpperCase(), style: const TextStyle(
      fontSize: 11, fontWeight: FontWeight.w600,
      color: Color(0xFF8E8E93), letterSpacing: 0.6,
    )),
  );

  Widget _tile(IconData icon, String title, Color color,
      {required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      leading: Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(title, style: TextStyle(
        fontWeight: FontWeight.w500,
        color: isDark ? Colors.white : kDarkBg,
        fontSize: 15,
      )),
      trailing: const Icon(Icons.chevron_right,
          color: Color(0xFF8E8E93), size: 18),
      onTap: onTap,
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String label,
    required Color color,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: TextStyle(
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : kDarkBg, fontSize: 15,
        ))),
        Switch.adaptive(value: value, activeTrackColor: kPrimary, onChanged: onChanged),
      ]),
    );
  }

  Widget _div(bool isDark) => Divider(
    height: 0, indent: 60,
    color: isDark ? Colors.white12 : Colors.black38,
  );
}

// ─── Edit Profile ─────────────────────────────────────────────────────────────
class EditProfilePage extends StatefulWidget {
  final String currentUsername, currentEmail;
  final Function(String, String) onSaved;
  const EditProfilePage({super.key, required this.currentUsername,
    required this.currentEmail, required this.onSaved});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _u, _e;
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
    final newUsername = _u.text.trim();
    final newEmail = _e.text.trim();
    if (newUsername.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Username cannot be empty'), backgroundColor: kSecondary));
      return;
    }
    setState(() => _loading = true);
    try {
      // Always upsert username — works even if profile row is missing
      await _ps.updateUsername(newUsername);
      // Only update email if it actually changed (triggers confirmation email)
      if (newEmail.isNotEmpty && newEmail != widget.currentEmail) {
        await _ps.updateEmail(newEmail);
      }
      widget.onSaved(newUsername, newEmail.isEmpty ? widget.currentEmail : newEmail);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Profile updated ✅'), backgroundColor: kTeal,
            behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is AuthException ? e.message : 'Save failed: $e'),
          backgroundColor: kSecondary, behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 8),
          TextField(controller: _u, decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.person_outline_rounded, color: kPrimary),
          )),
          const SizedBox(height: 14),
          TextField(controller: _e,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined, color: kPrimary),
              )),
          const SizedBox(height: 28),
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
}

// ─── Change Password ──────────────────────────────────────────────────────────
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Passwords do not match'), backgroundColor: kSecondary)); return;
    }
    if (_n.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Minimum 6 characters'), backgroundColor: kSecondary)); return;
    }
    setState(() => _loading = true);
    try {
      await _ps.updatePassword(_n.text);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Password changed ✅'), backgroundColor: kTeal));
      }
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: kSecondary));
    } finally { if (mounted) setState(() => _loading = false); }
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change Password')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 8),
          _passField(_n, 'New Password', _on, () => setState(() => _on = !_on)),
          const SizedBox(height: 14),
          _passField(_c, 'Confirm Password', _oc, () => setState(() => _oc = !_oc)),
          const SizedBox(height: 28),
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
}

// GenerateFlashcardsPage comes from upload_screen.dart via typedef
// Make sure this import is at the top: import 'screens/upload_screen.dart';