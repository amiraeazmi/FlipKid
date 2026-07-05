import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../common/supabase_service.dart';

class FlashcardPreviewScreen extends StatefulWidget {
  final int moduleNo;
  const FlashcardPreviewScreen({super.key, required this.moduleNo});

  @override
  State<FlashcardPreviewScreen> createState() => _FlashcardPreviewScreenState();
}

class _FlashcardPreviewScreenState extends State<FlashcardPreviewScreen> {
  List<Map<String, dynamic>> _cards = [];
  int _currentIndex = 0;
  bool _loading = true;
  final FlutterTts _tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    var cards = await SupabaseService().getFlashcards(widget.moduleNo);
    setState(() {
      _cards = cards;
      _loading = false;
    });
  }

  void _speak(String text) async {
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.4);
    await _tts.speak(text);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF0F7F5),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF2C8FA0))),
      );
    }
    if (_cards.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F7F5),
        appBar: AppBar(
          title: Text(
            'Module ${widget.moduleNo}',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF2C8FA0),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: const Center(child: Text('No flashcards in this module')),
      );
    }

    var card = _cards[_currentIndex];
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: Text(
          'Module ${widget.moduleNo} — Preview',
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF2C8FA0),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Card ${_currentIndex + 1} of ${_cards.length}'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C8FA0).withAlpha(20),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: const Text('Teacher Preview'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: (_currentIndex + 1) / _cards.length,
                backgroundColor: const Color(0xFF2C8FA0).withAlpha(30),
                color: const Color(0xFF2C8FA0),
                minHeight: 8,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(40), blurRadius: 24, offset: const Offset(0, 10))],
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                          child: card['image_url'] != null && card['image_url'].isNotEmpty
                              ? Image.network(
                            card['image_url'],
                            width: double.infinity,
                            fit: BoxFit.cover,
                            loadingBuilder: (ctx, child, progress) => progress == null ? child : Container(color: const Color(0xFFF0F7F5), child: const Center(child: CircularProgressIndicator())),
                            errorBuilder: (ctx, e, s) => Container(color: const Color(0xFFF0F7F5), child: const Icon(Icons.image_not_supported_outlined, size: 80)),
                          )
                              : Container(color: const Color(0xFFF0F7F5), child: const Icon(Icons.image_outlined, size: 80)),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(card['card_title'], style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Color(0xFF0D4A56))),
                              const SizedBox(height: 16),
                              GestureDetector(
                                onTap: () => _speak(card['card_title']),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2C8FA0).withAlpha(20),
                                    borderRadius: BorderRadius.circular(100),
                                    border: Border.all(color: const Color(0xFF2C8FA0).withAlpha(80)),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [Icon(Icons.volume_up_rounded, color: Color(0xFF2C8FA0), size: 20), SizedBox(width: 8), Text('Tap to hear')],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: _currentIndex > 0 ? () => setState(() => _currentIndex--) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _currentIndex > 0 ? Colors.white : Colors.white.withAlpha(100),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _currentIndex > 0 ? const Color(0xFF2C8FA0) : const Color(0xFF2C8FA0).withAlpha(40)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.arrow_back_ios_rounded, size: 16, color: _currentIndex > 0 ? const Color(0xFF2C8FA0) : const Color(0xFF2C8FA0).withAlpha(40)),
                            const SizedBox(width: 6),
                            Text('Prev', style: TextStyle(color: _currentIndex > 0 ? const Color(0xFF2C8FA0) : const Color(0xFF2C8FA0).withAlpha(40))),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: GestureDetector(
                      onTap: _currentIndex < _cards.length - 1 ? () => setState(() => _currentIndex++) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          gradient: _currentIndex < _cards.length - 1 ? const LinearGradient(colors: [Color(0xFF2C8FA0), Color(0xFF1A7A8A)]) : null,
                          color: _currentIndex < _cards.length - 1 ? null : const Color(0xFF2C8FA0).withAlpha(40),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Next', style: TextStyle(color: _currentIndex < _cards.length - 1 ? Colors.white : Colors.white.withAlpha(120))),
                            const SizedBox(width: 6),
                            Icon(Icons.arrow_forward_ios_rounded, size: 16, color: _currentIndex < _cards.length - 1 ? Colors.white : Colors.white.withAlpha(120)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}