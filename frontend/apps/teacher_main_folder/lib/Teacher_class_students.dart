import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'package:main_login/main.dart' as main_login;

// --- Data Structures ---
class Student {
  final String id;
  final String name;
  final double attendanceMonthlyPct;
  final double attendanceHalfYearlyPct;
  final double attendanceYearlyPct;

  Student({
    required this.id,
    required this.name,
    required this.attendanceMonthlyPct,
    required this.attendanceHalfYearlyPct,
    required this.attendanceYearlyPct,
  });
}

// --- Main App ---
void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Teacher Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: const Color(0xFFF4F4F6),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(
            color: Color(0xFF111111),
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
      home: const StudentDashboardScreen(),
    );
  }
}

// --- Dashboard Screen ---
class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  List<Student> allStudents = [];
  int totalClassStudents = 0;
  double classAverageAttendance = 0.0;
  String className = '';
  String section = '';
  bool isLoading = true;
  bool isAssigned = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    setState(() => isLoading = true);
    try {
      // Prefer teacher's assigned class (class_teacher_class/section); fallback to first class from list
      Map<String, dynamic>? summary = await ApiService.fetchMyClassSummary();
      if (summary == null || (summary['total_students'] as int? ?? 0) == 0) {
        final classes = await ApiService.fetchTeacherClasses();
        if (classes.isNotEmpty) {
          final firstClassId = int.tryParse(classes.first['id'].toString()) ?? 0;
          summary = await ApiService.fetchClassSummary(firstClassId);
        }
      }
      if (summary != null) {
        final total = summary['total_students'] as int? ?? 0;
        final classAvg = (summary['class_average_attendance'] as num?)?.toDouble() ?? 0.0;
        final cName = summary['class_name']?.toString() ?? '';
        final sec = summary['section']?.toString() ?? '';
        final list = summary['students'] as List<dynamic>? ?? [];
        List<Student> fetchedStudents = [];
        for (var s in list) {
          final m = s is Map ? Map<String, dynamic>.from(s) : <String, dynamic>{};
          fetchedStudents.add(
            Student(
              id: m['student_id']?.toString() ?? m['id']?.toString() ?? 'N/A',
              name: m['name']?.toString() ?? 'Unknown',
              attendanceMonthlyPct: (m['attendance_monthly_pct'] as num?)?.toDouble() ?? 0.0,
              attendanceHalfYearlyPct: (m['attendance_half_yearly_pct'] as num?)?.toDouble() ?? 0.0,
              attendanceYearlyPct: (m['attendance_yearly_pct'] as num?)?.toDouble() ?? 0.0,
            ),
          );
        }
        setState(() {
          isAssigned = true;
          totalClassStudents = total;
          classAverageAttendance = classAvg;
          className = cName;
          section = sec;
          allStudents = fetchedStudents;
          isLoading = false;
        });
      } else {
        setState(() {
          isAssigned = false;
          totalClassStudents = 0;
          classAverageAttendance = 0.0;
          className = '';
          section = '';
          allStudents = [];
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading class summary: $e');
      setState(() => isLoading = false);
    }
  }

  void _showStudentDetails(BuildContext context, Student student) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          student.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF111111),
          ),
        ),
        content: Text(
          'ID: ${student.id}\n'
          'Monthly attendance: ${student.attendanceMonthlyPct.toStringAsFixed(1)}%\n'
          'Half-yearly attendance: ${student.attendanceHalfYearlyPct.toStringAsFixed(1)}%\n'
          'Yearly attendance: ${student.attendanceYearlyPct.toStringAsFixed(1)}%',
          style: const TextStyle(color: Color(0xFF222222)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              'Close',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF667eea),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _goBack() {
    Navigator.of(context).pop();
  }

  Widget _buildSummaryCard(String label, String value, {String? subtitle}) {
    return Container(
      height: 118,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 5, offset: Offset(0, 2)),
        ],
        border: const Border(
          left: BorderSide(color: Color(0xFF6A11CB), width: 4),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF555555),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6A11CB),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 22,
              color: Color(0xFF111111),
            ),
          ),
        ],
      ),
    );
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const main_login.LoginScreen(),
                  ),
                  (route) => false,
                );
              },
              child: const Text('Logout', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) {
        if (didPop) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(75),
          child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF4C5FD7), Color(0xFF6A11CB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 10.0,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: _goBack,
                    tooltip: 'Back',
                  ),
                  const Text(
                    'Class Students',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          offset: Offset(1, 1),
                          blurRadius: 2,
                          color: Colors.black38,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isLoading)
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF6A11CB),
                      ),
                    ),
                    SizedBox(height: 20),
                    Text(
                      'Loading students...',
                      style: TextStyle(color: Color(0xFF555555), fontSize: 14),
                    ),
                  ],
                ),
              )
            else if (!isAssigned)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Text(
                    '(The class is not assigned)',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF555555),
                    ),
                  ),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Summary: total students & class average attendance
                  Row(
                    children: [
                      Expanded(
                        child: _buildSummaryCard(
                        'Total Students',
                        '$totalClassStudents',
                        subtitle: (className.isNotEmpty || section.isNotEmpty)
                            ? [
                                if (className.isNotEmpty) className,
                                if (section.isNotEmpty)
                                  section.toLowerCase().startsWith('section') ? section : 'Section $section',
                              ].join(' - ')
                            : null,
                      ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSummaryCard('Class Average Attendance', '${classAverageAttendance.toStringAsFixed(1)}%'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: allStudents.length,
                    itemBuilder: (context, index) {
                      final student = allStudents[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 20.0),
                        child: StudentCard(
                          student: student,
                          onViewDetails: () =>
                              _showStudentDetails(context, student),
                        ),
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
      ),
      ),
    );
  }
}

// --- Student Card ---
class StudentCard extends StatelessWidget {
  final Student student;
  final VoidCallback onViewDetails;

  const StudentCard({
    super.key,
    required this.student,
    required this.onViewDetails,
  });

  Widget _buildDetailItem(
    String label,
    String value,
    Color labelColor, {
    Color? valueColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: labelColor.withValues(alpha: 0.9),
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: valueColor ?? const Color(0xFF000000),
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF9F9FB),
          borderRadius: BorderRadius.circular(12),
          border: const Border(left: BorderSide(color: Color(0xFF6A11CB), width: 4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              student.name,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111111),
              ),
            ),
            Text(
              student.id,
              style: const TextStyle(
                color: Color(0xFF6A11CB),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildDetailItem(
                  'Monthly',
                  '${student.attendanceMonthlyPct.toStringAsFixed(1)}%',
                  const Color(0xFF555555),
                ),
                const SizedBox(width: 8),
                _buildDetailItem(
                  'Half-yearly',
                  '${student.attendanceHalfYearlyPct.toStringAsFixed(1)}%',
                  const Color(0xFF555555),
                ),
                const SizedBox(width: 8),
                _buildDetailItem(
                  'Yearly',
                  '${student.attendanceYearlyPct.toStringAsFixed(1)}%',
                  const Color(0xFF555555),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildActionButton('View details', const Color(0xFF6A11CB), onViewDetails),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    String text,
    Color baseColor,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: baseColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          padding: const EdgeInsets.symmetric(vertical: 8),
        ),
        child: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
    );
  }
}
