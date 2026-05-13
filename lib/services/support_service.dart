import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportService {
  final _db = Supabase.instance.client;
  String get _uid => _db.auth.currentUser!.id;
  String get _email =>
      _db.auth.currentUser?.email ?? '';

  Future<void> submitTicket({
    required String subject,
    required String message,
    required String category,
  }) async {
    await _db.from('support_tickets').insert({
      'user_id': _uid,
      'user_email': _email,
      'subject': subject,
      'message': message,
      'category': category,
    });
  }

  Future<List<Map<String, dynamic>>> getMyTickets() async {
    final data = await _db
        .from('support_tickets')
        .select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> openEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'support@studydeck.app',
      query: 'subject=StudyDeck Support&body=Hi StudyDeck team,',
    );
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> openPrivacyPolicy() async {
    final uri = Uri.parse('https://studydeck.app/privacy');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> openTerms() async {
    final uri = Uri.parse('https://studydeck.app/terms');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}