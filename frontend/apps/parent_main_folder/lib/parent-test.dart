import 'package:flutter/material.dart';
import 'services/api_service.dart' as api;

void main() {
  runApp(const ParentPortalApp());
}

class ParentPortalApp extends StatelessWidget {
  const ParentPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Test Management - Parent Portal',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        primaryColor: const Color(0xFF6A67FC),
        fontFamily: 'Roboto',
      ),
      home: const TestManagementPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class TestManagementPage extends StatefulWidget {
  final String? studentId;
  const TestManagementPage({super.key, this.studentId});

  @override
  State<TestManagementPage> createState() => _TestManagementPageState();
}

class _TestManagementPageState extends State<TestManagementPage> {
  // State variables
  List<dynamic> _tests = [];
  bool _isLoading = true;
  String? _errorMessage;
  /// Filter for exam list: 'all' | 'upcoming' | 'completed'
  String _examFilter = 'upcoming';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      String? targetStudentId = widget.studentId;
      String? classId;
      String? sectionId;

      // Ensure we have a student ID to work with
      if (targetStudentId == null) {
          final profile = await api.ApiService.fetchStudentProfile();
          if (profile != null) {
            if (profile['student_id'] != null) {
              targetStudentId = profile['student_id'].toString();
            } else if (profile['id'] != null) {
               targetStudentId = profile['id'].toString();
            }

          // EXTRACT CLASS INFO FROM PROFILE (Now available via updated serializer)
            if (profile['student_classes'] != null && (profile['student_classes'] as List).isNotEmpty) {
                final firstClass = (profile['student_classes'] as List)[0];
                classId = firstClass['class_id']?.toString();
            }
            if (profile['section'] != null) {
                sectionId = profile['section'].toString();
            }
          }
      }

