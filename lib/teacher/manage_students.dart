import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../common/supabase_service.dart';

class ManageStudentsScreen extends StatefulWidget {
  const ManageStudentsScreen({super.key});

  @override
  State<ManageStudentsScreen> createState() => _ManageStudentsScreenState();
}

class _ManageStudentsScreenState extends State<ManageStudentsScreen> {
  final TextEditingController _idCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  String _category = 'Autism';
  List<Map<String, dynamic>> _students = [];
  bool _loading = true;
  bool _saving = false;
  bool _isEditing = false;
  String _editingStudentId = '';
  String _teacherId = '';

  // Password visibility
  bool _obscurePassword = true;

  // Profile picture
  // ✅ FIX: use bytes instead of dart:io File — File/FileImage do not work
  // on Flutter Web (no real filesystem there), which was causing the
  // minified "method not found" crash in the release web build.
  Uint8List? _selectedImageBytes;
  String? _existingAvatarUrl;

  final List<String> _categories = [
    'Autism', 'ADHD', 'Dyslexia', 'Down Syndrome',
    'Global Developmental Delay', 'Speech Delay', 'Visual Impairment',
    'Hearing Impairment', 'Physical Disability', 'Learning Disability',
    'Emotional Disturbance', 'Other'
  ];

  @override
  void initState() {
    super.initState();
    _loadTeacherId();
  }

