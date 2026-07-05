import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../common/supabase_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String role;
  const ForgotPasswordScreen({super.key, required this.role});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();

  bool _isLoading = false;
  bool _emailSent = false;
  bool _showResetForm = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  String _username = '';

  // 🎨 Role-specific colours (only change)
  Color get _brandColor {
    switch (widget.role) {
      case 'student':
        return const Color(0xFF4DB896);
      case 'teacher':
        return const Color(0xFF2C8FA0);
      case 'parent':
        return const Color(0xFFD4982E);
      default:
        return const Color(0xFF2C8FA0);
    }
  }

  Color get _brandColorDark {
    switch (widget.role) {
      case 'student':
        return const Color(0xFF3A9E82);
      case 'teacher':
        return const Color(0xFF1A7A8A);
      case 'parent':
        return const Color(0xFFB8832A);
      default:
        return const Color(0xFF1A7A8A);
    }
  }

  Future<void> _verifyUser() async {
    if (_inputCtrl.text.isEmpty) return;
    setState(() => _isLoading = true);

    try {
      if (widget.role == 'student') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please contact your teacher to reset password.')),
        );
        setState(() => _isLoading = false);
        return;
      }

      _username = _inputCtrl.text.trim().toLowerCase();

      // Check if username exists in profiles table
      final exists = await SupabaseService().checkUsernameExists(_username, widget.role);

      if (!exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Username not found. Please try again.')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // User exists - show reset form
      setState(() {
        _showResetForm = true;
        _isLoading = false;
      });

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final newPass = _newPasswordCtrl.text.trim();
    final confirmPass = _confirmPasswordCtrl.text.trim();

    if (newPass.isEmpty || confirmPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    if (newPass != confirmPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match')),
      );
      return;
    }

    if (newPass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password must be at least 6 characters')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final success = await SupabaseService().resetPasswordDirect(
          _username,
          newPass,
          widget.role
      );

      if (success) {
        setState(() {
          _emailSent = true;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset successfully! Please login.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to reset password. Please try again.')),
        );
        setState(() => _isLoading = false);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.role == 'student') {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F7F5),
        appBar: AppBar(
          title: const Text('Forgot Password'),
          backgroundColor: _brandColor,
        ),
        body: const Center(
          child: Text('Please contact your teacher to reset your password.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Forgot Password',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: _brandColor,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _brandColor.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: _brandColor, shape: BoxShape.circle),
                child: Icon(
                    _emailSent ? Icons.check_circle : Icons.lock_reset_rounded,
                    size: 40,
                    color: Colors.white
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _emailSent
                  ? 'Password Reset Complete!'
                  : _showResetForm
                  ? 'Create New Password'
                  : 'Reset Password',
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0D4A56)),
            ),
            const SizedBox(height: 8),
            Text(
              _emailSent
                  ? 'Your password has been reset successfully.'
                  : _showResetForm
                  ? 'Enter your new password below'
                  : 'Enter your username to reset your password.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 14),
            ),
            const SizedBox(height: 40),

            if (_emailSent) ...[
              const SizedBox(height: 16),
              const Text('Password has been reset successfully!'),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brandColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Back to Login'),
              ),
            ] else if (_showResetForm) ...[
              _buildPasswordField(
                controller: _newPasswordCtrl,
                label: 'New Password',
                obscureText: _obscureNew,
                onToggle: () => setState(() => _obscureNew = !_obscureNew),
              ),
              const SizedBox(height: 16),
              _buildPasswordField(
                controller: _confirmPasswordCtrl,
                label: 'Confirm Password',
                obscureText: _obscureConfirm,
                onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
              ),
              const SizedBox(height: 24),
              _isLoading
                  ? CircularProgressIndicator(color: _brandColor)
                  : _buildPrimaryButton('Reset Password', _resetPassword),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  setState(() {
                    _showResetForm = false;
                    _newPasswordCtrl.clear();
                    _confirmPasswordCtrl.clear();
                  });
                },
                child: Text('Back', style: TextStyle(color: _brandColor)),
              ),
            ] else ...[
              _buildTextField(
                controller: _inputCtrl,
                label: 'Username',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 24),
              _isLoading
                  ? CircularProgressIndicator(color: _brandColor)
                  : _buildPrimaryButton('Verify & Reset', _verifyUser),
            ],

            const SizedBox(height: 16),
            if (!_emailSent && !_showResetForm)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Back to login',
                    style: TextStyle(color: _brandColor)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _brandColor.withAlpha(15),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: Icon(icon, color: _brandColor),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggle,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _brandColor.withAlpha(15),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: Icon(Icons.lock_outline, color: _brandColor),
          suffixIcon: IconButton(
            icon: Icon(
              obscureText ? Icons.visibility_off : Icons.visibility,
              color: const Color(0xFF5E8F9A),
            ),
            onPressed: onToggle,
          ),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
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
            gradient: LinearGradient(
                colors: [_brandColor, _brandColorDark]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: _brandColor.withAlpha(80),
                  blurRadius: 12,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}