import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'rewards_screen.dart';

class MatchingGameScreen extends StatefulWidget {
  final int moduleNo;
  const MatchingGameScreen({super.key, required this.moduleNo});

  @override
  State<MatchingGameScreen> createState() => _MatchingGameScreenState();
}

class _MatchingGameScreenState extends State<MatchingGameScreen> {
  List<Map<String, dynamic>> _cards = [];
  List<Map<String, dynamic>> _imageItems = [];
  List<Map<String, dynamic>> _labelItems = [];

  Map<String, dynamic>? _selectedImage;
  Map<String, dynamic>? _selectedLabel;

  Set<int> _matchedIds = {};
  int _wrongAttempts = 0;
  bool _loading = true;
  bool _finished = false;
  String _studentId = '';

  static const int _cardCount = 4;

  @override
  void initState() {
    super.initState();
    _loadStudentId();
    _loadCards();
  }

  Future<void> _loadStudentId() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('studentId') ?? '';
    if (stored.isNotEmpty) {
      setState(() => _studentId = stored);
      return;
    }
    final user = SupabaseService().client.auth.currentUser;
    if (user != null && user.email != null && user.email!.endsWith('@flipkid.local')) {
      final derived = user.email!.replaceAll('@flipkid.local', '');
      await prefs.setString('studentId', derived);
      setState(() => _studentId = derived);
    }
  }

  Future<void> _loadCards() async {
    final cards = await SupabaseService().getFlashcards(widget.moduleNo);
    if (cards.length < _cardCount) {
      setState(() => _loading = false);
      return;
    }
    cards.shuffle();
    final picked = cards.take(_cardCount).toList();

    final images = [...picked]..shuffle();
    final labels = [...picked]..shuffle();

    setState(() {
      _cards = picked;
      _imageItems = images;
      _labelItems = labels;
      _loading = false;
    });
  }

  void _tapImage(Map<String, dynamic> card) {
    if (_matchedIds.contains(card['id'])) return;
    setState(() {
      _selectedImage = card;
    });
    _tryMatch();
  }

  void _tapLabel(Map<String, dynamic> card) {
    if (_matchedIds.contains(card['id'])) return;
    setState(() {
      _selectedLabel = card;
    });
    _tryMatch();
  }

  void _tryMatch() {
    if (_selectedImage == null || _selectedLabel == null) return;

    if (_selectedImage!['id'] == _selectedLabel!['id']) {
      setState(() {
        _matchedIds.add(_selectedImage!['id']);
        _selectedImage = null;
        _selectedLabel = null;
      });
      if (_matchedIds.length == _cardCount) {
        setState(() => _finished = true);
        _saveResult();
      }
    } else {
      setState(() => _wrongAttempts++);
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        setState(() {
          _selectedImage = null;
          _selectedLabel = null;
        });
      });
    }
  }

  Future<void> _saveResult() async {
    if (_studentId.isEmpty) return;
    final accuracy = _wrongAttempts == 0
        ? 100
        : (100 - (_wrongAttempts * 10)).clamp(40, 100);
    try {
      await SupabaseService().saveProgress(_studentId, widget.moduleNo, accuracy);
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Matching save error: $e');
    }
  }

  void _retry() {
    setState(() {
      _matchedIds = {};
      _wrongAttempts = 0;
      _finished = false;
      _selectedImage = null;
      _selectedLabel = null;
      _imageItems = [..._cards]..shuffle();
      _labelItems = [..._cards]..shuffle();
    });
  }

  Widget _buildImageTile(Map<String, dynamic> card) {
    final isMatched = _matchedIds.contains(card['id']);
    final isSelected = _selectedImage != null && _selectedImage!['id'] == card['id'];
    final isWrongFlash = isSelected &&
        _selectedLabel != null &&
        _selectedImage!['id'] != _selectedLabel!['id'];

    final imageUrl = card['image_url'] ?? '';

    return GestureDetector(
      onTap: isMatched ? null : () => _tapImage(card),
      child: Opacity(
        opacity: isMatched ? 0.3 : 1.0,
        child: Container(
          height: 90,
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isWrongFlash
                  ? const Color(0xFFE24B4A)
                  : isSelected
                  ? const Color(0xFFD4982E)
                  : isMatched
                  ? const Color(0xFF4DB896)
                  : Colors.transparent,
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4DB896).withAlpha(20),
                blurRadius: 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: imageUrl.isEmpty
                ? Container(
              color: Colors.grey.shade200,
              child: const Icon(Icons.image, color: Colors.grey),
            )
                : CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              width: double.infinity,
              placeholder: (_, __) => Container(
                color: Colors.grey.shade100,
                child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (_, __, ___) => Container(
                color: Colors.grey.shade200,
                child: const Icon(Icons.broken_image, color: Colors.grey),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabelTile(Map<String, dynamic> card) {
    final isMatched = _matchedIds.contains(card['id']);
    final isSelected = _selectedLabel != null && _selectedLabel!['id'] == card['id'];
    final isWrongFlash = isSelected &&
        _selectedImage != null &&
        _selectedImage!['id'] != _selectedLabel!['id'];

    return GestureDetector(
      onTap: isMatched ? null : () => _tapLabel(card),
      child: Opacity(
        opacity: isMatched ? 0.3 : 1.0,
        child: Container(
          height: 90,
          margin: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isMatched
                ? const Color(0xFF4DB896).withAlpha(25)
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isWrongFlash
                  ? const Color(0xFFE24B4A)
                  : isSelected
                  ? const Color(0xFFD4982E)
                  : isMatched
                  ? const Color(0xFF4DB896)
                  : const Color(0xFF4DB896).withAlpha(60),
              width: 3,
            ),
          ),
          child: Text(
            card['card_title'] ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0D4A56),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF0F7F5),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF4DB896))),
      );
    }

    if (_cards.length < _cardCount) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F7F5),
        appBar: AppBar(
          title: const Text(
            'Matching Game',
            style: TextStyle(color: Colors.white), // Text PUTIH
          ),
          backgroundColor: const Color(0xFF4DB896), // Header HIJAU
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white), // Back button PUTIH
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Need at least 4 flashcards in this module to play matching.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF5E8F9A)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text(
          'Match the Picture',
          style: TextStyle(color: Colors.white), // Text PUTIH
        ),
        backgroundColor: const Color(0xFF4DB896), // Header HIJAU
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white), // Back button PUTIH
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'Tap a picture, then tap its matching name 🥰',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0D4A56)),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '${_matchedIds.length} / $_cardCount matched',
              style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 13),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: _imageItems.map(_buildImageTile).toList(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: _labelItems.map(_buildLabelTile).toList(),
                    ),
                  ),
                ],
              ),
            ),
            if (_finished) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF4DB896).withAlpha(25),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Text('🎉 All matched!',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF4DB896))),
                    const SizedBox(height: 6),
                    Text(
                      _wrongAttempts == 0
                          ? 'Perfect — no mistakes!'
                          : 'Done with $_wrongAttempts mistake(s).',
                      style: const TextStyle(color: Color(0xFF5E8F9A)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _retry,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: const BorderSide(color: Color(0xFF4DB896)),
                      ),
                      child: const Text('PLAY AGAIN', style: TextStyle(color: Color(0xFF4DB896))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                              builder: (_) => RewardsScreen(studentId: _studentId)),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4DB896),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('EARN REWARD 🌳', style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}