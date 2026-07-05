import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ ADD THIS
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'rewards_screen.dart';

class QuizScreen extends StatefulWidget {
  final int moduleNo;
  const QuizScreen({super.key, required this.moduleNo});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<Map<String, dynamic>> _questions = [];
  List<String> _allWordsInModule = [];
  int _currentIndex = 0;
  int _score = 0;
  bool _answered = false;
  bool _isFinishing = false;
  String? _selectedAnswer;
  String _feedback = '';
  String _studentId = '';

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    // ✅ Set status bar to match student green
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0xFF4DB896),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );
    _loadStudentId();
    _loadQuestions();
  }

  @override
  void dispose() {
    // ✅ Reset status bar when leaving
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );
    super.dispose();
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

  Future<void> _loadQuestions() async {
    final cards = await SupabaseService().getFlashcards(widget.moduleNo);
    final allTitles = cards.map((c) => c['card_title'] as String).toList();
    setState(() {
      _questions = cards;
      _allWordsInModule = allTitles;
    });
  }

  List<String> _getOptions(int currentIndex) {
    final correct = _questions[currentIndex]['card_title'] as String;
    final otherWords = _allWordsInModule.where((w) => w != correct).toList();
    otherWords.shuffle();
    final wrongOptions = otherWords.take(3).toList();
    final fallback = ['Dog', 'Cat', 'Ball', 'House', 'Car', 'Sun', 'Moon'];
    while (wrongOptions.length < 3) {
      for (var fb in fallback) {
        if (!wrongOptions.contains(fb) && fb != correct) {
          wrongOptions.add(fb);
          if (wrongOptions.length == 3) break;
        }
      }
    }
    final options = [correct, ...wrongOptions];
    options.shuffle();
    return options;
  }

  void _checkAnswer(String selected) {
    if (_answered) return;
    final isCorrect = selected == _questions[_currentIndex]['card_title'];
    setState(() {
      _answered = true;
      _selectedAnswer = selected;
      if (isCorrect) {
        _score++;
        _feedback = 'correct';
      } else {
        _feedback = 'wrong';
      }
    });
    Future.delayed(const Duration(seconds: 1), () {
      if (_currentIndex < _questions.length - 1) {
        setState(() {
          _currentIndex++;
          _answered = false;
          _selectedAnswer = null;
          _feedback = '';
        });
      } else {
        _finishQuiz();
      }
    });
  }

  Future<void> _finishQuiz() async {
    setState(() => _isFinishing = true);
    await _saveResult();
    _goToRewards();
  }

  void _goToRewards() {
    if (_navigated || !mounted) return;
    _navigated = true;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => RewardsScreen(studentId: _studentId)),
    );
  }

  Future<void> _saveResult() async {
    if (_studentId.isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('studentId') ?? '';
      if (stored.isNotEmpty) {
        _studentId = stored;
      } else {
        final user = SupabaseService().client.auth.currentUser;
        if (user != null && user.email != null && user.email!.endsWith('@flipkid.local')) {
          _studentId = user.email!.replaceAll('@flipkid.local', '');
          await prefs.setString('studentId', _studentId);
        }
      }
    }

    if (_studentId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student ID not found – cannot save progress')),
        );
      }
      return;
    }

    final percentage = (_score / _questions.length * 100).toInt();
    try {
      await SupabaseService().saveProgress(_studentId, widget.moduleNo, percentage);
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ Quiz save error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save progress: $e')),
        );
      }
    }
  }

  Widget _buildImage(String imageUrl) {
    if (imageUrl.isEmpty) {
      return Container(
        height: 180,
        color: Colors.grey.shade200,
        child: const Icon(Icons.image, size: 60, color: Colors.grey),
      );
    }
    return CachedNetworkImage(
      imageUrl: imageUrl,
      height: 180,
      width: double.infinity,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(
        height: 180,
        color: Colors.grey.shade100,
        child: const Center(child: CircularProgressIndicator()),
      ),
      errorWidget: (_, __, ___) => Container(
        height: 180,
        color: Colors.grey.shade200,
        child: const Icon(Icons.broken_image, size: 60),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty || _isFinishing) {
      return const Scaffold(
        backgroundColor: Color(0xFFF0F7F5),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF4DB896))),
      );
    }

    final q = _questions[_currentIndex];
    final imageUrl = q['image_url'] ?? '';
    final options = _getOptions(_currentIndex);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: Text('Quiz — Module ${widget.moduleNo}'),
        backgroundColor: const Color(0xFF4DB896),
        foregroundColor: Colors.white, // ✅ Ensures text/back button are white
        elevation: 0, // ✅ Removes shadow for cleaner look
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Question ${_currentIndex + 1} of ${_questions.length}',
                    style: const TextStyle(color: Color(0xFF5E8F9A))),
                Text('Score: $_score',
                    style: const TextStyle(color: Color(0xFF4DB896), fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              backgroundColor: const Color(0xFFB5D4F4),
              color: const Color(0xFF4DB896),
              minHeight: 6,
              borderRadius: BorderRadius.circular(10),
            ),
            const SizedBox(height: 32),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF4DB896).withAlpha(30),
                      blurRadius: 16,
                      offset: const Offset(0, 8))
                ],
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    child: _buildImage(imageUrl),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'What is this?',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w600, color: Color(0xFF0D4A56)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            ...options.map((opt) {
              Color? bg;
              Color textColor = const Color(0xFF0D4A56);
              if (_answered && opt == _selectedAnswer) {
                bg = _feedback == 'correct' ? const Color(0xFF4DB896) : const Color(0xFFE24B4A);
                textColor = Colors.white;
              } else if (_answered && opt == q['card_title']) {
                bg = const Color(0xFF4DB896);
                textColor = Colors.white;
              }
              return GestureDetector(
                onTap: () => _checkAnswer(opt),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                  decoration: BoxDecoration(
                    color: bg ?? Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: bg != null
                          ? Colors.transparent
                          : const Color(0xFF4DB896).withAlpha(60),
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0xFF4DB896).withAlpha(10),
                          blurRadius: 6,
                          offset: const Offset(0, 2)),
                    ],
                  ),
                  child: Text(opt,
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600, color: textColor)),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}