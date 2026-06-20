import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/colors.dart';

class FlashcardScreen extends StatefulWidget {
  final String deckId;
  final String deckTitle;

  const FlashcardScreen({
    super.key,
    required this.deckId,
    required this.deckTitle,
  });

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  final _db = Supabase.instance.client;
  List<Map<String, dynamic>> _cards = [];
  bool _loading = true;
  int _currentIndex = 0;
  bool _isFlipped = false;
  bool _showResults = false;
  int _knownCount = 0;
  Set<String> _knownIds = {};

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    try {
      final data = await _db
          .from('flashcards')
          .select()
          .eq('deck_id', widget.deckId)
          .order('created_at');
      if (mounted) {
        setState(() {
          _cards = List<Map<String, dynamic>>.from(data);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load cards: $e'),
              backgroundColor: kSecondary),
        );
      }
    }
  }

  void _flipCard() => setState(() => _isFlipped = !_isFlipped);

  void _markKnown() {
    final id = _cards[_currentIndex]['id'].toString();
    setState(() {
      _knownIds.add(id);
      _knownCount++;
    });
    _nextCard();
  }

  void _markUnknown() => _nextCard();

  void _nextCard() {
    if (_currentIndex < _cards.length - 1) {
      setState(() {
        _currentIndex++;
        _isFlipped = false;
      });
    } else {
      setState(() => _showResults = true);
    }
  }

  void _restart() {
    setState(() {
      _currentIndex = 0;
      _isFlipped = false;
      _showResults = false;
      _knownCount = 0;
      _knownIds = {};
    });
  }

  void _restartUnknown() {
    final unknown = _cards
        .where((c) => !_knownIds.contains(c['id'].toString()))
        .toList();
    setState(() {
      _cards = unknown;
      _currentIndex = 0;
      _isFlipped = false;
      _showResults = false;
      _knownCount = 0;
      _knownIds = {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? kDarkBg : kSurface,
      appBar: AppBar(
        title: Text(widget.deckTitle),
        actions: [
          if (!_loading && _cards.isNotEmpty && !_showResults)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${_currentIndex + 1} / ${_cards.length}',
                  style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 14,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cards.isEmpty
          ? _emptyState(isDark)
          : _showResults
          ? _resultsScreen(isDark)
          : _studyScreen(isDark),
    );
  }

  // ─── Study Screen ─────────────────────────────────────────────────────────

  Widget _studyScreen(bool isDark) {
    final card = _cards[_currentIndex];
    final progress = (_currentIndex + 1) / _cards.length;

    return Column(children: [
      // Progress bar
      LinearProgressIndicator(
        value: progress,
        backgroundColor: isDark ? Colors.white10 : Colors.black12,
        valueColor: const AlwaysStoppedAnimation<Color>(kPrimary),
        minHeight: 3,
      ),

      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const SizedBox(height: 8),

            // Flip hint
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.touch_app_rounded,
                  size: 14, color: Colors.grey[400]),
              const SizedBox(width: 4),
              Text(
                _isFlipped ? 'Showing answer' : 'Tap card to reveal answer',
                style: TextStyle(fontSize: 12, color: Colors.grey[400]),
              ),
            ]),

            const SizedBox(height: 16),

            // Flashcard
            Expanded(
              child: GestureDetector(
                onTap: _flipCard,
                child: _FlipCard(
                  isFlipped: _isFlipped,
                  front: _CardFace(
                    label: 'QUESTION',
                    text: card['question'] ?? '',
                    color: kPrimary,
                    isDark: isDark,
                  ),
                  back: _CardFace(
                    label: 'ANSWER',
                    text: card['answer'] ?? '',
                    color: kTeal,
                    isDark: isDark,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Action buttons — only show after flip
            if (_isFlipped) ...[
              Row(children: [
                Expanded(
                  child: _actionButton(
                    icon: Icons.close_rounded,
                    label: 'Still Learning',
                    color: kSecondary,
                    onTap: _markUnknown,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _actionButton(
                    icon: Icons.check_rounded,
                    label: 'Got It!',
                    color: kTeal,
                    onTap: _markKnown,
                  ),
                ),
              ]),
            ] else ...[
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _flipCard,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Reveal Answer',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Skip button
            TextButton(
              onPressed: _markUnknown,
              child: Text('Skip',
                  style: TextStyle(color: Colors.grey[400], fontSize: 14)),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 14)),
        ]),
      ),
    );
  }

  // ─── Results Screen ───────────────────────────────────────────────────────

  Widget _resultsScreen(bool isDark) {
    final total = _cards.length;
    final unknown = total - _knownCount;
    final percent = total > 0 ? (_knownCount / total * 100).round() : 0;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Score circle
          Container(
            width: 120, height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _scoreColor(percent).withValues(alpha: 0.1),
              border: Border.all(
                  color: _scoreColor(percent), width: 3),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$percent%',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: _scoreColor(percent))),
                Text('Score',
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500])),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Text('Session Complete! 🎉',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : kDarkBg)),
          const SizedBox(height: 8),
          Text('You studied ${widget.deckTitle}',
              style: const TextStyle(
                  color: Color(0xFF8E8E93), fontSize: 14)),

          const SizedBox(height: 32),

          // Stats row
          Row(children: [
            _statCard('$_knownCount', 'Got It', kTeal, isDark),
            const SizedBox(width: 12),
            _statCard('$unknown', 'Still Learning', kSecondary, isDark),
            const SizedBox(width: 12),
            _statCard('$total', 'Total', kPrimary, isDark),
          ]),

          const SizedBox(height: 32),

          // Buttons
          SizedBox(
            width: double.infinity, height: 52,
            child: ElevatedButton.icon(
              onPressed: _restart,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Study Again',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),

          if (unknown > 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity, height: 52,
              child: OutlinedButton.icon(
                onPressed: _restartUnknown,
                icon: const Icon(Icons.refresh_rounded, color: kSecondary),
                label: const Text('Practice Missed Cards',
                    style: TextStyle(
                        color: kSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kSecondary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to Decks',
                style: TextStyle(
                    color: Color(0xFF8E8E93), fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String value, String label, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isDark ? kDarkCard : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          Text(value,
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color)),
          const SizedBox(height: 4),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF8E8E93))),
        ]),
      ),
    );
  }

  Color _scoreColor(int percent) {
    if (percent >= 80) return kTeal;
    if (percent >= 50) return kAmber;
    return kSecondary;
  }

  // ─── Empty State ──────────────────────────────────────────────────────────

  Widget _emptyState(bool isDark) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.style_outlined, size: 56, color: Colors.grey[300]),
        const SizedBox(height: 16),
        Text('No cards in this deck',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : kDarkBg)),
        const SizedBox(height: 8),
        const Text('Generate some flashcards first',
            style: TextStyle(color: Color(0xFF8E8E93))),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Go Back'),
        ),
      ]),
    );
  }
}

