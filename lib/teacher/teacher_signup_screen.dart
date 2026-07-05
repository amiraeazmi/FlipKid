import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ For status bar styling
import '../common/supabase_service.dart';
import 'teacher_login_screen.dart';

class TeacherSignupScreen extends StatefulWidget {
  const TeacherSignupScreen({super.key});

  @override
  State<TeacherSignupScreen> createState() => _TeacherSignupScreenState();
}

class _TeacherSignupScreenState extends State<TeacherSignupScreen> {
  final TextEditingController _nameSuffixCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _fullNameCtrl = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool? _usernameAvailable;

  static const String _prefix = 'teacher_';

  bool _isValidSuffix(String suffix) {
    final regex = RegExp(r'^[a-z][a-z0-9._]*[a-z0-9]$');
    return regex.hasMatch(suffix);
  }

  // ── Lifecycle ──────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    // Make status bar transparent so teal hero bleeds all the way up
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark, // iOS
      ),
    );
  }

  @override
  void dispose() {
    // Reset status bar style when leaving
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    // Dispose controllers
    _fullNameCtrl.dispose();
    _nameSuffixCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  // ── Core logic (unchanged) ──────────────────────────────────────
  Future<void> _doSignup() async {
    final suffix = _nameSuffixCtrl.text.trim().toLowerCase();
    final password = _passCtrl.text;
    final fullName = _fullNameCtrl.text.trim();

    if (suffix.isEmpty || password.isEmpty || fullName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    if (!_isValidSuffix(suffix)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'After "teacher_", you must:\n'
                '• Start with a letter\n'
                '• Use only lowercase letters, numbers, dots (.) or underscores (_)\n'
                '• End with a letter or number\n'
                '• Example: ahmad → teacher_ahmad',
          ),
          duration: Duration(seconds: 5),
        ),
      );
      return;
    }

    final fullUsername = '$_prefix$suffix';

    setState(() => _isLoading = true);

    final available = await SupabaseService().isUsernameAvailable(fullUsername);
    if (!mounted) return;

    if (!available) {
      setState(() {
        _isLoading = false;
        _usernameAvailable = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$fullUsername" is already taken. Please choose a different name.')),
      );
      return;
    }

    final result = await SupabaseService().signUpAsTeacher(fullUsername, password, fullName);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Teacher account created! Please log in.')),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const TeacherLoginScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signup failed. Please try again.')),
      );
    }
  }

  // ── Build ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // Get top padding (status bar height) so hero section fills behind it
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      // ── Transparent AppBar — sits on top of the teal hero ──
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        // No title here — title lives inside the hero section below
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── Teal hero with rounded bottom ──
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                top: topPadding + 56, // status bar + AppBar height
                bottom: 36,
                left: 24,
                right: 24,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF2C8FA0),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(36),
                  bottomRight: Radius.circular(36),
                ),
              ),
              child: Column(
                children: [
                  // Title (no back button – AppBar handles it)
                  const Text(
                    'Teacher Sign Up',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Teacher avatar
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withAlpha(40),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/teacher.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Create Teacher Account',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Register as a teacher to manage students and flashcards',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),

            // ── Form section ──
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
              child: Column(
                children: [
                  _buildField(
                    _fullNameCtrl,
                    'Full Name',
                    Icons.badge_outlined,
                  ),
                  const SizedBox(height: 16),
                  _buildPrefixedField(
                    controller: _nameSuffixCtrl,
                    prefix: _prefix,
                    hint: 'your name (e.g., ahmad)',
                    icon: Icons.person_outline,
                  ),
                  const SizedBox(height: 8),
                  if (_usernameAvailable == false)
                    const Padding(
                      padding: EdgeInsets.only(left: 12, bottom: 4),
                      child: Row(
                        children: [
                          Icon(Icons.cancel, size: 14, color: Colors.red),
                          SizedBox(width: 4),
                          Text('Username already taken', style: TextStyle(fontSize: 12, color: Colors.red)),
                        ],
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(left: 12),
                      child: Text(
                        'Your login username will be teacher_ahmad (example)',
                        style: TextStyle(fontSize: 12, color: Color(0xFF5E8F9A)),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _buildField(
                    _passCtrl,
                    'Password',
                    Icons.lock_outline,
                    obscure: _obscurePassword,
                    suffix: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _isLoading
                      ? const CircularProgressIndicator(color: Color(0xFF2C8FA0))
                      : SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _doSignup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C8FA0),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Sign Up',
                        style: TextStyle(fontSize: 16, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const TeacherLoginScreen()),
                    ),
                    child: const Text(
                      'Already have an account? Log in',
                      style: TextStyle(color: Color(0xFF2C8FA0)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Widgets (unchanged) ──────────────────────────────────────────
  Widget _buildField(TextEditingController ctrl, String label, IconData icon,
      {bool obscure = false, Widget? suffix}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: TextField(
        controller: ctrl,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: Icon(icon, color: const Color(0xFF2C8FA0)),
          suffixIcon: suffix,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildPrefixedField({
    required TextEditingController controller,
    required String prefix,
    required String hint,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(icon, color: const Color(0xFF2C8FA0), size: 22),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              prefix,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0D4A56)),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(color: Color(0xFF5E8F9A)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}