  Future<void> _loadTeacherId() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _teacherId = prefs.getString('userId') ?? '');
    await _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _loading = true);
    var list = await SupabaseService().getAllStudents(teacherId: _teacherId);
    if (!mounted) return;
    setState(() {
      _students = list;
      _loading = false;
    });
  }

  // Pick image from gallery — works on both web and mobile since we
  // read bytes directly instead of relying on a real file path.
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 300,
      maxHeight: 300,
      imageQuality: 80,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
      });
    }
  }

  // Upload profile picture to Supabase Storage
  Future<String?> _uploadProfilePicture(Uint8List bytes, String studentId) async {
    try {
      final fileName = '${studentId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final publicUrl = await SupabaseService().uploadProfilePicture(bytes, fileName);
      return publicUrl;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
      }
      return null;
    }
  }

  // Build avatar picker widget
  Widget _buildAvatarPicker() {
    final hasImage = _selectedImageBytes != null || _existingAvatarUrl != null;
    return GestureDetector(
      onTap: _pickImage,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.grey.shade200,
            backgroundImage: _selectedImageBytes != null
                ? MemoryImage(_selectedImageBytes!) as ImageProvider<Object>
                : (_existingAvatarUrl != null && _existingAvatarUrl!.isNotEmpty
                ? NetworkImage(_existingAvatarUrl!) as ImageProvider<Object>
                : null),
            child: !hasImage
                ? Icon(Icons.add_a_photo, size: 30, color: Colors.grey.shade600)
                : null,
          ),
          if (hasImage)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Color(0xFF2C8FA0),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addStudent() async {
    final suffix = _idCtrl.text.trim();
    if (suffix.isEmpty || _nameCtrl.text.isEmpty || _passCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields including password')),
      );
      return;
    }
    setState(() => _saving = true);
    final paddedSuffix = suffix.padLeft(2, '0');
    final fullId = 'DP$paddedSuffix';
    try {
      // 1. Add student
      await SupabaseService().addStudent(
        fullId,
        _nameCtrl.text.trim(),
        _category,
        _passCtrl.text.trim(),
        _teacherId,
      );

      // 2. Upload profile picture if selected
      if (_selectedImageBytes != null) {
        final url = await _uploadProfilePicture(_selectedImageBytes!, fullId);
        if (url != null) {
          await SupabaseService().updateStudentProfilePicture(
            studentId: fullId,
            profilePictureUrl: url,
            requesterRole: 'teacher',
            requesterId: _teacherId,
          );
        }
      }

      _clearForm();
      await _loadStudents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student added successfully ✅')),
        );
      }
    } catch (e) {
      if (mounted) {
        final isDuplicate = e.toString().contains('DUPLICATE_ID') ||
            e.toString().toLowerCase().contains('already exists');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isDuplicate
                ? '❌ Student ID "$fullId" already taken. Use a different ID.'
                : 'Error: $e'),
            backgroundColor: isDuplicate ? const Color(0xFFD4982E) : Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _updateStudent() async {
    if (_editingStudentId.isEmpty || _nameCtrl.text.isEmpty) return;
    setState(() => _saving = true);
    try {
      final suffix = _idCtrl.text.trim();
      final paddedSuffix = suffix.padLeft(2, '0');
      final newId = 'DP$paddedSuffix';
      final oldId = _editingStudentId;

      // 1. Update name and category
      await SupabaseService().updateStudent(oldId, _nameCtrl.text.trim(), _category);

      // 2. If ID changed, update it
      final finalId = newId != oldId ? newId : oldId;
      if (newId != oldId) {
        await SupabaseService().updateStudentId(oldId, newId);
      }

      // 3. Upload new profile picture if selected
      if (_selectedImageBytes != null) {
        final url = await _uploadProfilePicture(_selectedImageBytes!, finalId);
        if (url != null) {
          await SupabaseService().updateStudentProfilePicture(
            studentId: finalId,
            profilePictureUrl: url,
            requesterRole: 'teacher',
            requesterId: _teacherId,
          );
        }
      }

      _clearForm();
      await _loadStudents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student updated ✅')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteStudent(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Student?'),
        content: Text('This will permanently delete student "$id" and their login account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await SupabaseService().deleteStudent(id);
      await _loadStudents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Student deleted')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _editStudent(Map<String, dynamic> student) {
    setState(() {
      _isEditing = true;
      _editingStudentId = student['student_id'];
      String idWithoutPrefix = student['student_id'].replaceAll(RegExp(r'^DP', caseSensitive: false), '');
      _idCtrl.text = idWithoutPrefix;
      _nameCtrl.text = student['full_name'];
      _category = student['learning_category'];
      _passCtrl.text = student['password'] ?? 'N/A';
      _obscurePassword = false;
      // Load existing avatar
      _existingAvatarUrl = student['profile_picture_url'] as String?;
      _selectedImageBytes = null;
    });
  }

  void _clearForm() {
    setState(() {
      _isEditing = false;
      _editingStudentId = '';
      _idCtrl.clear();
      _nameCtrl.clear();
      _passCtrl.clear();
      _category = 'Autism';
      _obscurePassword = true;
      // Reset avatar
      _selectedImageBytes = null;
      _existingAvatarUrl = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Manage Students', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF2C8FA0),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          if (_isEditing)
            TextButton(
              onPressed: _clearForm,
              child: const Text('Cancel', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF2C8FA0)))
                : _students.isEmpty
                ? const Center(child: Text('No students yet', style: TextStyle(color: Color(0xFF5E8F9A))))
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _students.length,
              itemBuilder: (ctx, i) {
                var s = _students[i];
                final avatarUrl = s['profile_picture_url'] as String?;
                final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(10), blurRadius: 6, offset: const Offset(0, 2))],
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: hasAvatar ? null : const Color(0xFF2C8FA0).withAlpha(20),
                      backgroundImage: hasAvatar
                          ? NetworkImage(avatarUrl!) as ImageProvider<Object>
                          : null,
                      child: hasAvatar
                          ? null
                          : Text(s['full_name'][0], style: const TextStyle(color: Color(0xFF2C8FA0), fontWeight: FontWeight.w700)),
                    ),
                    title: Text(s['full_name'], style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0D4A56))),
                    subtitle: Text('ID: ${s['student_id'].toUpperCase()} • ${s['learning_category']}', style: const TextStyle(color: Color(0xFF5E8F9A))),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit_outlined, color: Color(0xFF2C8FA0)), onPressed: () => _editStudent(s)),
                        IconButton(icon: const Icon(Icons.delete_outline, color: Color(0xFFD4982E)), onPressed: () => _deleteStudent(s['student_id'])),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_isEditing ? 'Edit Student' : 'Add Student', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF0D4A56))),
                const SizedBox(height: 14),

                // Avatar picker
                Center(
                  child: Column(
                    children: [
                      _buildAvatarPicker(),
                      const SizedBox(height: 6),
                      Text(
                        _isEditing ? 'Tap to change photo' : 'Tap to add photo',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF5E8F9A)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                _buildPrefixedIdField(),
                const SizedBox(height: 12),
                _buildFormField(
                  _nameCtrl,
                  'Full Name',
                  Icons.person_outline,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),
                _buildPasswordField(),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: const Color(0xFFF0F7F5), borderRadius: BorderRadius.circular(12)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _category,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF2C8FA0)),
                      items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(color: Color(0xFF0D4A56))))).toList(),
                      onChanged: (v) => setState(() => _category = v!),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: _saving ? null : (_isEditing ? _updateStudent : _addStudent),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF2C8FA0), Color(0xFF1A7A8A)]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _saving
                        ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
                        : Text(_isEditing ? 'Update Student' : 'Add Student', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
                if (_isEditing)
                  TextButton(
                    onPressed: _clearForm,
                    child: const Text('Cancel Edit', style: TextStyle(color: Color(0xFFD4982E))),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----- Student ID field – shows "DP" prefix only in ADD mode -----
  Widget _buildPrefixedIdField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          const Icon(Icons.badge_outlined, color: Color(0xFF2C8FA0), size: 22),
          const SizedBox(width: 12),
          if (!_isEditing)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7F5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'DP',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0D4A56)),
              ),
            ),
          Expanded(
            child: TextField(
              controller: _idCtrl,
              enabled: true,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              decoration: InputDecoration(
                hintText: '01',
                hintStyle: const TextStyle(color: Color(0xFF5E8F9A)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                labelText: _isEditing ? 'Student ID (number only)' : null,
                labelStyle: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 12),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  // ----- Generic form field – with optional textCapitalization -----
  Widget _buildFormField(
      TextEditingController ctrl,
      String label,
      IconData icon, {
        bool enabled = true,
        bool obscure = false,
        TextCapitalization textCapitalization = TextCapitalization.none,
      }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: TextField(
        controller: ctrl,
        enabled: enabled,
        obscureText: obscure,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: Icon(icon, color: const Color(0xFF2C8FA0)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  // ----- Password field – with eye toggle (only in Add mode) -----
  Widget _buildPasswordField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: TextField(
        controller: _passCtrl,
        enabled: !_isEditing,
        obscureText: _obscurePassword,
        decoration: InputDecoration(
          labelText: _isEditing ? 'Current Password (read-only)' : 'Password',
          labelStyle: const TextStyle(color: Color(0xFF5E8F9A)),
          prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2C8FA0)),
          suffixIcon: _isEditing
              ? const Icon(Icons.visibility, color: Color(0xFF2C8FA0))
              : IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_off : Icons.visibility,
              color: const Color(0xFF5E8F9A),
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }
}
