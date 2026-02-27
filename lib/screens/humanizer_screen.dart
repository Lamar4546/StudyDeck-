import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/gemini_service.dart';

enum HumanizeStyle {
  casual('Casual', '😊'),
  academic('Academic', '🎓'),
  professional('Professional', '💼'),
  creative('Creative', '✨'),
  simple('Simple', '📝');

  final String label;
  final String emoji;
  const HumanizeStyle(this.label, this.emoji);
}

class HumanizerScreen extends StatefulWidget {
  const HumanizerScreen({super.key});

  @override
  State<HumanizerScreen> createState() => _HumanizerScreenState();
}

class _HumanizerScreenState extends State<HumanizerScreen> {
  final _inputCtrl = TextEditingController();
  final _gemini = GeminiService();
  String? _result;
  bool _loading = false;
  HumanizeStyle _style = HumanizeStyle.casual;

  static const kPrimary   = Color(0xFF5B5BD6);
  static const kSecondary = Color(0xFFE54666);
  static const kTeal      = Color(0xFF12A594);
  static const kAmber     = Color(0xFFF76B15);
  static const kDarkCard  = Color(0xFF1C1C1F);

  @override
  void dispose() { _inputCtrl.dispose(); super.dispose(); }

  Future<void> _humanize() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Paste some text first'),
        backgroundColor: kSecondary,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() { _loading = true; _result = null; });
    try {
      final r = await _gemini.humanizeText(text, _style);
      setState(() => _result = r);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceAll('Exception: ', '')),
        backgroundColor: kSecondary,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _copy() {
    if (_result == null) return;
    Clipboard.setData(ClipboardData(text: _result!));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Copied ✅'),
      backgroundColor: kTeal,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: 1),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? kDarkCard : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF111113);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Humanizer'),
        actions: [
          if (_inputCtrl.text.isNotEmpty || _result != null)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => setState(() {
                _inputCtrl.clear();
                _result = null;
              }),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          // Header banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [kAmber, Color(0xFFE8580A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_fix_high_rounded,
                    color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('AI Text Humanizer',
                      style: TextStyle(color: Colors.white,
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text('Paste AI text, get human writing',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13)),
                ],
              )),
            ]),
          ),

          const SizedBox(height: 24),

          // Style selector label
          Text('Style', style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600,
            color: const Color(0xFF8E8E93), letterSpacing: 0.5,
          )),
          const SizedBox(height: 10),

          // Style chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: HumanizeStyle.values.map((s) {
                final sel = _style == s;
                return GestureDetector(
                  onTap: () => setState(() => _style = s),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: sel ? kAmber : cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: sel ? kAmber
                            : (isDark ? Colors.white12 : Colors.black12),
                      ),
                    ),
                    child: Row(children: [
                      Text(s.emoji, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 5),
                      Text(s.label, style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : textColor,
                      )),
                    ]),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 20),

          // Input label
          Text('Paste AI Text', style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600,
            color: const Color(0xFF8E8E93), letterSpacing: 0.5,
          )),
          const SizedBox(height: 10),

          // Input field
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black),
            ),
            child: Column(children: [
              TextField(
                controller: _inputCtrl,
                maxLines: 8,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: textColor, fontSize: 14, height: 1.6),
                decoration: InputDecoration(
                  hintText: 'Paste your AI-generated text here...',
                  hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              if (_inputCtrl.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _inputCtrl.clear()),
                        child: const Text('Clear',
                            style: TextStyle(color: Color(0xFF8E8E93),
                                fontSize: 12)),
                      ),
                      Text('${_inputCtrl.text.length} chars',
                          style: const TextStyle(color: Color(0xFF8E8E93),
                              fontSize: 11)),
                    ],
                  ),
                ),
            ]),
          ),

          const SizedBox(height: 16),

          // Humanize button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _humanize,
              style: ElevatedButton.styleFrom(
                backgroundColor: kAmber,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: _loading
                  ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.auto_fix_high_rounded),
              label: Text(_loading ? 'Humanizing...' : 'Humanize Text',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),

          // Result
          if (_result != null) ...[
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Result', style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600,
                  color: const Color(0xFF8E8E93), letterSpacing: 0.5,
                )),
                GestureDetector(
                  onTap: _copy,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: kTeal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(children: [
                      Icon(Icons.copy_rounded, color: kTeal, size: 14),
                      SizedBox(width: 4),
                      Text('Copy', style: TextStyle(
                          color: kTeal, fontWeight: FontWeight.w600,
                          fontSize: 13)),
                    ]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: kTeal.withValues(alpha: 0.3), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: kTeal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('${_style.emoji} ${_style.label}',
                        style: const TextStyle(color: kTeal,
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 14),
                  SelectableText(_result!,
                      style: TextStyle(
                          color: textColor, fontSize: 15, height: 1.7)),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: _copy,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kTeal,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy to Clipboard'),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 32),
        ]),
      ),
    );
  }
}