      if (targetStudentId != null) {
          // If we still don't have classId, try to fetch full details (fallback)
          if (classId == null) {
              try {
                  final studentData = await api.ApiService.fetchStudentById(int.parse(targetStudentId));
                  if (studentData != null) {
                    if (studentData['student_classes'] != null && (studentData['student_classes'] as List).isNotEmpty) {
                        final firstClass = (studentData['student_classes'] as List)[0];
                        classId = (firstClass['class_obj']?['id'] ?? firstClass['class_id'])?.toString();
                    }
                     if (studentData['section'] != null) {
                        sectionId = studentData['section'].toString();
                    }
                  }
              } catch (e) {
                print('Error fetching extra student details for class info: $e');
              }
          }

          // 2. Fetch exams for this student with class fallback
          final exams = await api.ApiService.fetchStudentExams(
              studentId: targetStudentId,
              classId: classId,
              sectionId: sectionId
          );
          
          if (exams != null) {
            setState(() {
              _tests = exams;
              _isLoading = false;
            });
            return;
          }
      }

      
      // Fallback if no profile or empty
       setState(() {
        _isLoading = false;
        _tests = []; // Verify with user if empty state is OK
      });

    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = "Failed to load exams: $e";
      });
    }
  }

  void _showAction(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // --- Status and Icon Mapping (Unchanged) ---
  Map<String, dynamic> _getStatusStyle(String status) {
    if (status == 'upcoming') {
      return {
        'color': Colors.orange,
        'icon': Icons.schedule,
        'label': 'Upcoming',
        'badgeBg': Colors.orange.withValues(alpha: 0.15),
        'badgeFg': Colors.orange.darken(0.3),
      };
    }
    return {
      'color': Colors.green,
      'icon': Icons.check_circle_outline,
      'label': 'Completed',
      'badgeBg': Colors.green.withValues(alpha: 0.15),
      'badgeFg': Colors.green.darken(0.3),
    };
  }

  // --- Main Build Method ---
  @override
  Widget build(BuildContext context) {
    final totalTests = _tests.length;
    final upcomingTests = _tests
        .where((t) => t['status'] == 'upcoming')
        .length;
    final completedTests = _tests
        .where((t) => t['status'] == 'completed')
        .length;

    // Days to Next Test (Simulated: find the earliest upcoming date)
    int daysToNextTest = 0;
    try {
      final upcomingDates = _tests
          .where((t) => t['status'] == 'upcoming')
          .map((t) => DateTime.parse(t['date']!))
          .toList();
      upcomingDates.sort();
      if (upcomingDates.isNotEmpty) {
        daysToNextTest =
            upcomingDates.first.difference(DateTime.now()).inDays + 1;
        if (daysToNextTest < 0) daysToNextTest = 0;
      }
    } catch (_) {
      daysToNextTest = 0;
    }

    // Apply Upcoming / Completed filter
    final filteredTests = _examFilter == 'upcoming'
        ? _tests.where((t) => t['status'] == 'upcoming').toList()
        : _examFilter == 'completed'
            ? _tests.where((t) => t['status'] == 'completed').toList()
            : _tests;

    return Scaffold(
      backgroundColor: const Color(
        0xfff5f6fa,
      ), // Light background color from previous code
      // 1. Mobile AppBar (Matching Image)
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFF6A67FC),
        elevation: 0,
        toolbarHeight: 60,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Exams Dashboard",
          style: TextStyle(
            fontSize: 20,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        centerTitle: false,

        actions: const [],
      ),

      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF6A67FC)),
                  SizedBox(height: 16),
                  Text('Loading exams...', style: TextStyle(color: Color(0xFF666666))),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatsRow(
                    totalTests,
                    upcomingTests,
                    completedTests,
                    daysToNextTest,
                  ),
                  const SizedBox(height: 16),
                  _buildExamFilterButtons(),
                  const SizedBox(height: 20),
                  _buildUpcomingTestsSection(context, filteredTests),
                ],
              ),
            ),
    );
  }

  // --- Widget Builders ---

  Widget _buildStatsRow(
    int total,
    int upcoming,
    int completed,
    int daysToNext,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Total Tests
          _StatCard(
            icon: Icons.collections_bookmark,
            iconColor: Colors.teal, // color used only for top border
            value: total.toString(),
            label: "Total Tests",
          ),
          const SizedBox(width: 10),
          // Upcoming
          _StatCard(
            icon: Icons.hourglass_top,
            iconColor: const Color(0xFF7A63F5),
            value: upcoming.toString(),
            label: "Upcoming",
          ),
          const SizedBox(width: 10),
          // Completed
          _StatCard(
            icon: Icons.check_box,
            iconColor: const Color(0xFF27DFA2),
            value: completed.toString(),
            label: "Completed",
          ),
          const SizedBox(width: 10),
          // Days to Next
          _StatCard(
            icon: Icons.calendar_today,
            iconColor: Colors.redAccent,
            value: daysToNext.toString(),
            label: "Days to Next",
          ),
        ],
      ),
    );
  }

  Widget _buildExamFilterButtons() {
    return Row(
      children: [
        _examFilterChip('All', 'all'),
        const SizedBox(width: 10),
        _examFilterChip('Upcoming', 'upcoming'),
        const SizedBox(width: 10),
        _examFilterChip('Completed', 'completed'),
      ],
    );
  }

  Widget _examFilterChip(String label, String value) {
    final isSelected = _examFilter == value;
    return Material(
      color: isSelected ? const Color(0xFF6A67FC) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => setState(() => _examFilter = value),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? const Color(0xFF6A67FC) : Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.grey.shade700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingTestsSection(
    BuildContext context,
    List<dynamic> testsToShow,
  ) {
    final managementTests = testsToShow.where((t) => t['source'] == 'management').toList();
    final teacherTests = testsToShow.where((t) => t['source'] != 'management').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "The Exam From Management Side",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 10),
        if (managementTests.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text("No exams from management", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: managementTests.length,
            itemBuilder: (context, index) {
              final test = managementTests[index] as Map;
              return _TestItemCard(
                test: test,
                style: _getStatusStyle(test['status'] as String),
                onTap: () => _showTestDetailsDialog(context, test),
              );
            },
          ),
        const SizedBox(height: 20),
        const Text(
          "The Exam From Teacher Side",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 10),
        if (teacherTests.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text("No exams from teacher", style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: teacherTests.length,
            itemBuilder: (context, index) {
              final test = teacherTests[index] as Map;
              return _TestItemCard(
                test: test,
                style: _getStatusStyle(test['status'] as String),
                onTap: () => _showTestDetailsDialog(context, test),
              );
            },
          ),
      ],
    );
  }

  void _showTestDetailsDialog(BuildContext context, Map test) {
    final style = _getStatusStyle(test['status'] as String);
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            test["title"] as String,
            style: TextStyle(color: style['color'] as Color),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _detailRow("Subject", test["subject"]),
                _detailRow("Teacher", test["teacher"]),
                _detailRow("Room", test["room"]),
                _detailRow("Date", test["date"]),
                _detailRow("Time", test["time"]),
                _detailRow("Duration", test["duration"]),
                const Divider(),
                const Text(
                  "Description:",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(test["description"] as String),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(
        "$label: $value",
        style: const TextStyle(fontSize: 15.5, color: Colors.black87),
      ),
    );
  }
}

// --- Reusable Component Widgets ---

class _StatCard extends StatelessWidget {
  final IconData icon; // Changed from String emoji to IconData
  final Color iconColor;
  final String value;
  final String label;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120, // slightly wider for label clarity
      margin: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        // color only applied to the top border as requested
        border: Border(top: BorderSide(color: iconColor, width: 4)),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon kept neutral; color emphasis remains on the top border only
          Icon(icon, color: Colors.grey[700], size: 26),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 24,
              color: Color(0xFF333333),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _TestItemCard extends StatelessWidget {
  final Map test;
  final Map style;
  final VoidCallback onTap;

  const _TestItemCard({
    required this.test,
    required this.style,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(
              left: BorderSide(color: style['color'] as Color, width: 5),
            ),
          ),
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    test["title"] as String,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16.5,
                      color: Color(0xFF333333),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: style['badgeBg'] as Color,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      style['label'] as String,
                      style: TextStyle(
                        color: style['badgeFg'] as Color,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                "📅 ${test["date"]} at ${test["time"]} | ${test["subject"]}",
                style: const TextStyle(fontSize: 13.5, color: Colors.black87),
              ),
              Text(
                "👨‍🏫 ${test["teacher"]} in ${test["room"]} (${test["duration"]})",
                style: const TextStyle(fontSize: 13.5, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              Text(
                "Info: ${test["description"]}",
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF555555)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Extension to darken colors slightly for contrast
extension on Color {
  Color darken(double amount) {
    final hsl = HSLColor.fromColor(this);
    final newLightness = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(newLightness).toColor();
  }
}
