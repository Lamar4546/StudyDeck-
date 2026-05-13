import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/ai_service.dart';
import '../services/profile_service.dart';

const _kPrimary = Color(0xFF5B5BD6);
const _kSecondary = Color(0xFFE54666);
const _kTeal = Color(0xFF12A594);
const _kAmber = Color(0xFFF76B15);
const _kDarkCard = Color(0xFF1C1C1F);
final _supabase = Supabase.instance.client;

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override State<NotesScreen> createState() => NotesScreenState();
}
class NotesScreenState extends State<NotesScreen> {  // accessible via GlobalKey<_NotesScreenState>
  List<Map<String,dynamic>> _notes = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  // Public reload so navigator can call it after returning from editor
  Future<void> reload() => _load();
  Future<void> _load() async {
    try {
      final d = await _supabase.from('notes').select()
          .eq('user_id', _supabase.auth.currentUser!.id)
          .order('updated_at', ascending: false);
      if (mounted) setState(() { _notes = List<Map<String,dynamic>>.from(d); _loading = false; });
    } catch(_) { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _delete(String id) async {
    await _supabase.from('notes').delete().eq('id', id); _load();
  }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Notes')),
      body: _loading ? const Center(child: CircularProgressIndicator())
          : _notes.isEmpty ? _empty(isDark)
          : RefreshIndicator(onRefresh: _load, child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.85),
          itemCount: _notes.length,
          itemBuilder: (_, i) => _NoteCard(note: _notes[i],
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(
                    builder: (_) => NoteEditorPage(note: _notes[i])));
                await _load();
              },
              onDelete: () => _delete(_notes[i]['id'])))),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const NoteEditorPage(note: null)));
            _load();
          },
          backgroundColor: _kPrimary,
          icon: const Icon(Icons.edit_rounded, color: Colors.white),
          label: const Text('New Note', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
    );
  }
  Widget _empty(bool isDark) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Container(width: 80, height: 80,
        decoration: BoxDecoration(color: _kTeal.withValues(alpha:0.1), shape: BoxShape.circle),
        child: const Icon(Icons.edit_note_rounded, color: _kTeal, size: 40)),
    const SizedBox(height: 20),
    Text('No notes yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600,
        color: isDark ? Colors.white : const Color(0xFF111113))),
    const SizedBox(height: 8),
    const Text('Tap + to write your first note', style: TextStyle(color: Color(0xFF8E8E93))),
  ]));
}

class _NoteCard extends StatelessWidget {
  final Map<String,dynamic> note;
  final VoidCallback onTap, onDelete;
  const _NoteCard({required this.note, required this.onTap, required this.onDelete});
  Color _parseColor(String hex, bool isDark) {
    if (hex == '#FFFFFF') return isDark ? _kDarkCard : Colors.white;
    try { return Color(int.parse(hex.replaceFirst('#','0xFF'))); } catch(_) { return Colors.white; }
  }
  bool _isDark(Color c) => (c.r*.299 + c.g*.587 + c.b*.114)/255 < 0.5;
  String _fmtDate(String iso) {
    try {
      final d = DateTime.parse(iso).toLocal(); final now = DateTime.now();
      final diff = now.difference(d);
      if (diff.inMinutes<1) return 'Just now';
      if (diff.inHours<1) return '${diff.inMinutes}m ago';
      if (diff.inDays<1) return '${diff.inHours}h ago';
      return '${d.day}/${d.month}/${d.year}';
    } catch(_) { return ''; }
  }
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = _parseColor(note['color']??'#FFFFFF', isDark);
    final tc = _isDark(bg) ? Colors.white : const Color(0xFF111113);
    return GestureDetector(
      onTap: onTap,
      onLongPress: () => showModalBottomSheet(context: context,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 16),
            ListTile(leading: const Icon(Icons.edit_rounded, color: _kPrimary),
                title: const Text('Edit'), onTap: () { Navigator.pop(context); onTap(); }),
            ListTile(leading: const Icon(Icons.delete_outline_rounded, color: _kSecondary),
                title: const Text('Delete', style: TextStyle(color: _kSecondary)),
                onTap: () { Navigator.pop(context); onDelete(); }),
            const SizedBox(height: 8),
          ]))),
      child: Container(padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha:0.08), blurRadius:10, offset:const Offset(0,3))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(note['title']??'Untitled', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: tc)),
            const SizedBox(height: 8),
            Expanded(child: Text(note['content']??'', maxLines: 6,
                overflow: TextOverflow.fade,
                style: TextStyle(fontSize: 13, color: tc.withValues(alpha:0.75), height: 1.5))),
            const SizedBox(height: 6),
            Text(_fmtDate(note['updated_at']??''),
                style: TextStyle(fontSize: 11, color: tc.withValues(alpha:0.45))),
          ])),
    );
  }
}

