import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'parent_view_progress.dart';
import '../common/role_selection_screen.dart';

class ParentDashboard extends StatefulWidget {
  const ParentDashboard({super.key});

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard> {
  final TextEditingController _studentIdCtrl = TextEditingController();

  String _parentUsername = '';
  String _parentName = '';

  List<Map<String, dynamic>> _linkedStudents = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadParentData();
  }

  Future<void> _loadParentData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? username = prefs.getString('username');
    print('🔑 Username from SharedPreferences: $username');

    if (username != null) {
      _parentUsername = username;
      String? password = prefs.getString('password');

      if (password != null) {
        String? name = await SupabaseService().getParentName(username, password);
        print('👤 Parent name from Supabase: $name');
        setState(() => _parentName = name ?? username);
    } else {
      setState(() => _parentName = username);
    }

      await _refreshChildrenProfiles();
    } else {
      print('❌ No username found in SharedPreferences');
      setState(() => _loading = false);
    }
  }

  Future<void> _refreshChildrenProfiles() async {
    print('🔍 _refreshChildrenProfiles called for: $_parentUsername');

    final kidsList = await SupabaseService().getStudentsLinkedToParent(_parentUsername);

    print('📊 kidsList length: ${kidsList.length}');
    print('📊 kidsList: $kidsList');

    setState(() {
      _linkedStudents = kidsList;
      _loading = false;
    });
  }

  Future<void> _addNewChildLink() async {
    final targetId = _studentIdCtrl.text.trim().toLowerCase();
    if (targetId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a student ID')),
      );
      return;
    }

    setState(() => _loading = true);

    print('🔍 Checking if student exists: $targetId');
    final exists = await SupabaseService().studentIdExists(targetId);

    if (!exists) {
      print('❌ Student ID does not exist: $targetId');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Student ID "$targetId" does not exist. Please check the ID and try again.')),
        );
        setState(() => _loading = false);
      }
      return;
    }

    print('✅ Student exists: $targetId');
    print('🔗 Linking parent: $_parentUsername to student: $targetId');

    final success = await SupabaseService().linkParentToStudent(_parentUsername, targetId);
    _studentIdCtrl.clear();

    print('📊 Link success: $success');

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(success ? 'Child linked successfully! 🎉' : 'Failed to link child. The student may already be linked to another parent.')),
      );
    }
    await _refreshChildrenProfiles();
  }

  Future<void> _viewProgress(String studentId) async {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ParentViewProgress(studentId: studentId)));
  }

  Future<void> _logout() async {
    await SupabaseService().signOut();
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
            (route) => false,
      );
    }
  }

  // ✅ Helper: Build initials avatar - BIGGER
  Widget _buildInitialsAvatar(String initials) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: const Color(0xFFD4982E).withAlpha(30),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initials.isNotEmpty ? initials[0].toUpperCase() : '?',
          style: const TextStyle(
            color: Color(0xFFD4982E),
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
      ),
    );
  }

  // ✅ Build child card - TAP TO VIEW FULL REPORT
  Widget _buildChildCard(Map<String, dynamic> kid) {
    final avatarUrl = kid['profile_picture_url'] as String?;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    final name = kid['full_name'] ?? 'Unknown';
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    return GestureDetector(
      onTap: () => _viewProgress(kid['student_id']),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF2C8FA0).withAlpha(30),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2C8FA0).withAlpha(15),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // ✅ Avatar - BIGGER (56x56)
            ClipOval(
              child: hasAvatar
                  ? Image.network(
                avatarUrl!,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => _buildInitialsAvatar(initials),
              )
                  : _buildInitialsAvatar(initials),
            ),
            const SizedBox(width: 16),
            // ✅ Name - BIGGER FONT
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      color: Color(0xFF0D4A56),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to view progress 📊',
                    style: TextStyle(
                      fontSize: 13,
                      color: const Color(0xFF5E8F9A),
                    ),
                  ),
                ],
              ),
            ),
            // ✅ Arrow
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 20,
              color: const Color(0xFFD4982E),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Parent Dashboard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFFD4982E),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout, tooltip: 'Logout'),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ✅ Background image
          Image.asset(
            'assets/images/parent_bg.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              color: const Color(0xFFF0F7F5),
            ),
          ),
          // Content
          _loading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4982E)))
              : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Welcome Header Panel
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFD4982E), Color(0xFFB8832A)]),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: const Color(0xFFD4982E).withAlpha(60), blurRadius: 16, offset: const Offset(0, 8))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hello, $_parentName 👋', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      const Text("Monitor your child's learning progress", style: TextStyle(color: Colors.white70, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ✅ Your Children - VERTICAL LIST with BIGGER cards
                if (_linkedStudents.isNotEmpty) ...[
                  const Text(
                    'Your Children',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D4A56),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // ✅ Subtitle right below "Your Children"
                  Text(
                    'Tap any child to see their full progress report 📊',
                    style: TextStyle(
                      fontSize: 13,
                      color: const Color(0xFF5E8F9A),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ..._linkedStudents.map((kid) => _buildChildCard(kid)).toList(),
                  const SizedBox(height: 20),
                ],

                // ✅ Link Another Child - AT THE BOTTOM
                const Text(
                  'Link Another Child',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0D4A56),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: TextField(
                          controller: _studentIdCtrl,
                          decoration: const InputDecoration(
                            hintText: "Enter child's unique ID",
                            hintStyle: TextStyle(color: Color(0xFF5E8F9A)),
                            prefixIcon: Icon(Icons.add_link_outlined, color: Color(0xFFD4982E)),
                            border: OutlineInputBorder(borderSide: BorderSide.none),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _addNewChildLink,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4982E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      ),
                      child: const Text('Link'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // ✅ Show message when no children linked
                if (_linkedStudents.isEmpty) ...[
                  const SizedBox(height: 40),
                  const Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.family_restroom,
                          size: 64,
                          color: Color(0xFFD4982E),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No children linked to your account yet.',
                          style: TextStyle(
                            color: Color(0xFF5E8F9A),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Use the form below to add your child.',
                          style: TextStyle(
                            color: Color(0xFF5E8F9A),
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        selectedItemColor: const Color(0xFFD4982E),
        unselectedItemColor: const Color(0xFF5E8F9A),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart_outlined), label: 'Report'),
        ],
        currentIndex: 0,
        onTap: (index) {
          if (index == 1 && _linkedStudents.isNotEmpty) {
            _viewProgress(_linkedStudents.first['student_id']);
          }
        },
      ),
    );
  }
}