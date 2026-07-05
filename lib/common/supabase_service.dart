import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  SupabaseClient get client => Supabase.instance.client;
  final String _bucketName = 'flashcards';

  // ---------- AUTH ----------
  Future<Map<String, dynamic>?> signInWithEmail(String email, String password) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final response = await client.auth.signInWithPassword(email: cleanEmail, password: password);
      final user = response.user;
      if (user == null) return null;

      var profile = await client.from('profiles').select('role, student_id').eq('id', user.id).maybeSingle();

      String? studentId = profile?['student_id'] as String?;

      if (studentId == null || studentId.isEmpty) {
        final emailLocal = user.email;
        if (emailLocal != null && emailLocal.endsWith('@flipkid.local')) {
          final extractedId = emailLocal.substring(0, emailLocal.length - '@flipkid.local'.length);
          final student = await client.from('students').select('student_id').eq('student_id', extractedId).maybeSingle();
          if (student != null) {
            studentId = student['student_id'] as String;
            await client.from('profiles').update({'student_id': studentId}).eq('id', user.id);
            profile = await client.from('profiles').select('role, student_id').eq('id', user.id).maybeSingle();
          }
        }
      }

      return {
        'id': user.id,
        'role': profile?['role'] as String? ?? 'student',
        'student_id': studentId ?? '',
      };
    } catch (e) {
      if (kDebugMode) debugPrint('signInWithEmail error: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> signUpAsTeacher(String username, String password, String fullName) async {
    try {
      final cleanUsername = username.trim().toLowerCase();
      final response = await client.functions.invoke('quick-handler', body: {
        'action': 'create',
        'role': 'teacher',
        'username': cleanUsername,
        'fullName': fullName,
        'password': password,
      });
      if (response.status != 200) {
        if (kDebugMode) {
          final errorData = response.data as Map?;
          debugPrint('Teacher signup error: ${errorData?['error']}');
        }
        return null;
      }
      return {'role': 'teacher', 'username': cleanUsername};
    } catch (e) {
      if (kDebugMode) debugPrint('Teacher signup exception: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> signUpAsParent(
      String username, String password, String fullName, List<String> studentIds) async {
    try {
      final cleanUsername = username.trim().toLowerCase();
      final List<String> cleanStudentIds = studentIds.map((id) => id.trim().toLowerCase()).toList();
      final response = await client.functions.invoke('quick-handler', body: {
        'action': 'create',
        'role': 'parent',
        'username': cleanUsername,
        'fullName': fullName,
        'password': password,
        'studentIds': cleanStudentIds,
      });
      if (response.status != 200) {
        if (kDebugMode) {
          final errorData = response.data as Map?;
          debugPrint('Parent signup error: ${errorData?['error']}');
        }
        return null;
      }
      return {'role': 'parent', 'username': cleanUsername};
    } catch (e) {
      if (kDebugMode) debugPrint('Parent signup exception: $e');
      return null;
    }
  }

  // Check if username already exists in profiles table
  Future<bool> isUsernameAvailable(String username) async {
    try {
      final cleanUsername = username.trim().toLowerCase();
      final response = await client
          .from('profiles')
          .select('username')
          .eq('username', cleanUsername)
          .maybeSingle();
      return response == null;
    } catch (e) {
      if (kDebugMode) debugPrint('isUsernameAvailable error: $e');
      return false;
    }
  }

  // ---------- PASSWORD RESET ----------
  Future<bool> resetPassword(String email) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      await client.auth.resetPasswordForEmail(cleanEmail);
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('Reset password error: $e');
      return false;
    }
  }

  // Check if username exists for a role
  Future<bool> checkUsernameExists(String username, String role) async {
    try {
      final cleanUsername = username.trim().toLowerCase();
      final response = await client
          .from('profiles')
          .select('username')
          .eq('username', cleanUsername)
          .eq('role', role)
          .maybeSingle();
      return response != null;
    } catch (e) {
      if (kDebugMode) debugPrint('checkUsernameExists error: $e');
      return false;
    }
  }

  // Direct password reset for @flipkid.local users
  Future<bool> resetPasswordDirect(String username, String newPassword, String role) async {
    try {
      final cleanUsername = username.trim().toLowerCase();

      final response = await client.functions.invoke('quick-handler', body: {
        'action': 'update_password_direct',
        'username': cleanUsername,
        'password': newPassword,
        'role': role,
      });

      return response.status == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('resetPasswordDirect error: $e');
      return false;
    }
  }

  // ---------- MODULES ----------
  Future<List<Map<String, dynamic>>> getAllModules() async {
    final response = await client.from('modules').select('*').order('name');
    return response;
  }

  Future<void> addModule(String name) async {
    await client.from('modules').insert({'name': name});
  }

  Future<void> updateModule(int id, String newName) async {
    await client.from('modules').update({'name': newName}).eq('id', id);
  }

  Future<void> deleteModule(int id) async {
    await client.from('modules').delete().eq('id', id);
  }

  // ---------- FLASHCARDS ----------
  Future<List<Map<String, dynamic>>> getFlashcards(int moduleId) async {
    final response = await client.from('flashcards').select('*').eq('module_id', moduleId).order('id');
    return response;
  }

  Future<String> uploadImage(Uint8List bytes, String fileName) async {
    final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final name = '${DateTime.now().millisecondsSinceEpoch}_$sanitized';

    await client.storage.from(_bucketName).uploadBinary(
      name,
      bytes,
      fileOptions: const FileOptions(
        contentType: 'image/jpeg',
        upsert: false,
      ),
    );

    final publicUrl = client.storage.from(_bucketName).getPublicUrl(name);
    if (kDebugMode) debugPrint('✅ Uploaded image: $publicUrl');
    return publicUrl;
  }

  Future<void> addFlashcard(int moduleId, String title, String imageUrl) async {
    await client.from('flashcards').insert({
      'module_id': moduleId,
      'card_title': title,
      'image_url': imageUrl,
      'audio_url': '',
    });
  }

  Future<void> updateFlashcard(int id, String newTitle, String newImageUrl) async {
    await client.from('flashcards').update({
      'card_title': newTitle,
      'image_url': newImageUrl,
    }).eq('id', id);
  }

  Future<void> deleteFlashcard(int id) async {
    await client.from('flashcards').delete().eq('id', id);
  }

  // ---------- PROGRESS ----------
  Future<void> saveProgress(String studentId, int moduleId, int points) async {
    if (studentId.isEmpty) {
      if (kDebugMode) debugPrint('❌ saveProgress: studentId is empty');
      throw Exception('Student ID is empty – cannot save progress.');
    }

    try {
      final user = client.auth.currentUser;
      if (kDebugMode) debugPrint('🔐 Current user in saveProgress: ${user?.id}');

      if (user == null) {
        if (kDebugMode) debugPrint('❌ No authenticated user! Cannot save progress.');
        throw Exception('Not authenticated.');
      }

      final cleanId = studentId.trim().toLowerCase();
      if (kDebugMode) debugPrint('💾 Saving progress: student=$cleanId, module=$moduleId, points=$points');

      await client.from('progress').insert({
        'student_id': cleanId,
        'module_id': moduleId,
        'score': points,
        'date': DateTime.now().toUtc().toIso8601String(),
      });

      if (kDebugMode) debugPrint('✅ Progress saved successfully!');
    } catch (e) {
      if (kDebugMode) {
        debugPrint('⚠️ saveProgress error: $e');
        if (e is PostgrestException) {
          debugPrint('Code: ${e.code}');
          debugPrint('Message: ${e.message}');
          debugPrint('Details: ${e.details}');
        }
      }
      rethrow;
    }
  }

  Future<int> getTotalPoints(String studentId) async {
    if (studentId.isEmpty) return 0;
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.from('progress').select('score').eq('student_id', cleanId);
      int total = 0;
      for (final item in response) {
        total += item['score'] as int;
      }
      return total;
    } catch (e) {
      return 0;
    }
  }

  Future<Map<String, double>> getStudentStats(String studentId) async {
    if (studentId.isEmpty) return {'total': 0, 'avg': 0};
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.from('progress').select('score').eq('student_id', cleanId);
      double total = 0;
      for (final item in response) {
        total += item['score'] as int;
      }
      double avg = response.isEmpty ? 0 : total / response.length;
      return {'total': total, 'avg': avg};
    } catch (e) {
      return {'total': 0, 'avg': 0};
    }
  }

  Future<Map<int, double>> getModuleAvgScores(String studentId) async {
    if (studentId.isEmpty) return {};
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.rpc('get_latest_quiz_scores',
          params: {'p_student_id': cleanId});

      final Map<int, double> result = {};
      for (final item in response) {
        result[item['module_id'] as int] = (item['score'] as int).toDouble();
      }
      return result;
    } catch (e) {
      if (kDebugMode) debugPrint('getModuleAvgScores error: $e');
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getAllProgressRecords(String studentId) async {
    if (studentId.isEmpty) return [];
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.rpc('get_progress_for_student',
          params: {'p_student_id': cleanId});
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      if (kDebugMode) debugPrint('getAllProgressRecords error: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getRecentProgress(String studentId) async {
    if (studentId.isEmpty) return [];
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.rpc('get_progress_for_student',
          params: {'p_student_id': cleanId});
      final list = List<Map<String, dynamic>>.from(response);
      list.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
      return list.take(5).toList();
    } catch (e) {
      if (kDebugMode) debugPrint('getRecentProgress error: $e');
      return [];
    }
  }

  // ---------- STUDENTS ----------
  Future<List<Map<String, dynamic>>> getAllStudents({String? teacherId}) async {
    var query = client.from('students').select('*');
    if (teacherId != null && teacherId.isNotEmpty) {
      query = query.eq('teacher_id', teacherId);
    }
    final response = await query.order('full_name');
    return response;
  }

  // ✅ FIXED: Uses RPC with SECURITY DEFINER to bypass RLS
  Future<Map<String, dynamic>?> getStudentById(String studentId) async {
    final cleanId = studentId.trim().toLowerCase();
    if (kDebugMode) debugPrint('🔍 getStudentById called with: $cleanId');

    try {
      final response = await client.rpc('get_student_by_id', params: {
        'p_student_id': cleanId,
      });
      final list = List<Map<String, dynamic>>.from(response);
      if (list.isEmpty) {
        if (kDebugMode) debugPrint('❌ Student not found');
        return null;
      }
      if (kDebugMode) debugPrint('✅ Student found: ${list.first}');
      return list.first;
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ getStudentById error: $e');
      return null;
    }
  }

  // ✅ NEW: Public student lookup for use BEFORE auth (e.g. during signup).
  // Uses SECURITY DEFINER RPC so it bypasses RLS safely.
  Future<Map<String, dynamic>?> getStudentByIdPublic(String studentId) async {
    final cleanId = studentId.trim().toLowerCase();
    if (kDebugMode) debugPrint('🔍 getStudentByIdPublic called with: $cleanId');

    try {
      final response = await client.rpc('get_student_by_id', params: {'p_student_id': cleanId});
      final list = List<Map<String, dynamic>>.from(response);
      if (list.isEmpty) {
        if (kDebugMode) debugPrint('❌ Student not found (public lookup)');
        return null;
      }
      if (kDebugMode) debugPrint('✅ Student found (public lookup): ${list.first}');
      return list.first;
    } catch (e) {
      if (kDebugMode) debugPrint('⚠️ getStudentByIdPublic error: $e');
      return null;
    }
  }

  Future<bool> studentIdExists(String studentId) async {
    try {
      final cleanId = studentId.trim().toLowerCase();
      final response = await client.rpc('check_student_id_exists', params: {'p_student_id': cleanId});
      return response == true;
    } catch (e) {
      if (kDebugMode) debugPrint('studentIdExists error: $e');
      return false;
    }
  }

  Future<void> addStudent(String studentId, String fullName, String learningCategory, String password, String teacherId) async {
    final cleanId = studentId.trim().toLowerCase();
    final response = await client.functions.invoke('quick-handler', body: {
      'action': 'create',
      'role': 'student',
      'studentId': cleanId,
      'fullName': fullName,
      'learningCategory': learningCategory,
      'password': password,
      'teacherId': teacherId,
    });
    if (response.status != 200) {
      final data = response.data as Map?;
      if (data?['error']?.toString().toLowerCase().contains('already exists') == true ||
          data?['error']?.toString().toLowerCase().contains('duplicate') == true) {
        throw Exception('DUPLICATE_ID');
      }
      throw Exception('Failed to create student: ${response.data}');
    }
  }

  Future<void> updateStudent(String studentId, String newName, String newCategory) async {
    final cleanId = studentId.trim().toLowerCase();
    await client.from('students').update({
      'full_name': newName,
      'learning_category': newCategory,
    }).eq('student_id', cleanId);
  }

  Future<void> deleteStudent(String studentId) async {
    final cleanId = studentId.trim().toLowerCase();
    await client.functions.invoke('quick-handler', body: {
      'action': 'delete',
      'studentId': cleanId,
    });
  }

  // ✅ Update student password via edge function (action 'update_password')
  Future<void> updateStudentPassword(String studentId, String newPassword) async {
    final cleanId = studentId.trim().toLowerCase();
    final response = await client.functions.invoke('quick-handler', body: {
      'action': 'update_password',
      'studentId': cleanId,
      'password': newPassword,
    });
    if (response.status != 200) {
      final errorData = response.data as Map?;
      throw Exception('Failed to update password: ${errorData?['error'] ?? response.data}');
    }
  }

  // ✅ NEW: Update student ID (including all related tables and auth email)
  Future<void> updateStudentId(String oldId, String newId) async {
    final cleanOld = oldId.trim().toLowerCase();
    final cleanNew = newId.trim().toLowerCase();
    final response = await client.functions.invoke('quick-handler', body: {
      'action': 'update_student_id',
      'oldId': cleanOld,
      'newId': cleanNew,
    });
    if (response.status != 200) {
      final errorData = response.data as Map?;
      throw Exception('Failed to update student ID: ${errorData?['error'] ?? response.data}');
    }
  }

  // ---------- PROFILE PICTURE ----------
  // Uploads a profile picture into the existing 'flashcards' bucket
  // (already has authenticated upload/update + public read policies).
  Future<String> uploadProfilePicture(Uint8List bytes, String fileName) async {
    final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final name = 'avatar_${DateTime.now().millisecondsSinceEpoch}_$sanitized';

    await client.storage.from(_bucketName).uploadBinary(
      name,
      bytes,
      fileOptions: const FileOptions(
        contentType: 'image/jpeg',
        upsert: false,
      ),
    );

    final publicUrl = client.storage.from(_bucketName).getPublicUrl(name);
    if (kDebugMode) debugPrint('✅ Uploaded profile picture: $publicUrl');
    return publicUrl;
  }

  // Updates students.profile_picture_url via the edge function, so the
  // request is authorized server-side (works for both teacher and parent).
  // requesterRole: 'teacher' or 'parent'
  // requesterId: teacherId (uuid) when role is teacher, parent username when role is parent
  Future<void> updateStudentProfilePicture({
    required String studentId,
    required String profilePictureUrl,
    required String requesterRole,
    required String requesterId,
  }) async {
    final cleanId = studentId.trim().toLowerCase();
    final response = await client.functions.invoke('quick-handler', body: {
      'action': 'update_profile_picture',
      'studentId': cleanId,
      'profilePictureUrl': profilePictureUrl,
      'requesterRole': requesterRole,
      'requesterId': requesterId,
    });
    if (response.status != 200) {
      final errorData = response.data as Map?;
      throw Exception('Failed to update profile picture: ${errorData?['error'] ?? response.data}');
    }
  }

  // ---------- PARENT ----------
  Future<Map<String, dynamic>?> getStudentByParentId(String parentUsername) async {
    final cleanUsername = parentUsername.trim().toLowerCase();
    final response = await client.from('students').select('*').eq('parent_username', cleanUsername).maybeSingle();
    return response;
  }

  Future<String?> getParentName(String username, String password) async {
    final cleanUsername = username.trim().toLowerCase();
    try {
      final authResponse = await client.auth.signInWithPassword(
          email: '$cleanUsername@flipkid.local',
          password: password
      );
      if (authResponse.user == null) return null;
      final response = await client
          .from('profiles')
          .select('full_name')
          .eq('username', cleanUsername)
          .maybeSingle();
      return response? ['full_name'];
    } catch (e) {
      return null;
    }
  }

  Future<bool> linkParentToStudent(String parentUsername, String studentId) async {
    try {
      final cleanUsername = parentUsername.trim().toLowerCase();
      final cleanStudentId = studentId.trim().toLowerCase();

      final exists = await studentIdExists(cleanStudentId);
      if (!exists) return false;

      await client.from('parent_children').insert({
        'parent_username': cleanUsername,
        'student_id': cleanStudentId,
      });
      return true;
    } catch (e) {
      if (e.toString().contains('duplicate') || e.toString().contains('unique')) {
        return true;
      }
      return false;
    }
  }

  // ✅ FIXED: Uses RPC with SECURITY DEFINER to bypass RLS
  Future<List<Map<String, dynamic>>> getStudentsLinkedToParent(String parentUsername) async {
    try {
      final cleanUsername = parentUsername.trim().toLowerCase();
      if (kDebugMode) debugPrint('🔍 getStudentsLinkedToParent for: $cleanUsername');

      final response = await client.rpc(
        'get_students_linked_to_parent',
        params: {'p_parent_username': cleanUsername},
      );

      final students = List<Map<String, dynamic>>.from(response);
      if (kDebugMode) debugPrint('✅ Linked students: $students');

      return students.map((student) {
        return {
          'student_id': student['student_id'],
          'full_name': student['full_name'] ?? 'Unknown Student',
          'profile_picture_url': student['profile_picture_url'],
        };
      }).toList();
    } catch (e) {
      if (kDebugMode) debugPrint('❌ getStudentsLinkedToParent error: $e');
      return [];
    }
  }

  Future<String> uploadAudio(Uint8List bytes, String fileName) async {
    final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final name = 'audio_${DateTime.now().millisecondsSinceEpoch}_$sanitized';

    String contentType = 'audio/mp4';
    if (fileName.endsWith('.webm')) contentType = 'audio/webm';
    if (fileName.endsWith('.ogg')) contentType = 'audio/ogg';
    if (fileName.endsWith('.mp4')) contentType = 'audio/mp4';

    await client.storage.from(_bucketName).uploadBinary(
      name,
      bytes,
      fileOptions: FileOptions(
        contentType: contentType,
        upsert: false,
      ),
    );

    final publicUrl = client.storage.from(_bucketName).getPublicUrl(name);
    if (kDebugMode) debugPrint('✅ Uploaded audio: $publicUrl');
    return publicUrl;
  }

  Future<void> addFlashcardWithAudio(int moduleId, String title, String imageUrl, String audioUrl) async {
    await client.from('flashcards').insert({
      'module_id': moduleId,
      'card_title': title,
      'image_url': imageUrl,
      'audio_url': audioUrl,
    });
  }

  Future<void> updateFlashcardWithAudio(int id, String newTitle, String newImageUrl, String newAudioUrl) async {
    await client.from('flashcards').update({
      'card_title': newTitle,
      'image_url': newImageUrl,
      'audio_url': newAudioUrl,
    }).eq('id', id);
  }

  // ---------- LOGOUT ----------
  Future<void> signOut() async {
    await client.auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (kDebugMode) debugPrint('✅ Signed out and cleared SharedPreferences');
  }
}