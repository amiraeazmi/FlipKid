import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../common/supabase_service.dart';

class ParentViewProgress extends StatefulWidget {
  final String studentId;
  const ParentViewProgress({super.key, required this.studentId});

  @override
  State<ParentViewProgress> createState() => _ParentViewProgressState();
}

class _ParentViewProgressState extends State<ParentViewProgress> {
  Map<String, dynamic>? _student;
  List<Map<String, dynamic>> _allProgress = [];
  Map<int, String> _moduleNames = {};
  bool _loading = true;

  int _totalPoints = 0;
  double _averageScore = 0;
  int _streak = 0;
  int _modulesAttempted = 0;
  int _modulesMastered = 0;

  Map<int, double> _moduleAverages = {};
  List<Map<String, dynamic>> _recentActivities = [];

  String _encouragementMessage = '';
  Color _encouragementColor = const Color(0xFF4DB896);

  // Chart data
  Map<int, List<FlSpot>> _moduleChartData = {};
  Map<int, List<DateTime>> _moduleChartDates = {};
  final List<Color> _chartColors = [
    const Color(0xFF2C8FA0),
    const Color(0xFF4DB896),
    const Color(0xFFD4982E),
    const Color(0xFFE57373),
    const Color(0xFF9575CD),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final studentFuture = SupabaseService().getStudentById(widget.studentId);
      final modulesFuture = SupabaseService().getAllModules();
      final progressFuture = SupabaseService().getAllProgressRecords(widget.studentId);
      final latestScoresFuture = SupabaseService().getModuleAvgScores(widget.studentId);

      final student = await studentFuture;
      final modules = await modulesFuture;
      final progress = await progressFuture;
      final latestScores = await latestScoresFuture;

      if (!mounted) return;

      final namesMap = <int, String>{};
      for (var m in modules) {
        namesMap[m['id'] as int] = m['name'] as String;
      }

      _allProgress = progress;
      _moduleNames = namesMap;
      _student = student;
      _moduleAverages = latestScores;

      _computeStats();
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

  void _computeStats() {
    if (_allProgress.isEmpty) {
      _totalPoints = 0;
      _averageScore = 0;
      _streak = 0;
      _modulesAttempted = 0;
      _modulesMastered = 0;
      _recentActivities = [];
      _moduleChartData = {};
      _moduleChartDates = {};
      _encouragementMessage = 'Start learning to see progress!';
      _encouragementColor = const Color(0xFF5E8F9A);
      return;
    }

    _totalPoints = _allProgress.fold(0, (sum, p) => sum + (p['score'] as int));

    _modulesAttempted = _moduleAverages.length;
    _modulesMastered = _moduleAverages.values.where((s) => s >= 70).length;

    _averageScore = _moduleAverages.isEmpty
        ? 0
        : _moduleAverages.values.reduce((a, b) => a + b) / _moduleAverages.length;

    // Streak
    final dates = _allProgress
        .map((p) => DateTime.parse(p['date'] as String).toLocal())
        .toList();
    dates.sort((a, b) => b.compareTo(a));
    int streak = 0;
    DateTime? currentDate;
    for (var date in dates) {
      final day = DateTime(date.year, date.month, date.day);
      if (currentDate == null) {
        currentDate = day;
        streak = 1;
      } else {
        final difference = currentDate.difference(day).inDays;
        if (difference == 1) {
          streak++;
          currentDate = day;
        } else if (difference == 0) {
          continue;
        } else {
          break;
        }
      }
    }
    _streak = streak;

    // Recent activities
    final sorted = List<Map<String, dynamic>>.from(_allProgress);
    sorted.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    _recentActivities = sorted.take(5).toList();

    // Build per-module chart data (quiz attempts only, sorted by date)
    _moduleChartData = {};
    _moduleChartDates = {};
    final quizOnly = _allProgress.where((p) => (p['score'] as int) != 10).toList();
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

    // Encouragement
    if (_averageScore >= 80) {
      _encouragementMessage = '🌟 Amazing work! Keep up the great effort!';
      _encouragementColor = const Color(0xFF4DB896);
    } else if (_averageScore >= 60) {
      _encouragementMessage = '💪 Good progress! Let\'s aim for mastery!';
      _encouragementColor = const Color(0xFFD4982E);
    } else if (_averageScore > 0) {
      _encouragementMessage = '🌱 Every step counts! Keep practicing daily.';
      _encouragementColor = const Color(0xFF2C8FA0);
    } else {
      _encouragementMessage = '📖 Start your learning journey today!';
      _encouragementColor = const Color(0xFF5E8F9A);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text('Child Progress Report',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFFD4982E),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        // ✅ Back button
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD4982E)))
          : _student == null
          ? const Center(child: Text('Student not found'))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStudentCard(),
            const SizedBox(height: 20),
            _buildEncouragementCard(),
            const SizedBox(height: 20),
            _buildStatsRow(),
            const SizedBox(height: 20),
            _buildRecentActivity(),
            const SizedBox(height: 20),
            _buildModuleScores(),
            const SizedBox(height: 20),
            if (_moduleChartData.isNotEmpty) ...[
              _buildProgressChart(),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStudentCard() {
    final avatarUrl = _student?['profile_picture_url'] as String?;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    final name = _student!['full_name'] ?? 'Student';
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFFD4982E), Color(0xFFB8832A)]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFFD4982E).withAlpha(60),
              blurRadius: 16,
              offset: const Offset(0, 8))
        ],
      ),
      child: Row(
        children: [
          // ✅ Profile picture
          ClipOval(
            child: hasAvatar
                ? Image.network(
              avatarUrl!,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: Colors.white24,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) => _buildAvatarFallback(initials),
            )
                : _buildAvatarFallback(initials),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _student!['full_name'],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text('ID: ${_student!['student_id']}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                Text('Category: ${_student!['learning_category']}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                Text('Level: ${_student!['learning_level'] ?? 'Beginner'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Fallback avatar with initials
  Widget _buildAvatarFallback(String initials) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(30),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          initials.isNotEmpty ? initials[0] : '?',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 28,
          ),
        ),
      ),
    );
  }

  Widget _buildEncouragementCard() {
    return Container(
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
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_encouragementMessage,
                style: TextStyle(
                    color: _encouragementColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
            child: _statCard(
                label: 'Total Points',
                value: '$_totalPoints',
                icon: Icons.stars,
                color: const Color(0xFFD4982E))),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                label: 'Avg Score',
                value: '${_averageScore.toStringAsFixed(0)}%',
                icon: Icons.trending_up,
                color: const Color(0xFF2C8FA0))),
        const SizedBox(width: 12),
        Expanded(
            child: _statCard(
                label: 'Day Streak',
                value: '$_streak',
                icon: Icons.local_fire_department,
                color: const Color(0xFFD4982E))),
      ],
    );
  }

  Widget _statCard(
      {required String label,
        required String value,
        required IconData icon,
        required Color color}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: color.withAlpha(15),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(label,
              style:
              const TextStyle(color: Color(0xFF5E8F9A), fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Recent Activity',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0D4A56))),
        const SizedBox(height: 12),
        if (_recentActivities.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16)),
            child: const Center(
                child: Text('No activity yet',
                    style: TextStyle(color: Color(0xFF5E8F9A)))),
          )
        else
          ..._recentActivities.map((p) {
            final moduleName =
                _moduleNames[p['module_id']] ?? 'Module ${p['module_id']}';
            final score = p['score'] as int;
            final isFlashcard = score == 10;
            final isPassed = !isFlashcard && score >= 60;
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
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(moduleName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0D4A56))),
                        Text(
                          isFlashcard
                              ? 'Read flashcard • $dateStr'
                              : 'Quiz: $score% • $dateStr',
                          style: const TextStyle(
                              color: Color(0xFF5E8F9A), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isFlashcard
                          ? const Color(0xFF2C8FA0).withAlpha(20)
                          : isPassed
                          ? const Color(0xFF4DB896).withAlpha(30)
                          : const Color(0xFFD4982E).withAlpha(30),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      isFlashcard
                          ? 'Read 📖'
                          : isPassed
                          ? 'Passed ✅'
                          : 'Practice 🔄',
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
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFD4982E).withAlpha(20),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text('$_modulesMastered / $_modulesAttempted mastered',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD4982E))),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_moduleAverages.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16)),
            child: const Center(
                child: Text('No quiz attempts yet',
                    style: TextStyle(color: Color(0xFF5E8F9A)))),
          )
        else
          ..._moduleAverages.entries.map((entry) {
            final modId = entry.key;
            final score = entry.value;
            final isMastered = score >= 70;
            final name = _moduleNames[modId] ?? 'Module $modId';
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
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0D4A56))),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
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
                  const SizedBox(height: 4),
                  if (isMastered)
                    const Row(
                      children: [
                        Icon(Icons.star, color: Color(0xFFD4982E), size: 14),
                        SizedBox(width: 4),
                        Text('Mastered! 🌟',
                            style: TextStyle(
                                color: Color(0xFFD4982E),
                                fontSize: 11,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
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
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0D4A56)),
        ),
        const SizedBox(height: 8),

        // Legend
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: moduleIds.asMap().entries.map((entry) {
            final modId = entry.value;
            final color = _chartColors[entry.key % _chartColors.length];
            final name = _moduleNames[modId] ?? 'Module $modId';
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                        color: color, shape: BoxShape.circle)),
                const SizedBox(width: 4),
                Text(name,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF5E8F9A))),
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
                  color: const Color(0xFFD4982E).withAlpha(15),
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
                  color: const Color(0xFFD4982E).withAlpha(20),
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
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF5E8F9A)),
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
                                  fontSize: 9,
                                  color: Color(0xFF5E8F9A)),
                            ),
                          );
                        }
                      }
                      return const Text('');
                    },
                  ),
                ),
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
              ),
              lineBarsData: moduleIds.asMap().entries.map((entry) {
                final modId = entry.value;
                final color =
                _chartColors[entry.key % _chartColors.length];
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
                    getDotPainter: (spot, _, __, ___) {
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
          'Chart updates as your child completes more quizzes',
          style: TextStyle(fontSize: 11, color: Color(0xFF5E8F9A)),
        ),
      ],
    );
  }
}