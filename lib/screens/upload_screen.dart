import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/ai_service.dart';
import '../services/profile_service.dart';

const kPrimary   = Color(0xFF5B5BD6);
const kSecondary = Color(0xFFE54666);
const kTeal      = Color(0xFF12A594);
const kAmber     = Color(0xFFF76B15);
const kDarkCard  = Color(0xFF1C1C1F);

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});
  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen>
    with SingleTickerProviderStateMixin {
  final _gemini = HuggingFaceService();
  final _ps = ProfileService();
  late TabController _tabs;

  // File upload state
  String? _fileName;
  bool _fileBusy = false;
  String _fileStatus = '';
  String? _summary;
  List<Map<String, String>> _fileCards = [];

  // Topic prompt state
  final _topicCtrl = TextEditingController();
  final _cardCountCtrl = TextEditingController(text: '10');
  bool _topicBusy = false;
  List<Map<String, String>> _topicCards = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _topicCtrl.dispose();
    _cardCountCtrl.dispose();
    super.dispose();
  }

  // ─── File Upload ──────────────────────────────────────────────────────────

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx', 'doc'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;

    final file = result.files.single;
    setState(() {
      _fileName = file.name;
      _fileBusy = true;
      _fileStatus = 'Reading file...';
      _fileCards = [];
      _summary = null;
    });

    try {
      String text = '';
      final ext = (file.extension ?? '').toLowerCase();

      if (ext == 'txt') {
        text = utf8.decode(file.bytes!, allowMalformed: true);
      } else {
        text = _extractText(file.bytes!);
      }

      if (text.trim().length < 50) {
        throw Exception(
            'Could not extract enough text from this file.\n'
                'Try a .txt file or copy-paste your notes.');
      }

      setState(() => _fileStatus = '✨ Generating with AI...');

      final results = await Future.wait([
        _gemini.summarizeNotes(text),
        _gemini.generateFlashcards(text),
      ]);

      setState(() {
        _summary = results[0] as String;
        _fileCards = results[1] as List<Map<String, String>>;
        _fileBusy = false;
        _fileStatus = '';
      });
    } catch (e) {
      setState(() { _fileBusy = false; _fileStatus = ''; });
      if (mounted) _showError(e.toString().replaceAll('Exception: ', ''));
    }
  }

  String _extractText(Uint8List bytes) {
    try {
      final raw = utf8.decode(bytes, allowMalformed: true);
      // Split into words and keep readable ones (handles DOCX/PDF text)
      final words = raw.split(RegExp(r'\s+'));
      final readable = words.where((w) =>
      w.length > 3 &&
          w.codeUnits.first >= 65 && // starts with letter
          w.codeUnits.every((c) => c >= 32 && c < 127) // printable ASCII
      ).toList();
      return readable.join(' ');
    } catch (_) { return ''; }
  }

  Future<void> _saveFileDeck() async {
    if (_fileCards.isEmpty || _fileName == null) return;
    setState(() { _fileBusy = true; _fileStatus = 'Saving...'; });
    try {
      final title = _fileName!
          .replaceAll(RegExp(r'\.(txt|pdf|docx|doc)$', caseSensitive: false), '')
          .replaceAll('_', ' ')
          .replaceAll('-', ' ');
      final id = await _ps.createDeck(title);
      await _ps.saveFlashcards(id, _fileCards);
      if (mounted) {
        _showSuccess('Deck "$title" saved! ✅');
        setState(() { _fileCards = []; _summary = null; _fileName = null; });
      }
    } catch (e) {
      if (mounted) _showError('$e');
    } finally {
      if (mounted) setState(() { _fileBusy = false; _fileStatus = ''; });
    }
  }

  // ─── Topic Prompt ─────────────────────────────────────────────────────────

  Future<void> _generateFromTopic() async {
    final topic = _topicCtrl.text.trim();
    if (topic.isEmpty) {
      _showError('Please enter a topic first'); return;
    }
    final count = int.tryParse(_cardCountCtrl.text) ?? 10;

    setState(() { _topicBusy = true; _topicCards = []; });
    try {
      final cards = await _gemini.generateFlashcardsFromTopic(topic, count);
      setState(() => _topicCards = cards);
    } catch (e) {
      if (mounted) _showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _topicBusy = false);
    }
  }

  Future<void> _saveTopicDeck() async {
    if (_topicCards.isEmpty) return;
    final topic = _topicCtrl.text.trim();
    setState(() => _topicBusy = true);
    try {
      final id = await _ps.createDeck(topic);
      await _ps.saveFlashcards(id, _topicCards);
      if (mounted) {
        _showSuccess('Deck "$topic" saved! ✅');
        setState(() { _topicCards = []; _topicCtrl.clear(); });
      }
    } catch (e) {
      if (mounted) _showError('$e');
    } finally {
      if (mounted) setState(() => _topicBusy = false);
    }
  }

  void _showError(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: kSecondary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

  void _showSuccess(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: kTeal,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Flashcards'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: kPrimary,
          unselectedLabelColor: const Color(0xFF8E8E93),
          indicatorColor: kPrimary,
          indicatorWeight: 2,
          tabs: const [
            Tab(icon: Icon(Icons.upload_file_rounded, size: 18),
                text: 'Upload File'),
            Tab(icon: Icon(Icons.auto_awesome_rounded, size: 18),
                text: 'AI Prompt'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _fileTab(isDark),
          _promptTab(isDark),
        ],
      ),
    );
  }

  // ─── File Tab UI ──────────────────────────────────────────────────────────

  Widget _fileTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 4),

        // Drop zone
        GestureDetector(
          onTap: _fileBusy ? null : _pickFile,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: isDark ? kDarkCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _fileName != null ? kPrimary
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
              Text(
                _fileName ?? 'Choose a file',
                style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600,
                  color: _fileName != null ? kPrimary
                      : (isDark ? Colors.white : const Color(0xFF111113)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'PDF • DOCX • TXT',
                style: TextStyle(
                    fontSize: 13, color: Colors.grey[500], letterSpacing: 1),
              ),
            ]),
          ),
        ),

        if (_fileBusy) ...[
          const SizedBox(height: 20),
          _busyCard(_fileStatus, isDark),
        ],

        if (_summary != null) ...[
          const SizedBox(height: 24),
          _sectionLabel('Summary', isDark),
          const SizedBox(height: 10),
          _infoCard(_summary!, isDark),
        ],

        if (_fileCards.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionLabel('${_fileCards.length} Cards Generated', isDark),
              ElevatedButton(
                onPressed: _fileBusy ? null : _saveFileDeck,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  textStyle: const TextStyle(fontSize: 14),
                ),
                child: const Text('Save Deck'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ..._fileCards.asMap().entries.map((e) => _cardPreview(e.key, e.value, isDark)),
        ],
      ]),
    );
  }

  // ─── Prompt Tab UI ────────────────────────────────────────────────────────

  Widget _promptTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 4),

        // Prompt banner
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [kPrimary, Color(0xFF7B74FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            const Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI Topic Generator', style: TextStyle(
                    color: Colors.white, fontSize: 15,
                    fontWeight: FontWeight.w700)),
                SizedBox(height: 3),
                Text('Type any topic and AI creates flashcards',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            )),
          ]),
        ),

        const SizedBox(height: 24),
        _sectionLabel('Topic', isDark),
        const SizedBox(height: 10),

        // Topic input
        Container(
          decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: isDark ? Colors.white12 : Colors.black12),
          ),
          child: TextField(
            controller: _topicCtrl,
            maxLines: 3,
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF111113),
              fontSize: 15,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. "Photosynthesis", "World War 2 causes", '
                  '"Python data types", "Shakespeare sonnets"...',
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Card count
        Row(children: [
          Expanded(child: _sectionLabel('Number of cards', isDark)),
          SizedBox(
            width: 80,
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? kDarkCard : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isDark ? Colors.white12 : Colors.black12),
              ),
              child: TextField(
                controller: _cardCountCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF111113),
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ]),

        // Quick count buttons
        const SizedBox(height: 8),
        Row(children: [5, 10, 15, 20].map((n) => GestureDetector(
          onTap: () => setState(() => _cardCountCtrl.text = '$n'),
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _cardCountCtrl.text == '$n'
                  ? kPrimary : (isDark ? kDarkCard : Colors.white),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: _cardCountCtrl.text == '$n'
                      ? kPrimary : (isDark ? Colors.white12 : Colors.black12)),
            ),
            child: Text('$n', style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600,
              color: _cardCountCtrl.text == '$n'
                  ? Colors.white : const Color(0xFF8E8E93),
            )),
          ),
        )).toList()),

        const SizedBox(height: 20),

        // Generate button
        SizedBox(
          width: double.infinity, height: 52,
          child: ElevatedButton.icon(
            onPressed: _topicBusy ? null : _generateFromTopic,
            icon: _topicBusy
                ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.auto_awesome_rounded),
            label: Text(_topicBusy ? 'Generating...' : 'Generate Flashcards',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),

        // Example topics
        const SizedBox(height: 20),
        _sectionLabel('Example topics', isDark),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8, runSpacing: 8,
          children: [
            'Mitosis & Meiosis', 'French Revolution', 'Algebra basics',
            'Python loops', 'Shakespeare', 'Climate change',
            'World capitals', 'Human anatomy',
          ].map((t) => GestureDetector(
            onTap: () => setState(() => _topicCtrl.text = t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: kPrimary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kPrimary.withValues(alpha: 0.2)),
              ),
              child: Text(t, style: const TextStyle(
                  color: kPrimary, fontSize: 12, fontWeight: FontWeight.w500)),
            ),
          )).toList(),
        ),

        // Results
        if (_topicCards.isNotEmpty) ...[
          const SizedBox(height: 28),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _sectionLabel('${_topicCards.length} Cards Generated', isDark),
            ElevatedButton(
              onPressed: _topicBusy ? null : _saveTopicDeck,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                textStyle: const TextStyle(fontSize: 14),
              ),
              child: const Text('Save Deck'),
            ),
          ]),
          const SizedBox(height: 10),
          ..._topicCards.asMap().entries.map(
                  (e) => _cardPreview(e.key, e.value, isDark)),
        ],

        const SizedBox(height: 32),
      ]),
    );
  }

  // ─── Shared Widgets ───────────────────────────────────────────────────────

  Widget _busyCard(String status, bool isDark) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      const SizedBox(width: 20, height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: kPrimary)),
      const SizedBox(width: 14),
      Text(status, style: const TextStyle(fontWeight: FontWeight.w500)),
    ]),
  );

  Widget _infoCard(String text, bool isDark) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
        color: isDark ? kDarkCard : Colors.white,
        borderRadius: BorderRadius.circular(14)),
    child: Text(text, style: TextStyle(
        height: 1.6, fontSize: 14,
        color: isDark ? Colors.white70 : Colors.black87)),
  );

  Widget _sectionLabel(String text, bool isDark) => Text(text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
          color: Color(0xFF8E8E93), letterSpacing: 0.3));

  Widget _cardPreview(int index, Map<String, String> card, bool isDark) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: isDark ? kDarkCard : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isDark ? Colors.white12 : Colors.black12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Card ${index + 1}', style: const TextStyle(
              color: kPrimary, fontSize: 11,
              fontWeight: FontWeight.w600, letterSpacing: 0.5)),
          const SizedBox(height: 8),
          Text('Q: ${card['question']}', style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF111113))),
          const SizedBox(height: 6),
          Text('A: ${card['answer']}', style: const TextStyle(
              color: Color(0xFF8E8E93), fontSize: 14)),
        ]),
      );
}  // end _UploadScreenState

// Alias so main.dart can reference GenerateFlashcardsPage
typedef GenerateFlashcardsPage = UploadScreen;