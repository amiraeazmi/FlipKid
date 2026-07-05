import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'manage_students.dart';
import 'manage_flashcards.dart';
import 'progress_report.dart';
import '../common/role_selection_screen.dart';

class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<TeacherDashboard> {
  String _teacherName = 'Teacher';

  @override
  void initState() {
    super.initState();
    _loadTeacherName();
  }

  Future<void> _loadTeacherName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('userName') ?? 'Teacher';
    if (mounted) setState(() => _teacherName = name);
  }

  Future<void> _logout(BuildContext context) async {
    await SupabaseService().signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
            (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Teacher Dashboard',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF2C8FA0),
        automaticallyImplyLeading: false,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => _logout(context),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/teacher_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              color: const Color(0xFFF0F7F5),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header card ──
                TeacherHeaderCard(teacherName: _teacherName),
                const SizedBox(height: 28),
                const Text('Quick Actions',
                    style: TextStyle(
                        fontSize: 17, // was 16
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0D4A56))),
                const SizedBox(height: 18), // was 16
                _buildMenuCard(
                  context,
                  'Manage Students',
                  'Add, view & remove students',
                  'assets/images/manage_student.png',
                      () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ManageStudentsScreen())),
                ),
                const SizedBox(height: 16), // was 14
                _buildMenuCard(
                  context,
                  'Manage Flashcards',
                  'Add, edit & organise modules and cards',
                  'assets/images/manage_flashcard.png',
                      () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ManageFlashcardsScreen())),
                ),
                const SizedBox(height: 16), // was 14
                _buildMenuCard(
                  context,
                  'Overall Progress',
                  'View class performance & scores',
                  'assets/images/overall_progress.png',
                      () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ProgressReportScreen())),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        selectedItemColor: const Color(0xFF2C8FA0),
        unselectedItemColor: const Color(0xFF5E8F9A),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: 'Students'),
          BottomNavigationBarItem(icon: Icon(Icons.card_travel), label: 'Cards'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart_outlined), label: 'Report'),
        ],
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageStudentsScreen()));
          if (index == 2) Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageFlashcardsScreen()));
          if (index == 3) Navigator.push(context, MaterialPageRoute(builder: (_) => const ProgressReportScreen()));
        },
      ),
    );
  }

  Widget _buildMenuCard(
      BuildContext context,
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
                  Text(title,
                      style: const TextStyle(
                          fontSize: 17, // was 16
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0D4A56))),
                  const SizedBox(height: 3), // was 2
                  Text(subtitle,
                      style: const TextStyle(
                          color: Color(0xFF5E8F9A), fontSize: 14)), // was 13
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

// ── Reusable header widget ──────────────────────────────────────────────────
//
// Use this on any page:
//
//   TeacherHeaderCard(teacherName: 'Cikgu Anis')
//
// Parameters:
//   teacherName  — pulled from SharedPreferences key 'userName'
//   subtitle     — optional, defaults to 'Manage your class from here'
//   icon         — optional, defaults to Icons.cast_for_education_rounded
//
// ---------------------------------------------------------------------------

class TeacherHeaderCard extends StatelessWidget {
  final String teacherName;
  final String subtitle;
  final IconData icon;

  const TeacherHeaderCard({
    super.key,
    required this.teacherName,
    this.subtitle = 'Manage your class from here',
    this.icon = Icons.cast_for_education_rounded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22), // was 20
      decoration: BoxDecoration(
        color: const Color(0xFF2C8FA0),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332C8FA0),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon tile
          Container(
            width: 56, // was 52
            height: 56, // was 52
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(50),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white, size: 30), // was 28
          ),
          const SizedBox(width: 18), // was 16
          // Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome back',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 13, // was 12
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  teacherName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22, // was 20
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13, // was 12
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}