import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ For status bar styling
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';
import 'parent_dashboard.dart';

class ParentSignupScreen extends StatefulWidget {
  const ParentSignupScreen({super.key});

  @override
  State<ParentSignupScreen> createState() => _ParentSignupScreenState();
}

class _ParentSignupScreenState extends State<ParentSignupScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _usernameSuffixCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _studentIdCtrl = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;

  static const String _prefix = 'parent_';

  // ── Lifecycle ──────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    // Make status bar transparent so hero bleeds all the way up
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
    _nameCtrl.dispose();
    _usernameSuffixCtrl.dispose();
    _passwordCtrl.dispose();
    _studentIdCtrl.dispose();
    super.dispose();
  }

  // ── Core logic ──────────────────────────────────────────────────────
  Future<void> _handleSignUp() async {
    final name = _nameCtrl.text.trim();
    final suffix = _usernameSuffixCtrl.text.trim().toLowerCase();
    final password = _passwordCtrl.text.trim();
    final studentId = _studentIdCtrl.text.trim();

    if (name.isEmpty || suffix.isEmpty || password.isEmpty || studentId.isEmpty) {
      _showSnackbar('Please fill in all fields.');
      return;
    }
    if (password.length < 6) {
      _showSnackbar('Password must be at least 6 characters.');
      return;
    }

    final username = '$_prefix$suffix';

    setState(() => _isLoading = true);

    try {
      // ✅ FIXED: Use getStudentByIdPublic() which uses SECURITY DEFINER RPC
      // so it bypasses RLS and works even when user is not authenticated yet.
      final student = await SupabaseService().getStudentByIdPublic(studentId);
      if (!mounted) return;

      if (student == null) {
        _showSnackbar('❌ Student ID not found. Please check the ID and try again.');
        setState(() => _isLoading = false);
        return;
      }

      final result = await SupabaseService().signUpAsParent(
        username,
        password,
        name,
        [studentId],
      );
      if (!mounted) return;

      if (result == null) {
        _showSnackbar('Username already taken or sign-up failed.');
        setState(() => _isLoading = false);
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;

      await prefs.setString('username', username);
      await prefs.setString('role', 'parent');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🎉 Account created! Linked to ${student['full_name']}.'),
            backgroundColor: const Color(0xFF4DB896),
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ParentDashboard()),
        );
      }
    } catch (e) {
      if (mounted) _showSnackbar('Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackbar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFD4982E),
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // Get top padding (status bar height) so hero section fills behind it
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      // ── Transparent AppBar — sits on top of the hero ──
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
            // ── Hero with rounded bottom ──
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                top: topPadding + 56, // status bar + AppBar height
                bottom: 36,
                left: 24,
                right: 24,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFFD4982E), // Parent gold
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(36),
                  bottomRight: Radius.circular(36),
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    'Parent Sign Up',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Parent avatar
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withAlpha(40),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/parent.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Create Parent Account',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Link your child\'s existing student ID during signup.\nYou can add more children later from the dashboard.',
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Full Name field with auto-capitalization
                  _buildTextField(
                    controller: _nameCtrl,
                    label: 'Full Name',
                    icon: Icons.person_outline,
                    textCapitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: 18),

                  // Prefixed username field
                  _buildPrefixedField(
                    controller: _usernameSuffixCtrl,
                    prefix: _prefix,
                    hint: 'your name (e.g., john)',
                    icon: Icons.account_circle_outlined,
                  ),
                  const SizedBox(height: 6),
                  const Padding(
                    padding: EdgeInsets.only(left: 12),
                    child: Text(
                      'Your login username will be parent_john (example)',
                      style: TextStyle(fontSize: 12, color: Color(0xFF5E8F9A)),
                    ),
                  ),
                  const SizedBox(height: 18),

                  _buildTextField(
                    controller: _passwordCtrl,
                    label: 'Password',
                    icon: Icons.lock_outline,
                    obscureText: _obscurePassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: const Color(0xFF5E8F9A),
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildTextField(
                    controller: _studentIdCtrl,
                    label: "Child's Student ID",
                    icon: Icons.link,
                    hint: 'Enter the unique ID given to your child',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '⚠️ The student ID must already exist in our system.',
                    style: TextStyle(color: Color(0xFFD4982E), fontSize: 12),
                  ),
                  const SizedBox(height: 28),

                  _isLoading
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4982E)))
                      : _buildPrimaryButton('Sign Up', _handleSignUp),

                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Already have an account?',
                        style: TextStyle(color: Color(0xFF5E8F9A)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Login',
                          style: TextStyle(color: Color(0xFFD4982E)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Widgets ──────────────────────────────────────────────────────────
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
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C8FA0).withAlpha(15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(icon, color: const Color(0xFFD4982E), size: 22),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              prefix,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0D4A56),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(color: Color(0xFF5E8F9A)),
                border: InputBorder.none,
                contentPadding:
                const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    bool obscureText = false,
    Widget? suffixIcon,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2C8FA0).withAlpha(15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: Icon(icon, color: const Color(0xFFD4982E)),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildPrimaryButton(String label, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD4982E), Color(0xFFB8832A)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD4982E).withAlpha(80),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}