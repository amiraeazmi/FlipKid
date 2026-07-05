import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../common/supabase_service.dart';
import '../common/web_utils.dart';
import 'matching_game_screen.dart';

class StudentFlashcardScreen extends StatefulWidget {
  final String studentId;
  final int moduleNo;
  final String moduleName;
  final bool isPreview;

  const StudentFlashcardScreen({
    super.key,
    required this.studentId,
    required this.moduleNo,
    this.moduleName = '',
    this.isPreview = false,
  });

  @override
  State<StudentFlashcardScreen> createState() => _StudentFlashcardScreenState();
}

class _StudentFlashcardScreenState extends State<StudentFlashcardScreen> {
  List<Map<String, dynamic>> _cards = [];
  int _currentIndex = 0;
  bool _loading = true;
  bool _isPlaying = false;
  String _resolvedModuleName = '';
  final FlutterTts _tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _loadCards() async {
    final cards = await SupabaseService().getFlashcards(widget.moduleNo);
    String name = widget.moduleName;
    if (name.isEmpty) {
      final modules = await SupabaseService().getAllModules();
      for (var m in modules) {
        if (m['id'] == widget.moduleNo) {
          name = m['name'];
          break;
        }
      }
      if (name.isEmpty) name = 'Module ${widget.moduleNo}';
    }
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _resolvedModuleName = name;
      _loading = false;
    });
  }

  Future<void> _stopAll() async {
    try { await _tts.stop(); } catch (_) {}
    if (mounted) setState(() => _isPlaying = false);
  }

  // ── This function decides what to play ──
  Future<void> _speak(String text, String audioUrl) async {
    await _stopAll();
    // 1. Check if the teacher provided a recording
    if (audioUrl.isNotEmpty) {
      // Yes → play the teacher’s audio
      if (kIsWeb) {
        setState(() => _isPlaying = true);
        playAudioUrl(audioUrl);
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _isPlaying = false);
        });
      } else {
        try { await _tts.speak(text); } catch (_) {}
      }
    } else {
      // 2. No teacher audio → fallback to Text‑To‑Speech
      try { await _tts.speak(text); } catch (_) {}
    }
  }

  void _nextCard() async {
    await _stopAll();

    try {
      if (!widget.isPreview) {
        await SupabaseService().saveProgress(widget.studentId, widget.moduleNo, 10);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('+10 points! 🌟'), duration: Duration(seconds: 1)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save progress: $e')),
      );
    }

    if (!mounted) return;
    if (_currentIndex < _cards.length - 1) {
      setState(() => _currentIndex++);
    } else {
      if (!widget.isPreview) {
        // ✅ Lepas habis baca semua flashcards, pergi matching game dulu
        // sebelum reward — supaya budak praktis apa yang baru dipelajari
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => MatchingGameScreen(moduleNo: widget.moduleNo),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    }
  }

  void _prevCard() async {
    await _stopAll();
    if (_currentIndex > 0) setState(() => _currentIndex--);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF0F7F5),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF4DB896))), // ✅ Changed to student green
      );
    }
    if (_cards.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F7F5),
        appBar: AppBar(
          title: Text(
            _resolvedModuleName,
            style: const TextStyle(color: Colors.white), // ✅ FIX: white text
          ),
          backgroundColor: const Color(0xFF4DB896),
          iconTheme: const IconThemeData(color: Colors.white), // ✅ FIX: white back button
        ),
        body: const Center(child: Text('No flashcards in this module')),
      );
    }

    final card = _cards[_currentIndex];
    final imageUrl = card['image_url'] ?? '';
    final audioUrl = card['audio_url'] ?? '';
    final hasTeacherAudio = audioUrl.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: Text(
          _resolvedModuleName,
          style: const TextStyle(color: Colors.white), // ✅ FIX: white text
        ),
        backgroundColor: const Color(0xFF4DB896),
        iconTheme: const IconThemeData(color: Colors.white), // ✅ FIX: white back button
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_currentIndex + 1} / ${_cards.length}',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Card(
              elevation: 12,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Container(
                width: 320,
                height: 440,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Expanded(
                      flex: 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: imageUrl.isEmpty
                            ? _buildPlaceholder()
                            : imageUrl.startsWith('http')
                            ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                              color: Colors.grey.shade100,
                              child: const Center(child: CircularProgressIndicator())),
                          errorWidget: (_, __, ___) => _buildPlaceholder(),
                        )
                            : _buildPlaceholder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      card['card_title'],
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold, color: Color(0xFF0D4A56)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: Icon(hasTeacherAudio ? Icons.mic : Icons.volume_up),
                      label: Text(hasTeacherAudio ? "Teacher's voice" : 'Tap to hear'),
                      onPressed: () => _speak(card['card_title'], audioUrl),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hasTeacherAudio
                            ? const Color(0xFF4CAF50)
                            : const Color(0xFF4DB896),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: _currentIndex > 0 ? _prevCard : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4DB896),
                    disabledBackgroundColor: Colors.grey.shade300,
                    minimumSize: const Size(110, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('◀  PREV', style: TextStyle(fontSize: 16, color: Colors.white)),
                ),
                ElevatedButton(
                  onPressed: _nextCard,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4982E),
                    minimumSize: const Size(110, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _currentIndex < _cards.length - 1 ? 'NEXT  ▶' : 'FINISH 🎉',
                    style: const TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder() => Container(
    color: Colors.grey.shade200,
    child: const Center(child: Icon(Icons.image, size: 60, color: Colors.grey)),
  );
}