class NoteEditorPage extends StatefulWidget {
  final Map<String,dynamic>? note;
  const NoteEditorPage({super.key, this.note});
  @override State<NoteEditorPage> createState() => _NoteEditorPageState();
}
class _NoteEditorPageState extends State<NoteEditorPage> {
  late TextEditingController _title, _content;
  final _gemini = GeminiService();
  final _ps = ProfileService();
  String _color = '#FFFFFF';
  String _font = 'default';
  bool _bold=false, _italic=false, _underline=false;
  Color _highlight = Colors.transparent;
  double _fontSize = 15;
  bool _saving=false, _genCards=false;
  String? _noteId;
  Timer? _autoSave;

  final _colors = ['#FFFFFF','#FEF3C7','#DBEAFE','#D1FAE5','#FCE7F3','#EDE9FE','#FEE2E2'];
  final _highlights = [Colors.transparent, const Color(0xFFFFEB3B), const Color(0xFF81C784),
    const Color(0xFF64B5F6), const Color(0xFFFF8A65), const Color(0xFFCE93D8)];
  final _fonts = ['default','serif','monospace'];
  final _fontLabels = ['Default','Serif','Mono'];
  final _fontSizes = [12.0,13.0,14.0,15.0,16.0,18.0,20.0,24.0];

  @override void initState() {
    super.initState();
    _title   = TextEditingController(text: widget.note?['title']??'');
    _content = TextEditingController(text: widget.note?['content']??'');
    _color   = widget.note?['color']??'#FFFFFF';
    _font    = widget.note?['font_family']??'default';
    _noteId  = widget.note?['id'];
    _autoSave = Timer.periodic(const Duration(seconds: 12), (_) => _save(silent: true));
  }
  @override void dispose() { _autoSave?.cancel(); _title.dispose(); _content.dispose(); super.dispose(); }

