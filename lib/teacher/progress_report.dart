import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import '../common/supabase_service.dart';
import 'manage_students.dart';

class ProgressReportScreen extends StatefulWidget {
  const ProgressReportScreen({super.key});

  @override
  State<ProgressReportScreen> createState() => _ProgressReportScreenState();
}

class _ProgressReportScreenState extends State<ProgressReportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _filteredStudents = [];
  List<Map<String, dynamic>> _allModules = [];
  bool _loading = true;
  String? _selectedStudentId;
  String _selectedStudentName = '';
  final TextEditingController _searchCtrl = TextEditingController();

  int _totalPoints = 0;
  double _averageScore = 0;
  int _streak = 0;
  int _modulesAttempted = 0;
  int _modulesMastered = 0;
  Map<int, double> _moduleScores = {};
  List<Map<String, dynamic>> _recentActivities = [];
  String _encouragementMessage = '';
  Color _encouragementColor = const Color(0xFF4DB896);

  Map<int, List<FlSpot>> _moduleChartData = {};
  Map<int, List<DateTime>> _moduleChartDates = {};
  final List<Color> _chartColors = [
    const Color(0xFF2C8FA0),
    const Color(0xFF4DB896),
    const Color(0xFFD4982E),
    const Color(0xFFE57373),
    const Color(0xFF9575CD),
  ];

  int _onTrackCount = 0;
  int _needsAttentionCount = 0;
  int _notStartedCount = 0;
  String _overviewFilter = 'all';
  Map<String, Map<String, dynamic>> _studentSummaries = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
    _searchCtrl.addListener(_filterStudents);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _filterStudents() {
    final query = _searchCtrl.text.trim().toLowerCase();
    setState(() {
      _filteredStudents = query.isEmpty
          ? _students
          : _students.where((s) {
        final name = (s['full_name'] as String).toLowerCase();
        final id = (s['student_id'] as String).toLowerCase();
        return name.contains(query) || id.contains(query);
      }).toList();
    });
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final teacherId = prefs.getString('userId') ?? '';
    final students = await SupabaseService().getAllStudents(teacherId: teacherId);
    final modules = await SupabaseService().getAllModules();
    if (!mounted) return;
    setState(() {
      _students = students;
      _filteredStudents = students;
      _allModules = modules;
      _loading = false;
    });

    await _loadOverviewData();

    if (_students.isNotEmpty) {
      final target = (_selectedStudentId != null &&
          _students.any((s) => s['student_id'] == _selectedStudentId))
          ? _students.firstWhere((s) => s['student_id'] == _selectedStudentId)
          : _students.first;
      await _viewProgress(target['student_id'], target['full_name']);
    } else {
      setState(() {
        _selectedStudentId = null;
        _selectedStudentName = '';
        _totalPoints = 0;
        _averageScore = 0;
        _streak = 0;
        _modulesAttempted = 0;
        _modulesMastered = 0;
        _moduleScores = {};
        _recentActivities = [];
        _moduleChartData = {};
        _moduleChartDates = {};
        _encouragementMessage = 'No students yet. Add one to get started.';
        _encouragementColor = const Color(0xFF5E8F9A);
      });
    }
  }

  Future<void> _loadOverviewData() async {
    int onTrack = 0, needsAttention = 0, notStarted = 0;
    final summaries = <String, Map<String, dynamic>>{};

    for (final student in _students) {
      final studentId = student['student_id'] as String;
      try {
        final progress = await SupabaseService().getAllProgressRecords(studentId);
        final latestScores = await SupabaseService().getModuleAvgScores(studentId);

        int totalPoints = 0;
        double avgScore = 0;
        int streak = 0;

        if (progress.isNotEmpty) {
          totalPoints = progress.fold(0, (sum, p) => sum + (p['score'] as int));
          avgScore = latestScores.isEmpty
              ? 0
              : latestScores.values.reduce((a, b) => a + b) / latestScores.length;

          final dates = progress
              .map((p) => DateTime.parse(p['date'] as String).toLocal())
              .toList();
          dates.sort((a, b) => b.compareTo(a));
          int s = 0;
          DateTime? cur;
          for (var date in dates) {
            final day = DateTime(date.year, date.month, date.day);
            if (cur == null) {
              cur = day;
              s = 1;
            } else {
              final diff = cur.difference(day).inDays;
              if (diff == 1) {
                s++;
                cur = day;
              } else if (diff == 0) {
                continue;
              } else {
                break;
              }
            }
          }
          streak = s;
        }

        final moduleStatuses = <int, String>{};
        for (final mod in _allModules) {
          final modId = mod['id'] as int;
          if (!latestScores.containsKey(modId)) {
            moduleStatuses[modId] = 'not_started';
          } else if (latestScores[modId]! >= 70) {
            moduleStatuses[modId] = 'mastered';
          } else {
            moduleStatuses[modId] = 'in_progress';
          }
        }

        String overallStatus;
        if (progress.isEmpty) {
          overallStatus = 'not_started';
          notStarted++;
        } else if (avgScore >= 70) {
          overallStatus = 'on_track';
          onTrack++;
        } else {
          overallStatus = 'needs_attention';
          needsAttention++;
        }

        summaries[studentId] = {
          'totalPoints': totalPoints,
          'avgScore': avgScore,
          'streak': streak,
          'moduleStatuses': moduleStatuses,
          'moduleRawScores': latestScores,
          'overallStatus': overallStatus,
        };
      } catch (_) {
        summaries[studentId] = {
          'totalPoints': 0,
          'avgScore': 0.0,
          'streak': 0,
          'moduleStatuses': <int, String>{},
          'moduleRawScores': <int, double>{},
          'overallStatus': 'not_started',
        };
        notStarted++;
      }
    }

    if (!mounted) return;
    setState(() {
      _studentSummaries = summaries;
      _onTrackCount = onTrack;
      _needsAttentionCount = needsAttention;
      _notStartedCount = notStarted;
    });
  }

  Future<void> _viewProgress(String studentId, String name) async {
    setState(() {
      _selectedStudentId = studentId;
      _selectedStudentName = name;
      _loading = true;
    });
    try {
      final progress = await SupabaseService().getAllProgressRecords(studentId);
      final latestScores = await SupabaseService().getModuleAvgScores(studentId);
      _computeStats(progress, latestScores);
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
        setState(() => _loading = false);
      }
    }
  }

  void _computeStats(
      List<Map<String, dynamic>> progress,
      Map<int, double> latestScores,
      ) {
    _moduleScores = latestScores;
    _modulesAttempted = latestScores.length;
    _modulesMastered = latestScores.values.where((s) => s >= 70).length;

    if (progress.isEmpty) {
      _totalPoints = 0;
      _averageScore = 0;
      _streak = 0;
      _recentActivities = [];
      _moduleChartData = {};
      _moduleChartDates = {};
      _encouragementMessage = "This student hasn't started yet.";
      _encouragementColor = const Color(0xFF5E8F9A);
      return;
    }

    _totalPoints = progress.fold(0, (sum, p) => sum + (p['score'] as int));
    _averageScore = latestScores.isEmpty
        ? 0
        : latestScores.values.reduce((a, b) => a + b) / latestScores.length;

    final dates = progress
        .map((p) => DateTime.parse(p['date'] as String).toLocal())
        .toList();
    dates.sort((a, b) => b.compareTo(a));
    int streak = 0;
    DateTime? cur;
    for (var date in dates) {
      final day = DateTime(date.year, date.month, date.day);
      if (cur == null) {
        cur = day;
        streak = 1;
      } else {
        final diff = cur.difference(day).inDays;
        if (diff == 1) {
          streak++;
          cur = day;
        } else if (diff == 0) {
          continue;
        } else {
          break;
        }
      }
    }
    _streak = streak;

    final sorted = List<Map<String, dynamic>>.from(progress);
    sorted.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    _recentActivities = sorted.take(5).toList();

    _moduleChartData = {};
    _moduleChartDates = {};
    final quizOnly = progress.where((p) => (p['score'] as int) != 10).toList();
    quizOnly.sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));

    for (var p in quizOnly) {
      final modId = p['module_id'] as int;
      final score = (p['score'] as int).toDouble();
      final date = DateTime.parse(p['date'] as String).toLocal();
      _moduleChartData.putIfAbsent(modId, () => []);
      _moduleChartDates.putIfAbsent(modId, () => []);
      final attemptIndex = _moduleChartData[modId]!.length.toDouble();
      _moduleChartData[modId]!.add(FlSpot(attemptIndex, score));
      _moduleChartDates[modId]!.add(date);
    }

    if (_averageScore >= 80) {
      _encouragementMessage = 'Excellent performance — this student is excelling across modules.';
      _encouragementColor = const Color(0xFF4DB896);
    } else if (_averageScore >= 60) {
      _encouragementMessage = 'Good progress. Consider revisiting lower-scoring modules.';
      _encouragementColor = const Color(0xFF2C8FA0);
    } else if (_averageScore > 0) {
      _encouragementMessage = 'Needs improvement. More practice sessions recommended.';
      _encouragementColor = const Color(0xFFD4982E);
    } else {
      _encouragementMessage = 'No quiz attempts recorded yet for this student.';
      _encouragementColor = const Color(0xFF5E8F9A);
    }
  }

  // ── PDF Export ──

  Future<void> _generateAndSharePdf() async {
    try {
      final pdf = pw.Document();
      final now = DateTime.now();
      final dateStr = '${now.day}/${now.month}/${now.year}';
      final filename = 'flipkid_class_report_${now.day}${now.month}${now.year}.pdf';

      // Compute class average per module
      final Map<int, List<double>> modRawScores = {};
      for (final student in _students) {
        final studentId = student['student_id'] as String;
        final summary = _studentSummaries[studentId];
        final moduleRawScores = (summary?['moduleRawScores'] as Map<int, double>?) ?? {};
        for (final mod in _allModules) {
          final modId = mod['id'] as int;
          if (moduleRawScores.containsKey(modId)) {
            modRawScores.putIfAbsent(modId, () => []);
            modRawScores[modId]!.add(moduleRawScores[modId]!);
          }
        }
      }

      final Map<int, double> classModuleAvg = {};
      for (final mod in _allModules) {
        final modId = mod['id'] as int;
        final scores = modRawScores[modId] ?? [];
        classModuleAvg[modId] =
        scores.isEmpty ? 0.0 : scores.reduce((a, b) => a + b) / scores.length;
      }

      // Students needing follow-up
      final attentionStudents = _students.where((s) {
        final status =
            (_studentSummaries[s['student_id']]?['overallStatus'] as String?) ??
                'not_started';
        return status == 'needs_attention' || status == 'not_started';
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          build: (context) {
            final List<pw.Widget> content = [];

            // ── Header ──
            content.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('2C8FA0'),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'FlipKid',
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.Text(
                          'Class Progress Report',
                          style: const pw.TextStyle(fontSize: 12, color: PdfColors.white),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Generated: $dateStr',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.white),
                        ),
                        pw.Text(
                          'Total Students: ${_students.length}',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );

            content.add(pw.SizedBox(height: 16));

            // ── Summary stat row ──
            content.add(
              pw.Row(
                children: [
                  _pdfStatBox('Total Students', '${_students.length}', PdfColor.fromHex('2C8FA0')),
                  pw.SizedBox(width: 8),
                  _pdfStatBox('On Track', '$_onTrackCount', PdfColor.fromHex('4DB896')),
                  pw.SizedBox(width: 8),
                  _pdfStatBox('Needs Attention', '$_needsAttentionCount', PdfColor.fromHex('D4982E')),
                  pw.SizedBox(width: 8),
                  _pdfStatBox('Not Started', '$_notStartedCount', PdfColor.fromHex('E57373')),
                ],
              ),
            );

            content.add(pw.SizedBox(height: 22));

            // ── Class average by module ──
            if (_allModules.isNotEmpty) {
              content.add(_pdfSectionTitle('CLASS AVERAGE SCORE BY MODULE'));
              content.add(pw.SizedBox(height: 10));

              for (final mod in _allModules) {
                final modId = mod['id'] as int;
                final modName = mod['name'] as String;
                final avg = classModuleAvg[modId] ?? 0.0;
                final attempted = modRawScores[modId]?.length ?? 0;

                PdfColor barColor;
                String barLabel;
                if (attempted == 0) {
                  barColor = PdfColor.fromHex('B4B2A9');
                  barLabel = 'No attempts';
                } else if (avg >= 70) {
                  barColor = PdfColor.fromHex('4DB896');
                  barLabel = 'Good';
                } else if (avg >= 50) {
                  barColor = PdfColor.fromHex('D4982E');
                  barLabel = 'Needs work';
                } else {
                  barColor = PdfColor.fromHex('E57373');
                  barLabel = 'At risk';
                }

                content.add(
                  pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 8),
                    child: pw.Row(
                      children: [
                        pw.SizedBox(
                          width: 100,
                          child: pw.Text(
                            modName,
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromHex('0D4A56'),
                            ),
                            maxLines: 1,
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        // ✅ FIXED: Use fixed width 150 for consistent bars
                        pw.SizedBox(
                          width: 150,
                          child: pw.Stack(
                            children: [
                              pw.Container(
                                height: 14,
                                decoration: pw.BoxDecoration(
                                  color: PdfColor.fromHex('E8F5F7'),
                                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                ),
                              ),
                              pw.Container(
                                width: 150 * (attempted == 0 ? 0.0 : (avg / 100).clamp(0.0, 1.0)),
                                height: 14,
                                decoration: pw.BoxDecoration(
                                  color: barColor,
                                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.SizedBox(
                          width: 36,
                          child: pw.Text(
                            attempted == 0 ? '--' : '${avg.toStringAsFixed(0)}%',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: barColor,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: pw.BoxDecoration(
                            color: barColor,
                            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                          ),
                          child: pw.Text(
                            barLabel,
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              content.add(pw.SizedBox(height: 4));
              content.add(
                pw.Text(
                  '* Class average calculated from students who have attempted the module.',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
                ),
              );
            }

            content.add(pw.SizedBox(height: 20));
            content.add(pw.Divider(color: PdfColor.fromHex('DFF0F3'), thickness: 1));
            content.add(pw.SizedBox(height: 16));

            // ── Individual Student Breakdown ──
            content.add(_pdfSectionTitle('INDIVIDUAL STUDENT BREAKDOWN'));
            content.add(pw.SizedBox(height: 10));

            // Legend
            content.add(
              pw.Row(
                children: [
                  _pdfLegendDot(PdfColor.fromHex('4DB896'), 'Mastered (>=70%)'),
                  pw.SizedBox(width: 16),
                  _pdfLegendDot(PdfColor.fromHex('D4982E'), 'In Progress'),
                  pw.SizedBox(width: 16),
                  _pdfLegendDot(PdfColor.fromHex('B4B2A9'), 'Not Attempted'),
                ],
              ),
            );
            content.add(pw.SizedBox(height: 10));

            // Table header
            content.add(
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('DFF0F3'),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(flex: 3, child: _pdfHeaderCell('Student')),
                    pw.Expanded(flex: 2, child: _pdfHeaderCell('Avg Score')),
                    pw.Expanded(flex: 1, child: _pdfHeaderCell('Points')),
                    pw.Expanded(flex: 1, child: _pdfHeaderCell('Streak')),
                    pw.Expanded(flex: 3, child: _pdfHeaderCell('Modules')),
                    pw.Expanded(flex: 2, child: _pdfHeaderCell('Status')),
                  ],
                ),
              ),
            );

            // Table rows
            for (int i = 0; i < _students.length; i++) {
              final student = _students[i];
              final studentId = student['student_id'] as String;
              final name = student['full_name'] as String;
              final summary = _studentSummaries[studentId];
              final totalPoints = (summary?['totalPoints'] as int?) ?? 0;
              final avgScore = (summary?['avgScore'] as double?) ?? 0.0;
              final streak = (summary?['streak'] as int?) ?? 0;
              final overallStatus = (summary?['overallStatus'] as String?) ?? 'not_started';
              final moduleStatuses = (summary?['moduleStatuses'] as Map<int, String>?) ?? {};

              PdfColor statusColor;
              String statusLabel;
              switch (overallStatus) {
                case 'on_track':
                  statusColor = PdfColor.fromHex('4DB896');
                  statusLabel = 'On Track';
                  break;
                case 'needs_attention':
                  statusColor = PdfColor.fromHex('D4982E');
                  statusLabel = 'Needs Attention';
                  break;
                default:
                  statusColor = PdfColor.fromHex('E57373');
                  statusLabel = 'Not Started';
              }

              content.add(
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                  decoration: pw.BoxDecoration(
                    color: i % 2 == 0 ? PdfColors.white : PdfColor.fromHex('F8FCFC'),
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColor.fromHex('EEF5F6'), width: 0.8),
                    ),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      // Name + ID
                      pw.Expanded(
                        flex: 3,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              name,
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColor.fromHex('0D4A56'),
                              ),
                            ),
                            pw.Text(
                              studentId.toUpperCase(),
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
                            ),
                          ],
                        ),
                      ),
                      // Avg score + mini bar
                      pw.Expanded(
                        flex: 2,
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              overallStatus == 'not_started' ? '--' : '${avgScore.toStringAsFixed(0)}%',
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Stack(
                              children: [
                                pw.Container(
                                  height: 5,
                                  width: 55,
                                  decoration: pw.BoxDecoration(
                                    color: PdfColor.fromHex('E8F5F7'),
                                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                  ),
                                ),
                                pw.Container(
                                  height: 5,
                                  width: 55 * (avgScore / 100).clamp(0.0, 1.0),
                                  decoration: pw.BoxDecoration(
                                    color: statusColor,
                                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Points
                      pw.Expanded(
                        flex: 1,
                        child: pw.Text(
                          '$totalPoints',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: PdfColor.fromHex('D4982E'),
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      // Streak — plain text, no emoji
                      pw.Expanded(
                        flex: 1,
                        child: pw.Text(
                          streak > 0 ? '$streak day${streak == 1 ? '' : 's'}' : '--',
                          style: pw.TextStyle(
                            fontSize: 10,
                            color: streak > 0 ? PdfColor.fromHex('4DB896') : PdfColors.grey,
                          ),
                        ),
                      ),
                      // Module dots
                      pw.Expanded(
                        flex: 3,
                        child: pw.Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: _allModules.map((mod) {
                            final modId = mod['id'] as int;
                            final modStatus = moduleStatuses[modId] ?? 'not_started';
                            PdfColor dotColor;
                            switch (modStatus) {
                              case 'mastered':
                                dotColor = PdfColor.fromHex('4DB896');
                                break;
                              case 'in_progress':
                                dotColor = PdfColor.fromHex('D4982E');
                                break;
                              default:
                                dotColor = PdfColor.fromHex('B4B2A9');
                            }
                            return pw.Container(
                              width: 10,
                              height: 10,
                              decoration: pw.BoxDecoration(
                                color: dotColor,
                                shape: pw.BoxShape.circle,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      // Status — plain text label, no badge shape
                      pw.Expanded(
                        flex: 2,
                        child: pw.Text(
                          statusLabel,
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            content.add(pw.SizedBox(height: 20));

            // ── Students requiring follow-up ──
            if (attentionStudents.isNotEmpty) {
              content.add(pw.Divider(color: PdfColor.fromHex('DFF0F3'), thickness: 1));
              content.add(pw.SizedBox(height: 16));
              content.add(_pdfSectionTitle('STUDENTS REQUIRING FOLLOW-UP'));
              content.add(pw.SizedBox(height: 10));

              for (final student in attentionStudents) {
                final studentId = student['student_id'] as String;
                final name = student['full_name'] as String;
                final summary = _studentSummaries[studentId];
                final overallStatus = (summary?['overallStatus'] as String?) ?? 'not_started';
                final avgScore = (summary?['avgScore'] as double?) ?? 0.0;
                final moduleStatuses = (summary?['moduleStatuses'] as Map<int, String>?) ?? {};

                final notStartedMods = _allModules
                    .where((m) =>
                (moduleStatuses[m['id'] as int] ?? 'not_started') == 'not_started')
                    .map((m) => m['name'] as String)
                    .toList();

                final isNotStarted = overallStatus == 'not_started';
                final flagColor = isNotStarted
                    ? PdfColor.fromHex('E57373')
                    : PdfColor.fromHex('D4982E');
                final flagBg = isNotStarted
                    ? PdfColor.fromHex('FEF2F2')
                    : PdfColor.fromHex('FFFBF0');

                String flagText;
                if (isNotStarted) {
                  flagText =
                  '$name (${studentId.toUpperCase()}) - No activity recorded. Has not started any module. Urgent follow-up required.';
                } else {
                  final notStartedStr = notStartedMods.isNotEmpty
                      ? ' Has not attempted: ${notStartedMods.join(', ')}.'
                      : '';
                  flagText =
                  '$name (${studentId.toUpperCase()}) - Average score ${avgScore.toStringAsFixed(0)}%.$notStartedStr Additional practice sessions recommended.';
                }

                content.add(
                  pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 8),
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: flagBg,
                      border: pw.Border(
                        left: pw.BorderSide(color: flagColor, width: 3),
                      ),
                      borderRadius: const pw.BorderRadius.only(
                        topRight: pw.Radius.circular(5),
                        bottomRight: pw.Radius.circular(5),
                      ),
                    ),
                    child: pw.Text(
                      flagText,
                      style: pw.TextStyle(
                        fontSize: 10,
                        color: isNotStarted
                            ? PdfColor.fromHex('7A1F1F')
                            : PdfColor.fromHex('633806'),
                      ),
                    ),
                  ),
                );
              }
            }

            // ── Footer ──
            content.add(pw.SizedBox(height: 24));
            content.add(pw.Divider(color: PdfColor.fromHex('DFF0F3'), thickness: 0.8));
            content.add(pw.SizedBox(height: 8));
            content.add(
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'FlipKid - Interactive Flashcard Learning System',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
                  ),
                  pw.Text(
                    'Confidential - for teacher use only',
                    style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
                  ),
                ],
              ),
            );

            return content;
          },
        ),
      );

      final bytes = await pdf.save();

      // ── Web: open PDF in a new tab, keep app tab untouched ──
      if (kIsWeb) {
        final blob = html.Blob([bytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.window.open(url, '_blank');
        Future.delayed(const Duration(minutes: 1), () {
          html.Url.revokeObjectUrl(url);
        });
      } else {
        // Mobile/desktop — keep original printing behaviour
        await Printing.layoutPdf(
          onLayout: (_) async => bytes,
          name: filename,
        );
      }

      if (mounted) {
        _showPdfDoneDialog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export PDF: $e')),
        );
      }
      rethrow;
    }
  }

  // ── PDF success dialog with Done button ──
  void _showPdfDoneDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DB896).withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle,
                      color: Color(0xFF4DB896), size: 36),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Report Ready',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D4A56)),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your PDF has opened in a new tab. Tap Done to return to the progress report.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Color(0xFF5E8F9A)),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2C8FA0),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                    },
                    child: const Text(
                      'Done',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── PDF helper widgets ──

  pw.Widget _pdfSectionTitle(String title) {
    return pw.Text(
      title,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: PdfColor.fromHex('5E8F9A'),
        letterSpacing: 0.8,
      ),
    );
  }

  pw.Widget _pdfHeaderCell(String text) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: PdfColor.fromHex('0D4A56'),
      ),
    );
  }

  pw.Widget _pdfStatBox(String label, String value, PdfColor color) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromHex('F2F9FA'),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
          border: pw.Border.all(color: PdfColor.fromHex('DFF0F3'), width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: color,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _pdfLegendDot(PdfColor color, String label) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 8,
          height: 8,
          decoration: pw.BoxDecoration(color: color, shape: pw.BoxShape.circle),
        ),
        pw.SizedBox(width: 4),
        pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey)),
      ],
    );
  }

  // ── Helpers ──

  String _displayId(String id) => id.toUpperCase();

  Color _statusColor(String status) {
    switch (status) {
      case 'on_track':
        return const Color(0xFF4DB896);
      case 'needs_attention':
        return const Color(0xFFD4982E);
      default:
        return const Color(0xFFE57373);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'on_track':
        return 'On track';
      case 'needs_attention':
        return 'Needs attention';
      default:
        return 'Not started';
    }
  }

  Color _dotColor(String status) {
    switch (status) {
      case 'mastered':
        return const Color(0xFF4DB896);
      case 'in_progress':
        return const Color(0xFFD4982E);
      default:
        return const Color(0xFFB4B2A9);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Progress Report',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF2C8FA0),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export class report',
            onPressed: _students.isEmpty ? null : _generateAndSharePdf,
          ),
          IconButton(
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'Manage Students',
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ManageStudentsScreen()),
              );
              if (result == true) await _loadData();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Individual Report'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2C8FA0)))
          : TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildIndividualTab(),
        ],
      ),
    );
  }

  // ── TAB 1: Class Overview ──
  Widget _buildOverviewTab() {
    final displayedStudents = _overviewFilter == 'all'
        ? _students
        : _students.where((student) {
      final summary = _studentSummaries[student['student_id']];
      final status = (summary?['overallStatus'] as String?) ?? 'not_started';
      return status == _overviewFilter;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary stat cards — now 4 cards including Needs Attention
          Row(
            children: [
              _overviewStatCard(
                label: 'Total students',
                value: '${_students.length}',
                color: const Color(0xFF2C8FA0),
              ),
              const SizedBox(width: 8),
              _overviewStatCard(
                label: 'On track',
                value: '$_onTrackCount',
                color: const Color(0xFF4DB896),
              ),
              const SizedBox(width: 8),
              _overviewStatCard(
                label: 'Needs attention',
                value: '$_needsAttentionCount',
                color: const Color(0xFFD4982E),
              ),
              const SizedBox(width: 8),
              _overviewStatCard(
                label: 'Not started',
                value: '$_notStartedCount',
                color: const Color(0xFFE57373),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Legend
          Row(
            children: [
              _legendDot(const Color(0xFF4DB896), 'Mastered'),
              const SizedBox(width: 14),
              _legendDot(const Color(0xFFD4982E), 'In progress'),
              const SizedBox(width: 14),
              _legendDot(const Color(0xFFB4B2A9), 'Not started'),
            ],
          ),
          const SizedBox(height: 14),

          // Students header + filter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Students',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D4A56))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2C8FA0).withAlpha(60)),
                  boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF2C8FA0).withAlpha(10),
                        blurRadius: 6,
                        offset: const Offset(0, 2))
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _overviewFilter,
                    isDense: true,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2C8FA0)),
                    icon: const Icon(Icons.keyboard_arrow_down,
                        color: Color(0xFF2C8FA0), size: 18),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All students')),
                      DropdownMenuItem(value: 'on_track', child: Text('On track')),
                      DropdownMenuItem(
                          value: 'needs_attention', child: Text('Needs attention')),
                      DropdownMenuItem(value: 'not_started', child: Text('Not started')),
                    ],
                    onChanged: (val) => setState(() => _overviewFilter = val ?? 'all'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_students.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text('No students yet. Add one to get started.',
                    style: TextStyle(color: Color(0xFF5E8F9A))),
              ),
            )
          else if (displayedStudents.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 40),
                child: Text(
                  'No students in this category.',
                  style: TextStyle(color: Color(0xFF5E8F9A)),
                ),
              ),
            )
          else
            ...displayedStudents.map((student) {
              final studentId = student['student_id'] as String;
              final name = student['full_name'] as String;
              final summary = _studentSummaries[studentId];
              final overallStatus = (summary?['overallStatus'] as String?) ?? 'not_started';
              final avgScore = (summary?['avgScore'] as double?) ?? 0.0;
              final totalPoints = (summary?['totalPoints'] as int?) ?? 0;
              final streak = (summary?['streak'] as int?) ?? 0;
              final moduleStatuses = (summary?['moduleStatuses'] as Map<int, String>?) ?? {};
              final initials = name
                  .trim()
                  .split(' ')
                  .take(2)
                  .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
                  .join();
              final statusColor = _statusColor(overallStatus);

              return GestureDetector(
                onTap: () async {
                  _tabController.animateTo(1);
                  await _viewProgress(studentId, name);
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                          color: const Color(0xFF2C8FA0).withAlpha(10),
                          blurRadius: 6,
                          offset: const Offset(0, 2))
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: statusColor.withAlpha(30),
                        child: Text(initials,
                            style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: Color(0xFF0D4A56))),
                            Text(
                              'ID: ${_displayId(studentId)} · $totalPoints pts · $streak day streak',
                              style: const TextStyle(fontSize: 11, color: Color(0xFF5E8F9A)),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (avgScore / 100).clamp(0.0, 1.0),
                                backgroundColor: const Color(0xFFF0F7F5),
                                color: statusColor,
                                minHeight: 5,
                              ),
                            ),
                            const SizedBox(height: 5),
                            if (_allModules.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                children: _allModules.take(5).map((mod) {
                                  final modId = mod['id'] as int;
                                  final modStatus = moduleStatuses[modId] ?? 'not_started';
                                  final modName = mod['name'] as String;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: _dotColor(modStatus),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(modName,
                                          style: const TextStyle(
                                              fontSize: 10, color: Color(0xFF5E8F9A))),
                                    ],
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(30),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _statusLabel(overallStatus),
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${avgScore.toStringAsFixed(0)}%',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: statusColor),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, color: Color(0xFF5E8F9A), size: 18),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Tap a student to view their full progress report',
              style: TextStyle(fontSize: 11, color: Color(0xFF5E8F9A)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewStatCard(
      {required String label, required String value, required Color color}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: color.withAlpha(15), blurRadius: 8, offset: const Offset(0, 3))
          ],
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, color: Color(0xFF5E8F9A))),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF5E8F9A))),
      ],
    );
  }

  // ── TAB 2: Individual Report ──
  Widget _buildIndividualTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search bar
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFF2C8FA0).withAlpha(15),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search student by name or ID...',
                hintStyle: const TextStyle(color: Color(0xFF5E8F9A)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF2C8FA0)),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear, color: Color(0xFF5E8F9A)),
                  onPressed: () {
                    _searchCtrl.clear();
                    _filterStudents();
                  },
                )
                    : null,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
          ),

          if (_searchCtrl.text.isNotEmpty && _filteredStudents.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF2C8FA0).withAlpha(10),
                      blurRadius: 8,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Column(
                children: _filteredStudents.map((s) {
                  final isSelected = s['student_id'] == _selectedStudentId;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? const Color(0xFF2C8FA0)
                          : const Color(0xFF2C8FA0).withAlpha(30),
                      child: Text(
                        (s['full_name'] as String)[0].toUpperCase(),
                        style: TextStyle(
                          color: isSelected ? Colors.white : const Color(0xFF2C8FA0),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(s['full_name'],
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, color: Color(0xFF0D4A56))),
                    subtitle: Text('ID: ${_displayId(s['student_id'])}',
                        style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 12)),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: Color(0xFF2C8FA0))
                        : null,
                    onTap: () {
                      _searchCtrl.clear();
                      _filterStudents();
                      _viewProgress(s['student_id'], s['full_name']);
                    },
                  );
                }).toList(),
              ),
            ),
          ] else if (_searchCtrl.text.isNotEmpty && _filteredStudents.isEmpty) ...[
            const SizedBox(height: 12),
            const Center(
                child: Text('No students found',
                    style: TextStyle(color: Color(0xFF5E8F9A)))),
          ],

          if (_selectedStudentId != null) ...[
            const SizedBox(height: 20),

            // Student card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF2C8FA0), Color(0xFF1A7A8A)]),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF2C8FA0).withAlpha(60),
                      blurRadius: 12,
                      offset: const Offset(0, 6))
                ],
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Colors.white24,
                    radius: 24,
                    child: Icon(Icons.person, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_selectedStudentName,
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                      Text('ID: ${_displayId(_selectedStudentId!)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Encouragement
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _encouragementColor.withAlpha(20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _encouragementColor.withAlpha(50)),
              ),
              child: Row(
                children: [
                  Icon(
                    _averageScore >= 80
                        ? Icons.emoji_emotions
                        : _averageScore >= 60
                        ? Icons.thumb_up
                        : Icons.grass,
                    color: _encouragementColor,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_encouragementMessage,
                        style: TextStyle(
                            color: _encouragementColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stats row
            Row(
              children: [
                _statCard(
                    label: 'Total Points',
                    value: '$_totalPoints',
                    icon: Icons.stars,
                    color: const Color(0xFFD4982E)),
                const SizedBox(width: 12),
                _statCard(
                    label: 'Avg Score',
                    value: '${_averageScore.toStringAsFixed(0)}%',
                    icon: Icons.trending_up,
                    color: const Color(0xFF2C8FA0)),
                const SizedBox(width: 12),
                _statCard(
                    label: 'Day Streak',
                    value: '$_streak',
                    icon: Icons.local_fire_department,
                    color: const Color(0xFFD4982E)),
              ],
            ),
            const SizedBox(height: 24),

            _buildRecentActivity(),
            const SizedBox(height: 24),

            _buildModuleScores(),
            const SizedBox(height: 24),

            if (_moduleChartData.isNotEmpty) ...[
              _buildProgressChart(),
              const SizedBox(height: 20),
            ],
          ] else if (_students.isEmpty) ...[
            const SizedBox(height: 40),
            const Center(
              child: Text(
                'No students yet.\nAdd a student to get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF5E8F9A), fontSize: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statCard(
      {required String label,
        required String value,
        required IconData icon,
        required Color color}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: color.withAlpha(15), blurRadius: 10, offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            Text(label,
                style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 11),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Recent Activity',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0D4A56))),
        const SizedBox(height: 12),
        if (_recentActivities.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration:
            BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Center(
                child: Text('No activity yet',
                    style: TextStyle(color: Color(0xFF5E8F9A)))),
          )
        else
          ..._recentActivities.map((p) {
            final score = p['score'] as int;
            final isFlashcard = score == 10;
            final isPassed = !isFlashcard && score >= 60;
            final modName = _allModules.firstWhere(
                  (m) => m['id'] == p['module_id'],
              orElse: () => {'name': 'Module ${p['module_id']}'},
            )['name'];
            final date = DateTime.parse(p['date'] as String).toLocal();
            final dateStr =
                '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF2C8FA0).withAlpha(10),
                      blurRadius: 6,
                      offset: const Offset(0, 2))
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isFlashcard
                          ? const Color(0xFF2C8FA0).withAlpha(20)
                          : isPassed
                          ? const Color(0xFF4DB896).withAlpha(20)
                          : const Color(0xFFD4982E).withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isFlashcard
                          ? Icons.menu_book
                          : isPassed
                          ? Icons.check_circle
                          : Icons.quiz,
                      color: isFlashcard
                          ? const Color(0xFF2C8FA0)
                          : isPassed
                          ? const Color(0xFF4DB896)
                          : const Color(0xFFD4982E),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(modName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, color: Color(0xFF0D4A56))),
                        Text(
                          isFlashcard
                              ? 'Read flashcard • $dateStr'
                              : 'Quiz: $score% • $dateStr',
                          style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isFlashcard
                          ? const Color(0xFF2C8FA0).withAlpha(20)
                          : isPassed
                          ? const Color(0xFF4DB896).withAlpha(30)
                          : const Color(0xFFD4982E).withAlpha(30),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      isFlashcard ? 'Flashcard' : isPassed ? 'Passed' : 'Practice',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isFlashcard
                            ? const Color(0xFF2C8FA0)
                            : isPassed
                            ? const Color(0xFF3A9E82)
                            : const Color(0xFFB8832A),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildModuleScores() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Module Scores',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0D4A56))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF2C8FA0).withAlpha(20),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text('$_modulesMastered / $_modulesAttempted mastered',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2C8FA0))),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_moduleScores.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration:
            BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const Center(
                child: Text('No quiz attempts yet',
                    style: TextStyle(color: Color(0xFF5E8F9A)))),
          )
        else
          ..._moduleScores.entries.map((entry) {
            final modId = entry.key;
            final score = entry.value;
            final isMastered = score >= 70;
            final name = _allModules.firstWhere(
                  (m) => m['id'] == modId,
              orElse: () => {'name': 'Module $modId'},
            )['name'];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF2C8FA0).withAlpha(10),
                      blurRadius: 6,
                      offset: const Offset(0, 2))
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, color: Color(0xFF0D4A56))),
                      Container(
                        padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isMastered
                              ? const Color(0xFF4DB896).withAlpha(30)
                              : const Color(0xFFD4982E).withAlpha(30),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text('${score.toStringAsFixed(0)}%',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isMastered
                                    ? const Color(0xFF3A9E82)
                                    : const Color(0xFFB8832A))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (score / 100).clamp(0.0, 1.0),
                      backgroundColor: const Color(0xFFF0F7F5),
                      color: isMastered
                          ? const Color(0xFF4DB896)
                          : const Color(0xFFD4982E),
                      minHeight: 8,
                    ),
                  ),
                  if (isMastered) ...[
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        Icon(Icons.star, color: Color(0xFFD4982E), size: 14),
                        SizedBox(width: 4),
                        Text('Mastered!',
                            style: TextStyle(
                                color: Color(0xFFD4982E),
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildProgressChart() {
    final moduleIds = _moduleChartData.keys.toList();
    final maxAttempts = _moduleChartData.values
        .map((s) => s.length)
        .fold(0, (a, b) => a > b ? a : b);
    final maxX = (maxAttempts - 1).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quiz Progress Over Time',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0D4A56)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: moduleIds.asMap().entries.map((entry) {
            final modId = entry.value;
            final color = _chartColors[entry.key % _chartColors.length];
            final name = _allModules.firstWhere(
                  (m) => m['id'] == modId,
              orElse: () => {'name': 'Module $modId'},
            )['name'];
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 4),
                Text(name,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF5E8F9A))),
              ],
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Container(
          height: 220,
          padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFF2C8FA0).withAlpha(15),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
            ],
          ),
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: 100,
              minX: 0,
              maxX: maxX < 1 ? 1 : maxX,
              gridData: FlGridData(
                show: true,
                horizontalInterval: 20,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: const Color(0xFF2C8FA0).withAlpha(20),
                  strokeWidth: 1,
                ),
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 20,
                    reservedSize: 36,
                    getTitlesWidget: (val, _) => Text(
                      '${val.toInt()}%',
                      style: const TextStyle(fontSize: 10, color: Color(0xFF5E8F9A)),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      for (var modId in moduleIds) {
                        final dates = _moduleChartDates[modId]!;
                        if (idx < dates.length) {
                          final d = dates[idx];
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${d.day}/${d.month}',
                              style: const TextStyle(
                                  fontSize: 9, color: Color(0xFF5E8F9A)),
                            ),
                          );
                        }
                      }
                      return const Text('');
                    },
                  ),
                ),
                rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              lineBarsData: moduleIds.asMap().entries.map((entry) {
                final modId = entry.value;
                final color = _chartColors[entry.key % _chartColors.length];
                final spots = _moduleChartData[modId]!;
                final isSingleAttempt = spots.length == 1;
                final renderSpots = isSingleAttempt
                    ? [spots.first, FlSpot(maxX < 1 ? 1 : maxX, spots.first.y)]
                    : spots;
                return LineChartBarData(
                  spots: renderSpots,
                  isCurved: spots.length > 2,
                  color: color,
                  barWidth: isSingleAttempt ? 2 : 2.5,
                  dashArray: isSingleAttempt ? [6, 4] : null,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, _, __, idx) {
                      if (isSingleAttempt && spot.x != 0) {
                        return FlDotCirclePainter(
                          radius: 0,
                          color: Colors.transparent,
                          strokeWidth: 0,
                          strokeColor: Colors.transparent,
                        );
                      }
                      return FlDotCirclePainter(
                        radius: isSingleAttempt ? 6 : 4,
                        color: color,
                        strokeWidth: 2,
                        strokeColor: Colors.white,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: !isSingleAttempt,
                    color: color.withAlpha(20),
                  ),
                );
              }).toList(),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (spots) => spots.map((s) {
                    return LineTooltipItem(
                      '${s.y.toInt()}%',
                      const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chart updates as student completes more quizzes',
          style: TextStyle(fontSize: 11, color: Color(0xFF5E8F9A)),
        ),
      ],
    );
  }
}