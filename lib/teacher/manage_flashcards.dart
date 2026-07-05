import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../common/supabase_service.dart';
import '../common/web_utils.dart';
import '../student/student_flashcard.dart';

class ManageFlashcardsScreen extends StatefulWidget {
  const ManageFlashcardsScreen({super.key});

  @override
  State<ManageFlashcardsScreen> createState() => _ManageFlashcardsScreenState();
}

class _ManageFlashcardsScreenState extends State<ManageFlashcardsScreen> {
  final TextEditingController _moduleNameCtrl = TextEditingController();
  List<Map<String, dynamic>> _flashcards = [];
  List<Map<String, dynamic>> _allModules = [];
  bool _loadingFlashcards = false;
  bool _saving = false;
  int? _currentModuleId;
  final List<Map<String, dynamic>> _bulkItems = [];

  bool _webIsRecording = false;
  int? _recordingForIndex;

  @override
  void initState() {
    super.initState();
    _loadModules();
  }

  @override
  void dispose() {
    _moduleNameCtrl.dispose();
    for (var item in _bulkItems) {
      (item['label'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  Future<void> _loadModules() async {
    final list = await SupabaseService().getAllModules();
    if (mounted) setState(() => _allModules = list);
  }

  Future<void> _loadFlashcardsForModuleName(String moduleName) async {
    if (moduleName.trim().isEmpty) {
      setState(() { _flashcards = []; _currentModuleId = null; });
      return;
    }
    setState(() => _loadingFlashcards = true);
    Map<String, dynamic>? existing;
    for (var m in _allModules) {
      if (m['name'].toLowerCase() == moduleName.trim().toLowerCase()) {
        existing = m; break;
      }
    }
    if (existing != null) {
      _currentModuleId = existing['id'];
      final list = await SupabaseService().getFlashcards(_currentModuleId!);
      if (mounted) setState(() { _flashcards = list; _loadingFlashcards = false; });
    } else {
      if (mounted) {
        setState(() { _flashcards = []; _currentModuleId = null; _loadingFlashcards = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('New module "$moduleName" will be created when you save cards.')),
        );
      }
    }
  }

  Future<int> _getOrCreateModuleId(String moduleName) async {
    final trimmed = moduleName.trim();
    if (trimmed.isEmpty) throw Exception('Module name cannot be empty');
    for (var m in _allModules) {
      if (m['name'].toLowerCase() == trimmed.toLowerCase()) return m['id'];
    }
    await SupabaseService().addModule(trimmed);
    await _loadModules();
    for (var m in _allModules) {
      if (m['name'].toLowerCase() == trimmed.toLowerCase()) return m['id'];
    }
    throw Exception('Failed to create module "$trimmed"');
  }

  Future<void> _pickMultipleImages() async {
    final picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage();
    if (images.isEmpty) return;
    final newItems = <Map<String, dynamic>>[];
    for (var xfile in images) {
      final bytes = await xfile.readAsBytes();
      newItems.add({
        'bytes': bytes,
        'name': xfile.name,
        'label': TextEditingController(),
        'audioBytes': null,
        'audioName': null,
      });
    }
    if (mounted) setState(() => _bulkItems.addAll(newItems));
  }

  Future<void> _startRecording(int index) async {
    try {
      if (_webIsRecording) await _stopRecording();
      if (mounted) setState(() { _recordingForIndex = index; _webIsRecording = true; });
      await startWebRecording();
    } catch (e) {
      if (mounted) {
        setState(() { _recordingForIndex = null; _webIsRecording = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    if (!_webIsRecording) return;
    final idx = _recordingForIndex;
    try {
      if (mounted) setState(() { _recordingForIndex = null; _webIsRecording = false; });
      final audioBytes = await stopWebRecording();
      if (audioBytes != null && idx != null && mounted) {
        setState(() {
          _bulkItems[idx]['audioBytes'] = audioBytes;
          _bulkItems[idx]['audioName'] = 'voice_$idx.${getRecordingExtension()}';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording saved ✅')),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Recording failed — try again')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() { _recordingForIndex = null; _webIsRecording = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Recording error: $e')),
        );
      }
    }
  }

  void _removeBulkItem(int index) {
    (_bulkItems[index]['label'] as TextEditingController).dispose();
    setState(() => _bulkItems.removeAt(index));
  }

  Future<void> _saveAllBulkCards() async {
    final moduleName = _moduleNameCtrl.text.trim();
    if (moduleName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a module name first')));
      return;
    }
    if (_bulkItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No cards to save')));
      return;
    }
    for (int i = 0; i < _bulkItems.length; i++) {
      if ((_bulkItems[i]['label'] as TextEditingController).text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enter a label for card ${i + 1}')));
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final moduleId = await _getOrCreateModuleId(moduleName);
      for (var item in _bulkItems) {
        final label = (item['label'] as TextEditingController).text.trim();
        final bytes = item['bytes'] as Uint8List;
        final name = item['name'] as String? ?? 'image.jpg';
        final imageUrl = await SupabaseService().uploadImage(bytes, name);

        String audioUrl = '';
        final audioBytes = item['audioBytes'] as Uint8List?;
        final audioName = item['audioName'] as String?;
        if (audioBytes != null && audioName != null) {
          audioUrl = await SupabaseService().uploadAudio(audioBytes, audioName);
        }
        await SupabaseService().addFlashcardWithAudio(moduleId, label, imageUrl, audioUrl);
      }
      for (var item in _bulkItems) {
        (item['label'] as TextEditingController).dispose();
      }
      if (mounted) {
        setState(() => _bulkItems.clear());
        await _loadFlashcardsForModuleName(moduleName);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved cards to "$moduleName" ✅')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), duration: const Duration(seconds: 6)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Uint8List?> _showRecordDialog(BuildContext dialogContext) async {
    Uint8List? recordedBytes;
    bool isRecording = false;
    bool isDone = false;
    String status = 'Tap mic to record';

    await showDialog(
      context: dialogContext,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDlgState) => AlertDialog(
          title: const Text('Record Voice'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(status, style: TextStyle(color: isRecording ? Colors.red : const Color(0xFF5E8F9A))),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: isDone ? null : () async {
                  if (!isRecording) {
                    try {
                      await startWebRecording();
                      setDlgState(() { isRecording = true; status = '🔴 Recording... tap to stop'; });
                    } catch (e) {
                      setDlgState(() => status = 'Mic error: $e');
                    }
                  } else {
                    try {
                      final bytes = await stopWebRecording();
                      recordedBytes = bytes;
                      setDlgState(() {
                        isRecording = false;
                        isDone = true;
                        status = recordedBytes != null ? '✅ Done! Tap "Use this recording"' : '❌ Failed, try again';
                      });
                    } catch (e) {
                      setDlgState(() { isRecording = false; status = 'Error: $e'; });
                    }
                  }
                },
                child: Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone ? Colors.grey : isRecording ? Colors.red : const Color(0xFF2C8FA0),
                  ),
                  child: Icon(
                    isDone ? Icons.check : isRecording ? Icons.stop : Icons.mic,
                    color: Colors.white, size: 40,
                  ),
                ),
              ),
              if (isDone && recordedBytes == null) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setDlgState(() { isDone = false; status = 'Tap mic to record again'; }),
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (isRecording) stopWebRecording();
                Navigator.pop(ctx);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: recordedBytes != null ? () => Navigator.pop(ctx) : null,
              child: const Text('Use this recording'),
            ),
          ],
        ),
      ),
    );
    return recordedBytes;
  }

  Future<void> _editFlashcard(Map<String, dynamic> flashcard) async {
    final id = flashcard['id'] as int;
    final oldTitle = flashcard['card_title'] as String;
    final oldImageUrl = flashcard['image_url'] as String;
    final oldAudioUrl = flashcard['audio_url'] as String? ?? '';
    final editTitleCtrl = TextEditingController(text: oldTitle);
    String? newImageUrl;
    String? newAudioUrl;

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Edit Flashcard'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: editTitleCtrl,
                decoration: const InputDecoration(labelText: 'Flashcard Word'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  final picker = ImagePicker();
                  final XFile? xfile = await picker.pickImage(source: ImageSource.gallery);
                  if (xfile != null) {
                    final bytes = await xfile.readAsBytes();
                    final uploadedUrl = await SupabaseService().uploadImage(bytes, xfile.name);
                    setDialogState(() => newImageUrl = uploadedUrl);
                  }
                },
                icon: const Icon(Icons.photo_camera),
                label: Text(newImageUrl == null ? 'Change image (optional)' : 'Image selected ✅'),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () async {
                  final bytes = await _showRecordDialog(ctx);
                  if (bytes != null) {
                    final uploadedUrl = await SupabaseService().uploadAudio(bytes, 'voice_edit.${getRecordingExtension()}');
                    setDialogState(() => newAudioUrl = uploadedUrl);
                  }
                },
                icon: const Icon(Icons.mic),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2C8FA0),
                  foregroundColor: Colors.white,
                ),
                label: Text(
                  newAudioUrl != null ? 'Voice recorded ✅'
                      : oldAudioUrl.isNotEmpty ? 'Re-record voice'
                      : 'Record voice (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, null), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, {
                'newTitle': editTitleCtrl.text.trim(),
                'newImageUrl': newImageUrl ?? oldImageUrl,
                'newAudioUrl': newAudioUrl ?? oldAudioUrl,
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (result != null && mounted) {
      final newTitle = (result['newTitle'] as String).isNotEmpty ? result['newTitle'] as String : oldTitle;
      await SupabaseService().updateFlashcardWithAudio(
        id, newTitle, result['newImageUrl'] as String, result['newAudioUrl'] as String,
      );
      await _loadFlashcardsForModuleName(_moduleNameCtrl.text.trim());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Flashcard updated ✅')));
    }
  }

  Future<void> _deleteFlashcard(int id) async {
    await SupabaseService().deleteFlashcard(id);
    await _loadFlashcardsForModuleName(_moduleNameCtrl.text.trim());
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Flashcard deleted')));
  }

  Future<void> _renameCurrentModule() async {
    if (_currentModuleId == null) return;
    final ctrl = TextEditingController(text: _moduleNameCtrl.text.trim());
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Module'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'New module name'),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (newName != null && newName.isNotEmpty) {
      await SupabaseService().updateModule(_currentModuleId!, newName);
      if (mounted) {
        _moduleNameCtrl.text = newName;
        await _loadModules();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Module renamed')));
      }
    }
  }

  Future<void> _deleteCurrentModule() async {
    if (_currentModuleId == null) return;
    final name = _moduleNameCtrl.text.trim();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Module?'),
        content: Text('This will delete "$name" and ALL its flashcards. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    await SupabaseService().deleteModule(_currentModuleId!);
    if (mounted) {
      _moduleNameCtrl.clear();
      setState(() { _flashcards = []; _currentModuleId = null; });
      await _loadModules();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Module "$name" deleted')));
    }
  }

  void _previewModule() {
    if (_currentModuleId == null) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => StudentFlashcardScreen(
        studentId: '',
        moduleNo: _currentModuleId!,
        moduleName: _moduleNameCtrl.text.trim(),
        isPreview: true,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text(
          'Manage Flashcards',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF2C8FA0),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (_currentModuleId != null) ...[
            IconButton(
              icon: const Icon(Icons.drive_file_rename_outline, color: Colors.white),
              tooltip: 'Rename module',
              onPressed: _renameCurrentModule,
            ),
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.white),
              tooltip: 'Delete module',
              onPressed: _deleteCurrentModule,
            ),
            IconButton(
              icon: const Icon(Icons.preview, color: Colors.white),
              tooltip: 'Preview as student',
              onPressed: _previewModule,
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Module selector ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Module', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0D4A56), fontSize: 13)),
                const SizedBox(height: 8),
                TextField(
                  controller: _moduleNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Type module name',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.folder_open),
                  ),
                  onSubmitted: (value) => _loadFlashcardsForModuleName(value.trim()),
                ),
                // ── Existing modules — now a vertical list instead of wrapped chips ──
                if (_allModules.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text('Existing modules:', style: TextStyle(fontSize: 12, color: Color(0xFF5E8F9A))),
                  const SizedBox(height: 8),
                  ..._allModules.map((m) {
                    final isSelected = _moduleNameCtrl.text.toLowerCase() == (m['name'] as String).toLowerCase();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _moduleNameCtrl.text = m['name']);
                          _loadFlashcardsForModuleName(m['name']);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFF2C8FA0) : const Color(0xFF2C8FA0).withAlpha(15),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? const Color(0xFF2C8FA0) : const Color(0xFF2C8FA0).withAlpha(40),
                              width: isSelected ? 0 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.folder,
                                size: 20,
                                color: isSelected ? Colors.white : const Color(0xFF2C8FA0),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  m['name'],
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isSelected ? Colors.white : const Color(0xFF0D4A56),
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: isSelected ? Colors.white : const Color(0xFF2C8FA0).withAlpha(150),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _loadFlashcardsForModuleName(_moduleNameCtrl.text.trim()),
                    icon: const Icon(Icons.folder_open),
                    label: Text(_allModules.any((m) => m['name'].toLowerCase() == _moduleNameCtrl.text.trim().toLowerCase())
                        ? 'Load Module' : 'Create New Module'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C8FA0), foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Existing flashcards ──
          if (_loadingFlashcards)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator(color: Color(0xFF2C8FA0))),
            )
          else if (_flashcards.isNotEmpty) ...[
            Text('${_flashcards.length} card(s) in this module',
                style: const TextStyle(fontSize: 13, color: Color(0xFF5E8F9A))),
            const SizedBox(height: 8),
            ..._flashcards.map((f) {
              final imageUrl = f['image_url'] ?? '';
              final hasAudio = (f['audio_url'] ?? '').toString().isNotEmpty;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: imageUrl.isNotEmpty
                        ? Image.network(imageUrl, width: 50, height: 50, fit: BoxFit.cover)
                        : Container(width: 50, height: 50, color: Colors.grey.shade200, child: const Icon(Icons.image)),
                  ),
                  title: Text(f['card_title'], style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Row(
                    children: [
                      Text('Module: ${_moduleNameCtrl.text}', style: const TextStyle(fontSize: 12)),
                      if (hasAudio) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.mic, size: 14, color: Color(0xFF2C8FA0)),
                        const Text(' audio', style: TextStyle(fontSize: 11, color: Color(0xFF2C8FA0))),
                      ],
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasAudio)
                        IconButton(
                          icon: const Icon(Icons.play_circle_outline, color: Color(0xFF4CAF50)),
                          tooltip: 'Preview audio',
                          onPressed: () => playAudioUrl(f['audio_url'] as String),
                        ),
                      IconButton(icon: const Icon(Icons.edit, color: Colors.orange), onPressed: () => _editFlashcard(f)),
                      IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteFlashcard(f['id'])),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
          ],

          // ── Add Cards panel ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: const Color(0xFF2C8FA0).withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Add Cards', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0D4A56))),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _pickMultipleImages,
                      icon: const Icon(Icons.photo_library, color: Color(0xFF2C8FA0)),
                      label: const Text('Gallery', style: TextStyle(color: Color(0xFF2C8FA0))),
                    ),
                  ],
                ),
                if (_bulkItems.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('Tap Gallery to add images', style: TextStyle(color: Color(0xFF5E8F9A)))),
                  )
                else ...[
                  const SizedBox(height: 12),
                  ..._bulkItems.asMap().entries.map((entry) {
                    final i = entry.key;
                    final item = entry.value;
                    final bytes = item['bytes'] as Uint8List;
                    final labelCtrl = item['label'] as TextEditingController;
                    final audioName = item['audioName'] as String?;
                    final isRecordingThis = _recordingForIndex == i && _webIsRecording;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7F5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF2C8FA0).withAlpha(40)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.memory(bytes, width: 80, height: 80, fit: BoxFit.cover),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: labelCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    hintText: 'Label (e.g. Apple)',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, color: Colors.red),
                                onPressed: () => _removeBulkItem(i),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () async {
                              if (isRecordingThis) {
                                await _stopRecording();
                              } else {
                                await _startRecording(i);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isRecordingThis
                                    ? Colors.red.withAlpha(30)
                                    : audioName != null
                                    ? const Color(0xFF2C8FA0).withAlpha(30)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isRecordingThis
                                      ? Colors.red
                                      : audioName != null
                                      ? const Color(0xFF2C8FA0)
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isRecordingThis ? Icons.stop : audioName != null ? Icons.mic : Icons.mic_none,
                                    size: 18,
                                    color: isRecordingThis ? Colors.red : audioName != null ? const Color(0xFF2C8FA0) : Colors.grey,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isRecordingThis ? '🔴 Recording... tap to stop'
                                        : audioName != null ? '🎵 Voice recorded'
                                        : 'Tap to record voice',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isRecordingThis ? Colors.red : audioName != null ? const Color(0xFF2C8FA0) : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _saveAllBulkCards,
                      icon: _saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save),
                      label: Text(_saving ? 'Saving…' : 'Save ${_bulkItems.length} Card${_bulkItems.length == 1 ? '' : 's'}'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C8FA0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}