// ─── Flip Card Widget ─────────────────────────────────────────────────────────

class _FlipCard extends StatelessWidget {
  final bool isFlipped;
  final Widget front;
  final Widget back;

  const _FlipCard({
    required this.isFlipped,
    required this.front,
    required this.back,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) {
        final rotate = Tween(begin: pi, end: 0.0).animate(animation);
        return AnimatedBuilder(
          animation: rotate,
          child: child,
          builder: (_, child) {
            final angle = rotate.value;
            final transform = Matrix4.rotationY(angle);
            return Transform(
              transform: transform,
              alignment: Alignment.center,
              child: child,
            );
          },
        );
      },
      child: isFlipped
          ? SizedBox(key: const ValueKey('back'), child: back)
          : SizedBox(key: const ValueKey('front'), child: front),
    );
  }
}

// ─── Card Face Widget ─────────────────────────────────────────────────────────

class _CardFace extends StatelessWidget {
  final String label;
  final String text;
  final Color color;
  final bool isDark;

  const _CardFace({
    required this.label,
    required this.text,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark
            ? []
            : [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 20,
              offset: const Offset(0, 4))
        ],
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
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
                  style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1)),
            ),
            const SizedBox(height: 24),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: text.length > 100 ? 15 : 20,
                fontWeight: FontWeight.w600,
                height: 1.5,
                color: isDark ? Colors.white : kDarkBg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Missing color constants (if not imported) ────────────────────────────────
const kDarkBg = Color(0xFF111113);
const kSurface = Color(0xFFF9F9FB);