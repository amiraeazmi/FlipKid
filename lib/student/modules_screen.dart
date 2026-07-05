import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../common/supabase_service.dart';
import 'student_flashcard.dart';
import 'quiz_screen.dart';

class ModulesScreen extends StatefulWidget {
  final String type;
  const ModulesScreen({super.key, required this.type});

  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  List<Map<String, dynamic>> _modules = [];
  bool _loading = true;
  String _studentId = '';

  // Color palette for fallback cards
  final List<Color> _cardColors = [
    const Color(0xFF2C8FA0),
    const Color(0xFF4DB896),
    const Color(0xFFD4982E),
    const Color(0xFFE57373),
    const Color(0xFF9575CD),
    const Color(0xFF4A90D9),
    const Color(0xFFFF6B6B),
    const Color(0xFF20B2AA),
  ];

  @override
  void initState() {
    super.initState();
    _loadStudentId();
    _loadModules();
  }

  Future<void> _loadStudentId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() => _studentId = prefs.getString('studentId') ?? '');
  }

  Future<void> _loadModules() async {
    final all = await SupabaseService().getAllModules();
    final modulesWithCards = <Map<String, dynamic>>[];

    for (var mod in all) {
      final cards = await SupabaseService().getFlashcards(mod['id']);
      if (cards.isNotEmpty) {
        final firstCard = cards.first;
        modulesWithCards.add({
          ...mod,
          'card_count': cards.length,
          'cover_image': firstCard['image_url'] ?? '',
        });
      }
    }

    setState(() {
      _modules = modulesWithCards;
      _loading = false;
    });
  }

  Future<void> _openFlashcards(int moduleId) async {
    if (_studentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Student not logged in')),
      );
      return;
    }
    final moduleName = _modules.firstWhere((m) => m['id'] == moduleId)['name'];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentFlashcardScreen(
          studentId: _studentId,
          moduleNo: moduleId,
          moduleName: moduleName,
        ),
      ),
    );
  }

  Color _getCardColor(int index) {
    return _cardColors[index % _cardColors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: Text(
          widget.type == 'flashcards' ? 'View Flashcards' : 'Practice Quiz',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF4DB896),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF4DB896)))
          : _modules.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.card_travel, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'No modules available.\nTeacher must create modules and add flashcards first.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF5E8F9A)),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _modules.length,
        itemBuilder: (ctx, i) {
          final mod = _modules[i];
          final coverImage = mod['cover_image'] as String?;
          final hasImage = coverImage != null && coverImage.isNotEmpty && coverImage.startsWith('http');
          final cardColor = _getCardColor(i);
          final cardCount = mod['card_count'] ?? 0;

          return GestureDetector(
            onTap: () {
              if (widget.type == 'flashcards') {
                _openFlashcards(mod['id']);
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuizScreen(moduleNo: mod['id']),
                  ),
                );
              }
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: cardColor.withAlpha(25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Cover image or colored icon
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: hasImage
                        ? CachedNetworkImage(
                      imageUrl: coverImage!,
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 60,
                        height: 60,
                        color: cardColor,
                        child: const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          widget.type == 'flashcards'
                              ? Icons.card_travel
                              : Icons.quiz,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    )
                        : Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        widget.type == 'flashcards'
                            ? Icons.card_travel
                            : Icons.quiz,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Module info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mod['name'],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0D4A56),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              widget.type == 'flashcards'
                                  ? Icons.card_travel
                                  : Icons.quiz,
                              size: 14,
                              color: const Color(0xFF5E8F9A),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$cardCount ${widget.type == 'flashcards' ? 'cards' : 'quizzes'}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF5E8F9A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Arrow
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                    color: const Color(0xFF2C8FA0).withAlpha(150),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
