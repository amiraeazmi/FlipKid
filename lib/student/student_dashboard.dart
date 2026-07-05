import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'modules_screen.dart';
import 'track_progress_screen.dart';
import '../common/role_selection_screen.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  String _studentName = '';
  String _studentId = '';
  // ✅ NEW: holds the teacher-uploaded profile picture URL, if any
  String? _profilePictureUrl;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStudentData();
  }

  Future<void> _loadStudentData() async {
    final prefs = await SharedPreferences.getInstance();
    final storedStudentId = prefs.getString('studentId') ?? '';

    if (storedStudentId.isEmpty) {
      setState(() {
        _studentId = '';
        _studentName = 'Student';
        _isLoading = false;
      });
      return;
    }

    setState(() => _studentId = storedStudentId);

    try {
      final student = await SupabaseService().getStudentById(storedStudentId);
      if (!mounted) return;

      if (student != null) {
        final name = student['full_name'] as String?;
        final avatarUrl = student['profile_picture_url'] as String?;
        setState(() {
          _studentName = name ?? 'Student';
          _profilePictureUrl = (avatarUrl != null && avatarUrl.isNotEmpty) ? avatarUrl : null;
          _isLoading = false;
        });
      } else {
        setState(() {
          _studentName = 'Student';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _studentName = 'Student';
        _isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    await SupabaseService().signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Student Home',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF4DB896),
        automaticallyImplyLeading: false,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Container(
              color: const Color(0xFFF0F7F5),
              child: Image.asset(
                'assets/images/student_bg.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: const Color(0xFFF0F7F5)),
              ),
            ),
          ),
          _isLoading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF4DB896)))
              : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22), // was 20
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xFF4DB896), Color(0xFF3A9E82)]),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0xFF4DB896).withAlpha(60),
                          blurRadius: 16,
                          offset: const Offset(0, 8))
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hello, $_studentName! 👋',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22, // was 20
                                  fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            const Text("Let's learn something today",
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 14)), // was 13
                          ],
                        ),
                      ),
                      // ✅ Show the student's photo
                      _buildAvatar(),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text('What do you want to do?',
                    style: TextStyle(
                        fontSize: 17, // was 16
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0D4A56))),
                const SizedBox(height: 16),
                // ✅ View Flashcards with image
                _buildMenuCard(
                  'View Flashcards',
                  'Learn new words & pictures',
                  'assets/images/view_flashcard.png',
                      () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ModulesScreen(type: 'flashcards'),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // ✅ Practice Quiz with image
                _buildMenuCard(
                  'Practice Quiz',
                  'Take a quiz & earn rewards',
                  'assets/images/practice_quiz.png',
                      () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ModulesScreen(type: 'quiz'),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // ✅ Track My Progress with image
                _buildMenuCard(
                  'Track My Progress',
                  'See your scores & badges',
                  'assets/images/track_progress.png',
                      () {
                    if (_studentId.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Loading profile, please wait...'),
                        ),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TrackProgressScreen(studentId: _studentId),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        selectedItemColor: const Color(0xFF4DB896),
        unselectedItemColor: const Color(0xFF5E8F9A),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.credit_card_outlined), label: 'Cards'),
          BottomNavigationBarItem(
              icon: Icon(Icons.quiz_outlined), label: 'Quiz'),
          BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined), label: 'Progress'),
        ],
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ModulesScreen(type: 'flashcards'),
              ),
            );
          }
          if (index == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ModulesScreen(type: 'quiz'),
              ),
            );
          }
          if (index == 3) {
            if (_studentId.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Loading profile, please wait...'),
                ),
              );
              return;
            }
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrackProgressScreen(studentId: _studentId),
              ),
            );
          }
        },
      ),
    );
  }

  // ✅ Shows the student's uploaded photo
  Widget _buildAvatar() {
    if (_profilePictureUrl == null) {
      return const Text('🧑‍🎓', style: TextStyle(fontSize: 44)); // was 40
    }
    return ClipOval(
      child: Image.network(
        _profilePictureUrl!,
        width: 60, // was 56
        height: 60, // was 56
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: 60,
            height: 60,
            color: Colors.white24,
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) =>
        const Text('🧑‍🎓', style: TextStyle(fontSize: 44)),
      ),
    );
  }

  // ✅ Menu card with small size increase
  Widget _buildMenuCard(
      String title,
      String subtitle,
      String imagePath,
      VoidCallback onTap,
      ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(22), // was 20
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C8FA0).withAlpha(25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // ✅ Square image – slightly bigger
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                imagePath,
                width: 56, // was 52
                height: 56, // was 52
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(width: 56, height: 56, color: Colors.grey.shade200),
              ),
            ),
            const SizedBox(width: 18), // was 16
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17, // was 16
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D4A56),
                    ),
                  ),
                  const SizedBox(height: 3), // was 2
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF5E8F9A),
                      fontSize: 14, // was 13
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 18, // was 16
              color: const Color(0xFF2C8FA0).withAlpha(150),
            ),
          ],
        ),
      ),
    );
  }
}