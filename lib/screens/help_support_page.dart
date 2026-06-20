import 'package:flutter/material.dart';
import '../services/support_service.dart';
import '../models/colors.dart';


class HelpSupportPage extends StatefulWidget {
  const HelpSupportPage({super.key});
  @override
  State<HelpSupportPage> createState() => _HelpSupportPageState();
}

class _HelpSupportPageState extends State<HelpSupportPage>
    with SingleTickerProviderStateMixin {
  final _svc = SupportService();
  late TabController _tabs;
  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadTickets();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _loadTickets() async {
    try {
      final t = await _svc.getMyTickets();
      if (mounted) setState(() { _tickets = t; _loading = false; });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: kPrimary,
          unselectedLabelColor: const Color(0xFF8E8E93),
          indicatorColor: kPrimary,
          indicatorWeight: 2,
          tabs: const [
            Tab(text: 'FAQ'),
            Tab(text: 'Contact Us'),
            Tab(text: 'My Tickets'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _faqTab(isDark),
          _contactTab(isDark),
          _ticketsTab(isDark),
        ],
      ),
    );
  }

  // ─── FAQ Tab ──────────────────────────────────────────────────────────────

  Widget _faqTab(bool isDark) {
    final faqs = [
      _FAQ('How do I generate flashcards?',
          'Go to the Upload tab and either pick a file (PDF, DOCX, TXT) or type a topic prompt. Tap "Generate" and AI will create flashcards automatically.'),
      _FAQ('Can I study from someone else\'s deck?',
          'Yes! Go to Discover and browse public decks. Tap "Clone" to add a copy to your own collection.'),
      _FAQ('How do I share my deck?',
          'Go to Discover > Share My Decks. Find the deck you want to share, tap "Share", add a description and subject, then tap "Share Now".'),
      _FAQ('How does the AI Humanizer work?',
          'Paste any AI-generated text in the Humanizer tab, choose a writing style, and tap Humanize. The AI rewrites it to sound natural and human.'),
      _FAQ('Can I take notes inside the app?',
          'Yes! Tap the Notes tab (pencil icon). You can write rich text notes with formatting, colors, highlights, and more. You can also convert any note into flashcards instantly.'),
      _FAQ('How do I change my profile photo?',
          'Go to Profile, tap your avatar circle at the top, and choose a photo from your gallery.'),
      _FAQ('Can I use the app offline?',
          'Basic note reading works offline, but AI features and syncing require an internet connection.'),
      _FAQ('How do I delete my account?',
          'Contact us through the Contact Us tab and we\'ll process your account deletion within 7 days.'),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: faqs.length,
      itemBuilder: (_, i) => _faqItem(faqs[i], isDark),
    );
  }

  Widget _faqItem(_FAQ faq, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6, offset: const Offset(0, 2))
        ],
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        iconColor: kPrimary,
        collapsedIconColor: const Color(0xFF8E8E93),
        title: Text(faq.question, style: TextStyle(
          fontWeight: FontWeight.w600, fontSize: 14,
          color: isDark ? Colors.white : const Color(0xFF111113),
        )),
        children: [
          Text(faq.answer, style: const TextStyle(
              color: Color(0xFF8E8E93), fontSize: 14, height: 1.6)),
        ],
      ),
    );
  }

  // ─── Contact Tab ──────────────────────────────────────────────────────────

  Widget _contactTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        // Quick contact options
        _contactCard(
          icon: Icons.email_outlined,
          color: kPrimary,
          title: 'Email Support',
          subtitle: 'support@studydeck.app',
          onTap: _svc.openEmail,
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        _contactCard(
          icon: Icons.chat_bubble_outline_rounded,
          color: kTeal,
          title: 'Submit a Ticket',
          subtitle: 'Describe your issue and we\'ll respond within 24 hours',
          onTap: () => _showTicketForm(isDark),
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        _contactCard(
          icon: Icons.privacy_tip_outlined,
          color: kAmber,
          title: 'Privacy Policy',
          subtitle: 'Learn how we handle your data',
          onTap: _svc.openPrivacyPolicy,
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        _contactCard(
          icon: Icons.description_outlined,
          color: const Color(0xFF8E8E93),
          title: 'Terms of Service',
          subtitle: 'Read our terms and conditions',
          onTap: _svc.openTerms,
          isDark: isDark,
        ),

        const SizedBox(height: 24),

        // App info
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: kPrimary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.school_rounded, color: kPrimary, size: 28),
            ),
            const SizedBox(height: 12),
            const Text('StudyDeck', style: TextStyle(
                fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: 4),
            const Text('Version 1.0.0', style: TextStyle(
                color: Color(0xFF8E8E93), fontSize: 13)),
            const SizedBox(height: 8),
            const Text('Made with ❤️ for students everywhere',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF8E8E93), fontSize: 13)),
          ]),
        ),
      ]),
    );
  }

  Widget _contactCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? kDarkCard : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isDark ? [] : [
            BoxShadow(color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6, offset: const Offset(0, 2))
          ],
        ),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 15,
                color: isDark ? Colors.white : const Color(0xFF111113),
              )),
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(
                  color: Color(0xFF8E8E93), fontSize: 12)),
            ],
          )),
          const Icon(Icons.chevron_right, color: Color(0xFF8E8E93)),
        ]),
      ),
    );
  }

  void _showTicketForm(bool isDark) {
    String subject = '', message = '', category = 'general';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, ss) => Container(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 20),
            const Text('Submit a Ticket', style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: category,
              decoration: InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: const [
                DropdownMenuItem(value: 'general', child: Text('General')),
                DropdownMenuItem(value: 'bug', child: Text('Bug Report')),
                DropdownMenuItem(value: 'feature', child: Text('Feature Request')),
                DropdownMenuItem(value: 'billing', child: Text('Billing')),
              ],
              onChanged: (v) => ss(() => category = v ?? 'general'),
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => subject = v,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Subject',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              maxLines: 4,
              onChanged: (v) => message = v,
              decoration: InputDecoration(
                labelText: 'Describe your issue...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity, height: 52,
              child: ElevatedButton(
                onPressed: () async {
                  if (subject.isEmpty || message.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please fill in all fields')),
                    );
                    return;
                  }
                  try {
                    await _svc.submitTicket(
                        subject: subject, message: message, category: category);
                    Navigator.pop(ctx);
                    _loadTickets();
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Ticket submitted! We\'ll respond within 24h ✅'),
                            backgroundColor: kTeal));
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to submit: $e'),
                            backgroundColor: kSecondary));
                  }
                },
                child: const Text('Submit Ticket'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ─── My Tickets Tab ───────────────────────────────────────────────────────

  Widget _ticketsTab(bool isDark) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_tickets.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.inbox_outlined, size: 48, color: Color(0xFF8E8E93)),
          const SizedBox(height: 16),
          const Text('No support tickets', style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('Submit a ticket if you need help',
              style: TextStyle(color: Color(0xFF8E8E93))),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () { _tabs.animateTo(1); },
            child: const Text('Contact Us'),
          ),
        ]),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _tickets.length,
      itemBuilder: (_, i) => _ticketCard(_tickets[i], isDark),
    );
  }

  Widget _ticketCard(Map<String, dynamic> t, bool isDark) {
    final status = t['status'] ?? 'open';
    final statusColor = status == 'resolved' ? kTeal
        : status == 'in_progress' ? kAmber : kPrimary;
    final statusLabel = status == 'resolved' ? 'Resolved'
        : status == 'in_progress' ? 'In Progress' : 'Open';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6, offset: const Offset(0, 2))
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t['subject'] ?? 'No subject', style: TextStyle(
            fontWeight: FontWeight.w600, fontSize: 15,
            color: isDark ? Colors.white : const Color(0xFF111113),
          ))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(statusLabel, style: TextStyle(
                color: statusColor, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(t['message'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 13)),
        const SizedBox(height: 8),
        Text(_formatDate(t['created_at']),
            style: const TextStyle(color: Color(0xFF8E8E93), fontSize: 11)),
      ]),
    );
  }

  String _formatDate(String? raw) {
    if (raw == null) return '';
    try {
      final d = DateTime.parse(raw).toLocal();
      final day   = d.day.toString().padLeft(2, '0');
      final month = d.month.toString().padLeft(2, '0');
      return '$day/$month/${d.year}';
    } catch (_) { return ''; }
  }
}

class _FAQ {
  final String question, answer;
  const _FAQ(this.question, this.answer);
}