  Future<void> _save({bool silent=false}) async {
    if (_content.text.isEmpty && _title.text.isEmpty) return;
    if (!silent) setState(() => _saving=true);
    try {
      final uid = _supabase.auth.currentUser!.id;
      final t = _title.text.isEmpty ? 'Untitled Note' : _title.text;
      if (_noteId == null) {
        final r = await _supabase.from('notes').insert({
          'user_id':uid,'title':t,'content':_content.text,
          'color':_color,'font_family':_font}).select('id').single();
        _noteId = r['id'];
      } else {
        await _supabase.from('notes').update({
          'title':t,'content':_content.text,'color':_color,'font_family':_font,
          'updated_at':DateTime.now().toIso8601String()}).eq('id',_noteId!);
      }
      if (!silent && mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved ✅'), backgroundColor: _kTeal,
              duration: Duration(seconds:1), behavior: SnackBarBehavior.floating));
    } catch(_) {}
    if (!silent && mounted) setState(() => _saving=false);
  }

  Future<void> _makeFlashcards() async {
    if (_content.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Write some notes first!'), backgroundColor: _kSecondary)); return;
    }
    setState(() => _genCards=true);
    try {
      await _save(silent: true);
      final cards = await _gemini.generateFlashcards(_content.text);
      final t = _title.text.isEmpty ? 'Note Flashcards' : _title.text;
      final id = await _ps.createDeck(t);
      await _ps.saveFlashcards(id, cards);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Created ${cards.length} flashcards ✅'), backgroundColor: _kTeal,
          behavior: SnackBarBehavior.floating));
    } catch(e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$e'), backgroundColor: _kSecondary));
    } finally { if (mounted) setState(() => _genCards=false); }
  }

  TextStyle get _editorStyle {
    final base = TextStyle(fontSize:_fontSize,
        fontWeight: _bold ? FontWeight.bold : FontWeight.normal,
        fontStyle: _italic ? FontStyle.italic : FontStyle.normal,
        decoration: _underline ? TextDecoration.underline : null,
        backgroundColor: _highlight==Colors.transparent ? null : _highlight.withValues(alpha:0.4),
        height: 1.7);
    switch(_font) {
      case 'serif': return base.copyWith(fontFamily:'Georgia');
      case 'monospace': return base.copyWith(fontFamily:'Courier');
      default: return base;
    }
  }

  Color _bgColor(bool isDark) {
    if (_color=='#FFFFFF') return isDark ? const Color(0xFF111113) : const Color(0xFFF9F9FB);
    try { return Color(int.parse(_color.replaceFirst('#','0xFF'))); } catch(_) { return Colors.white; }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = _bgColor(isDark);
    final tc = isDark ? Colors.white : const Color(0xFF111113);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _save(silent: true);
        if (context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
            backgroundColor: bg,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
              onPressed: () async {
                await _save(silent: true);
                if (context.mounted) Navigator.pop(context);
              },
            ),
            title: TextField(controller: _title,
                style: TextStyle(fontSize:17, fontWeight:FontWeight.w700, color:tc),
                decoration: const InputDecoration(hintText:'Note title...', border:InputBorder.none,
                    contentPadding:EdgeInsets.zero, filled:false)),
            actions: [
              _genCards
                  ? const Padding(padding: EdgeInsets.all(14),
                  child: SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)))
                  : IconButton(icon:const Icon(Icons.style_rounded), color:_kPrimary,
                  tooltip:'Make Flashcards', onPressed:_makeFlashcards),
              _saving
                  ? const Padding(padding: EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(width:20,height:20,
                      child: CircularProgressIndicator(strokeWidth:2, color:_kTeal)))
                  : TextButton(
                onPressed: () async {
                  await _save();
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Done',
                    style: TextStyle(color: _kTeal, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ]),
        body: Column(children: [
          // Toolbar
          Container(height:48,
              decoration: BoxDecoration(color:isDark?_kDarkCard:Colors.white,
                  border:Border(bottom:BorderSide(color:isDark?Colors.white10:Colors.black38))),
              child: SingleChildScrollView(scrollDirection:Axis.horizontal,
                  padding:const EdgeInsets.symmetric(horizontal:8),
                  child: Row(children: [
                    _tb(Icons.format_bold_rounded, _bold, ()=>setState(()=>_bold=!_bold)),
                    _tb(Icons.format_italic_rounded, _italic, ()=>setState(()=>_italic=!_italic)),
                    _tb(Icons.format_underline_rounded, _underline, ()=>setState(()=>_underline=!_underline)),
                    _sep(),
                    // Font size
                    GestureDetector(onTap:_pickFontSize, child:Container(
                        margin:const EdgeInsets.symmetric(horizontal:2,vertical:8),
                        padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
                        decoration:BoxDecoration(border:Border.all(color:Colors.grey.withValues(alpha:0.3)),
                            borderRadius:BorderRadius.circular(6)),
                        child:Row(mainAxisSize:MainAxisSize.min, children:[
                          Text('${_fontSize.toInt()}',style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:Color(0xFF8E8E93))),
                          const Icon(Icons.arrow_drop_down_rounded,size:16,color:Color(0xFF8E8E93)),
                        ]))),
                    _sep(),
                    ..._highlights.map((h) => GestureDetector(onTap:()=>setState(()=>_highlight=h),
                        child:Container(margin:const EdgeInsets.symmetric(horizontal:3,vertical:12),
                            width:22,height:22,
                            decoration:BoxDecoration(color:h==Colors.transparent?null:h,shape:BoxShape.circle,
                                border:Border.all(color:_highlight==h?_kPrimary:Colors.grey.withValues(alpha:0.4),
                                    width:_highlight==h?2:1)),
                            child:h==Colors.transparent?const Icon(Icons.format_color_reset_rounded,size:12,color:Color(0xFF8E8E93)):null))),
                    _sep(),
                    ..._fonts.asMap().entries.map((e) => GestureDetector(onTap:()=>setState(()=>_font=e.value),
                        child:Container(margin:const EdgeInsets.symmetric(horizontal:2,vertical:8),
                            padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
                            decoration:BoxDecoration(
                                color:_font==e.value?_kPrimary.withValues(alpha:0.15):Colors.transparent,
                                borderRadius:BorderRadius.circular(6)),
                            child:Text(_fontLabels[e.key],style:TextStyle(fontSize:12,fontWeight:FontWeight.w600,
                                color:_font==e.value?_kPrimary:const Color(0xFF8E8E93)))))),
                    _sep(),
                    _tb(Icons.palette_rounded, false, ()=>_pickColor(context)),
                  ]))),
          Expanded(child:Padding(
              padding:const EdgeInsets.fromLTRB(20,12,20,20),
              child:TextField(controller:_content, maxLines:null, expands:true,
                  style:_editorStyle.copyWith(color:tc),
                  decoration:InputDecoration(border:InputBorder.none, filled:false,
                      hintText:'Start writing...\n\nTap 🃏 in the toolbar to turn these notes into AI flashcards!',
                      hintStyle:TextStyle(color:Colors.grey[400],fontSize:14,height:1.7)),
                  textAlignVertical:TextAlignVertical.top))),
        ]),
      ),
    );
  }

  Widget _tb(IconData icon, bool active, VoidCallback onTap) => GestureDetector(onTap:onTap,
      child:Container(margin:const EdgeInsets.symmetric(horizontal:2,vertical:8),
          padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
          decoration:BoxDecoration(color:active?_kPrimary.withValues(alpha:0.15):Colors.transparent,
              borderRadius:BorderRadius.circular(6)),
          child:Icon(icon,size:20,color:active?_kPrimary:const Color(0xFF8E8E93))));

  Widget _sep() => Container(width:1,height:28,margin:const EdgeInsets.symmetric(horizontal:5,vertical:10),
      color:Colors.grey.withValues(alpha:0.2));

  void _pickFontSize() => showModalBottomSheet(context:context,
      shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(20))),
      builder:(_) => Column(mainAxisSize:MainAxisSize.min, children:[
        const SizedBox(height:16),
        const Text('Font Size',style:TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
        const SizedBox(height:12),
        Wrap(spacing:8,runSpacing:8,alignment:WrapAlignment.center,
            children:_fontSizes.map((s) => GestureDetector(onTap:(){setState(()=>_fontSize=s);Navigator.pop(context);},
                child:Container(padding:const EdgeInsets.symmetric(horizontal:16,vertical:8),
                    decoration:BoxDecoration(color:_fontSize==s?_kPrimary:Colors.grey.withValues(alpha:0.1),
                        borderRadius:BorderRadius.circular(20)),
                    child:Text('${s.toInt()}pt',style:TextStyle(fontWeight:FontWeight.w600,
                        color:_fontSize==s?Colors.white:Colors.black87))))).toList()),
        const SizedBox(height:32)]));

  void _pickColor(BuildContext ctx) => showModalBottomSheet(context:ctx,
      shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(20))),
      builder:(_) => Padding(padding:const EdgeInsets.all(24), child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Note Colour',style:TextStyle(fontWeight:FontWeight.w700,fontSize:16)),
        const SizedBox(height:20),
        Wrap(spacing:12,runSpacing:12, children:_colors.map((c) => GestureDetector(
            onTap:(){setState(()=>_color=c);Navigator.pop(ctx);},
            child:Container(width:52,height:52,
                decoration:BoxDecoration(
                    color:c=='#FFFFFF'?Colors.white:Color(int.parse(c.replaceFirst('#','0xFF'))),
                    shape:BoxShape.circle,
                    border:Border.all(color:_color==c?_kPrimary:Colors.grey.withValues(alpha:0.3),
                        width:_color==c?3:1)),
                child:_color==c?const Icon(Icons.check_rounded,color:_kPrimary):null))).toList()),
        const SizedBox(height:24)])));
}