import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import 'package:core/utils/capitalization_formatters.dart';
import 'teacher-profile.dart';
import 'services/api_service.dart' as api;

void main() {
  runApp(const GradesManagementApp());
}

/// Letter grade from percentage (matches image: A+, A, B+, B, C+, C, F).
String getGradeLetterFromPercentage(double percentage) {
  if (percentage >= 90) return 'A+';
  if (percentage >= 80) return 'A';
  if (percentage >= 70) return 'B+';
  if (percentage >= 60) return 'B';
  if (percentage >= 50) return 'C+';
  if (percentage >= 40) return 'C';
  return 'F';
}

/// One row in the School Grade Section table: student + per-subject marks + overall.
class StudentGradeRow {
  final String id;
  final String name;
  final String rollNo;
  final String avatar;
  /// Subject name -> marks obtained (may be -1 if not entered).
  final Map<String, double> subjectMarks;
  /// Overall percentage (average of subject percentages); -1 if none.
  final double overallPercentage;
  final String overallLetter;

  StudentGradeRow({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.avatar,
    required this.subjectMarks,
    required this.overallPercentage,
    required this.overallLetter,
  });
}

// Legacy single-grade model (still used for stats where needed)
class StudentGrade {
  final String id;
  final String name;
  final String rollNo;
  final String avatar;
  int grade;
  int percentage;
  String status;
  String remarks;

  StudentGrade({
    required this.id,
    required this.name,
    required this.rollNo,
    required this.avatar,
    required this.grade,
    required this.percentage,
    required this.status,
    required this.remarks,
  });

  void updateStatus() {
    percentage = grade;
    status = getGradeStatus(grade);
  }
}

String getGradeStatus(int grade) {
  if (grade >= 90) return 'A+';
  if (grade >= 80) return 'A';
  if (grade >= 70) return 'B+';
  if (grade >= 60) return 'B';
  if (grade >= 50) return 'C+';
  if (grade >= 40) return 'C';
  return 'F';
}

class GradesManagementApp extends StatelessWidget {
  const GradesManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Grades Management - Teacher Dashboard',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.blueGrey)
            .copyWith(
              primary: const Color(0xFF1E3A8A), // Primary for headers/accents
              surface: const Color(0xFFF3F4F6), // Very light grey background
            ),
        scaffoldBackgroundColor: const Color(0xFFF3F4F6),
        cardTheme: CardThemeData(
          elevation: 5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E3A8A),
          elevation: 0,
          foregroundColor: Colors.white,
        ),
      ),
      home: const GradesDashboard(),
    );
  }
}

// --- Main Dashboard Widget ---
class GradesDashboard extends StatefulWidget {
  final bool isEmbedded;
  final ValueNotifier<int>? refreshNotifier;
  const GradesDashboard({
    super.key,
    this.isEmbedded = false,
    this.refreshNotifier,
  });

  @override
  State<GradesDashboard> createState() => _GradesDashboardState();
}

class _GradesDashboardState extends State<GradesDashboard> {
  bool _isDataLoading = false;

  String? selectedClass;
  String? selectedSection;
  late TextEditingController _sectionController;
  late TextEditingController _examTypeController;

  /// Subjects for the selected exam type (order preserved); empty until Load Data.
  List<String> _examSubjects = [];
  /// Subject -> total marks (for percentage).
  Map<String, int> _examTotalMarks = {};
  /// Rows for School Grade Section table (dynamic subjects + overall).
  List<StudentGradeRow> _studentGradeRows = [];

  List<StudentGrade> currentStudents = [];
  double averageGrade = 0.0;
  int highestGrade = 0;
  int lowestGrade = 0;
  int totalStudents = 0;
  Map<String, int> gradeDistribution = {'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0};
  List<MapEntry<String, String>> subjectWiseGrades = [];

  final List<String> _definedClasses = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
    'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
    'Class 11', 'Class 12'
  ];
  final List<String> _definedSections = ['A', 'B', 'C', 'D'];

  @override
  void initState() {
    super.initState();
    selectedClass = _definedClasses.first;
    selectedSection = _definedSections.first;
    _sectionController = TextEditingController(text: selectedSection ?? 'A');
    _examTypeController = TextEditingController();
    // Do not load in initState to avoid using context/ScaffoldMessenger before build. User clicks "Load Data" to load.

    // Listen for refreshes from other tabs
    widget.refreshNotifier?.addListener(_handleExternalRefresh);
  }

  @override
  void dispose() {
    _sectionController.dispose();
    _examTypeController.dispose();
    widget.refreshNotifier?.removeListener(_handleExternalRefresh);
    super.dispose();
  }

  void _handleExternalRefresh() {
    if (mounted) {
      _loadGrades();
    }
  }



  Future<void> _loadGrades() async {
    if (selectedClass == null || selectedSection == null) {
      _showSnackBar('Please select Class and Section.', isError: true);
      return;
    }

    final examType = _examTypeController.text.trim();
    if (examType.isEmpty) {
      _showSnackBar('Please enter Exam Type.', isError: true);
      return;
    }

    setState(() => _isDataLoading = true);
    try {
      final className = selectedClass!;
      final section = selectedSection!;
      // Use for_grades endpoint so all subjects (Telugu, Hindi, etc.) for this class/section/exam_type are shown for any teacher
      final matchingExams = await api.ApiService.fetchExamsForGrades(className, section, examType);

      final List<String> subjects = [];
      final Map<String, int> totalMarksBySubject = {};
      for (var e in matchingExams) {
        final subj = (e['subject']?.toString() ?? '').trim();
        if (subj.isEmpty) continue;
        final total = (e['total_marks'] is num)
            ? (e['total_marks'] as num).toInt()
            : (int.tryParse(e['total_marks']?.toString() ?? '100') ?? 100);
        if (!subjects.contains(subj)) {
          subjects.add(subj);
          totalMarksBySubject[subj] = total;
        }
      }

      // Student id -> { name, rollNo, avatar, subjectMarks }
      final Map<String, Map<String, dynamic>> studentMap = {};

      for (var exam in matchingExams) {
        final examId = int.tryParse(exam['id']?.toString() ?? '');
        if (examId == 0) continue;
        final subject = (exam['subject']?.toString() ?? '').trim();
        if (subject.isEmpty) continue;

        final studentsData = await api.ApiService.fetchClassStudentsByName(
          className,
          section,
          examId: examId,
        );

        for (var s in studentsData) {
          final studentObj = s['student'] ?? s;
          final studentId = studentObj['id']?.toString() ?? studentObj['user_id']?.toString() ?? '0';
          if (studentId == '0') continue;

          if (!studentMap.containsKey(studentId)) {
            final name = studentObj['student_name'] ?? studentObj['name'] ?? 'Unknown';
            studentMap[studentId] = {
              'name': name,
              'rollNo': studentObj['student_id']?.toString() ?? 'N/A',
              'avatar': (name is String && name.isNotEmpty) ? name.substring(0, 1) : 'S',
              'subjectMarks': <String, double>{},
            };
          }
          final marks = (s['marks'] as num?)?.toDouble();
          if (marks != null && marks >= 0) {
            (studentMap[studentId]!['subjectMarks'] as Map<String, double>)[subject] = marks;
          }
        }
      }

      final List<StudentGradeRow> rows = [];
      for (var entry in studentMap.entries) {
        final id = entry.key;
        final data = entry.value;
        final name = data['name'] as String;
        final rollNo = data['rollNo'] as String;
        final avatar = data['avatar'] as String;
        final Map<String, double> subjectMarks = Map.from(data['subjectMarks'] as Map<String, double>);

        double overallPct = -1.0;
        if (subjects.isNotEmpty) {
          double sumPct = 0;
          int count = 0;
          for (var subj in subjects) {
            final marks = subjectMarks[subj];
            final total = totalMarksBySubject[subj] ?? 100;
            if (marks != null && marks >= 0 && total > 0) {
              sumPct += (marks / total) * 100;
              count++;
            }
          }
          if (count > 0) overallPct = sumPct / count;
        }
        final overallLetter = overallPct >= 0
            ? getGradeLetterFromPercentage(overallPct)
            : '-';

        rows.add(StudentGradeRow(
          id: id,
          name: name,
          rollNo: rollNo,
          avatar: avatar,
          subjectMarks: subjectMarks,
          overallPercentage: overallPct,
          overallLetter: overallLetter,
        ));
      }

      // Sort by name for consistent order
      rows.sort((a, b) => a.name.compareTo(b.name));

      if (mounted) {
        setState(() {
          _examSubjects = subjects;
          _examTotalMarks = totalMarksBySubject;
          _studentGradeRows = rows;
          totalStudents = rows.length;
          _isDataLoading = false;
        });
        _updateGradeStatsFromRows();
        _loadSubjectWiseGrades();
      }
    } catch (e) {
      debugPrint('Error loading grades: $e');
      if (mounted) {
        setState(() {
          _examSubjects = [];
          _examTotalMarks = {};
          _studentGradeRows = [];
          _isDataLoading = false;
        });
        if (mounted) _showSnackBar('Error loading grades: $e', isError: true);
      }
    }
  }

  void _updateGradeStatsFromRows() {
    if (_studentGradeRows.isEmpty) {
      averageGrade = 0;
      highestGrade = 0;
      lowestGrade = 0;
      gradeDistribution = {'A+': 0, 'A': 0, 'B+': 0, 'B': 0, 'C+': 0, 'C': 0, 'F': 0};
      return;
    }
    final pcts = _studentGradeRows
        .map((r) => r.overallPercentage)
        .where((p) => p >= 0)
        .toList();
    if (pcts.isEmpty) {
      averageGrade = 0;
      highestGrade = 0;
      lowestGrade = 0;
    } else {
      averageGrade = pcts.reduce((a, b) => a + b) / pcts.length;
      highestGrade = pcts.map((p) => p.round()).reduce(max);
      lowestGrade = pcts.map((p) => p.round()).reduce(min);
    }
    gradeDistribution = {'A+': 0, 'A': 0, 'B+': 0, 'B': 0, 'C+': 0, 'C': 0, 'F': 0};
    for (var r in _studentGradeRows) {
      if (r.overallPercentage >= 0) {
        final letter = getGradeLetterFromPercentage(r.overallPercentage);
        gradeDistribution[letter] = (gradeDistribution[letter] ?? 0) + 1;
      }
    }
  }

  Future<void> _loadSubjectWiseGrades() async {
    if (selectedClass == null || selectedSection == null) return;
    final examType = _examTypeController.text.trim();
    if (examType.isEmpty) return;
    try {
      final allExams = await api.ApiService.fetchTeacherExams();
      final classSectionExams = allExams.where((e) {
        final name = (e['class_obj'] != null ? e['class_obj']['name']?.toString() : null) ?? '';
        final sec = (e['class_obj'] != null ? e['class_obj']['section']?.toString() : null) ?? '';
        final type = e['exam_type']?.toString().trim() ?? '';
        return name == selectedClass && sec == selectedSection &&
            type.toLowerCase() == examType.toLowerCase();
      }).toList();
      List<MapEntry<String, String>> subjectGrades = [];
      for (var exam in classSectionExams) {
        final id = exam['id'];
        final idInt = id is int ? id : int.tryParse(id?.toString() ?? '');
        if (idInt == 0) continue;
        final subject = exam['subject']?.toString().trim() ?? 'Subject';
        final studentsData = await api.ApiService.fetchClassStudentsByName(
          selectedClass!,
          selectedSection!,
          examId: idInt,
        );
        final marksList = studentsData
            .map((s) => (s['marks'] as num?)?.toDouble())
            .where((m) => m != null && m >= 0)
            .cast<double>()
            .toList();
        if (marksList.isEmpty) continue;
        final avg = marksList.reduce((a, b) => a + b) / marksList.length;
        final letter = getGradeStatus(avg.round());
        subjectGrades.add(MapEntry(subject, letter));
      }
      if (mounted) setState(() => subjectWiseGrades = subjectGrades);
    } catch (e) {
      debugPrint('Error loading subject-wise grades: $e');
      if (mounted) setState(() => subjectWiseGrades = []);
    }
  }

  // --- UI Helpers ---

  // Refreshed AppBar
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      toolbarHeight: kToolbarHeight,
      flexibleSpace: Container(
        // === Gradient background matching the image ===
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF8B47E6), // Purple start (approximated)
              Color(0xFFC764A9), // Pink end (approximated)
            ],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        child: SafeArea(
          child: Builder(
            builder: (context) {
              return Padding(
                padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
                child: Row(
                  children: [
                    // === Back Arrow Icon ===
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 8),

                    // === Title: Grades Management ===
                    const Expanded(
                      child: Text(
                        'Grades Management',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    // === Refresh Icon ===
                    IconButton(
                      icon: const Icon(
                        Icons.refresh,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () {
                        setState(() {
                          _loadGrades();
                        });
                      },
                    ),

                    // === Profile/User Icon ===
                    IconButton(
                      icon: const Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const TeacherProfilePage()),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  static const double _filterFieldWidth = 280;
  static const double _filterFieldHeight = 48;

  Widget _buildDropdown<T>(
    String label,
    List<DropdownMenuItem<T>> items,
    T? currentValue,
    Function(T?) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: _filterFieldWidth,
          height: _filterFieldHeight,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: DropdownButtonFormField<T>(
              initialValue: currentValue,
              decoration: const InputDecoration(
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
              ),
              isExpanded: true,
              hint: Text('Choose $label...'),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  // --- Main Render ---

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Create Dropdown Menu Items from hardcoded lists
    final classMenuItems = _definedClasses
        .map((v) => DropdownMenuItem<String>(value: v, child: Text(v)))
        .toList();

    final sectionMenuItems = _definedSections
        .map((v) => DropdownMenuItem<String>(value: v, child: Text(v)))
        .toList();
    final body = SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title: School Grade Section
          const Text(
            'School Grade Section',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Color(0xFF333333),
            ),
          ),
          const SizedBox(height: 20),

          // Filters: CLASS, SECTION, Exam Type, LOAD DATA
          _buildFiltersSection(
            classMenuItems,
            sectionMenuItems,
            theme.colorScheme.primary,
          ),
          const SizedBox(height: 24),

          if (_isDataLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: CircularProgressIndicator(),
              ),
            ),

          // Table: STUDENT NAME | subject columns | OVERALL GRADE (only when exam type matches; overall always visible)
          if (_studentGradeRows.isNotEmpty && !_isDataLoading) ...[
            _buildSchoolGradeTable(theme.colorScheme.primary),
          ],

          if (_studentGradeRows.isEmpty && !_isDataLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: Text(
                  'No students found for the selected Class, Section and Exam Type. Click "LOAD DATA" to refresh.',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );

    if (widget.isEmbedded) {
      return body;
    }

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _buildAppBar(),
      ),
      body: body,
    );
  }
  /// Table matching image: blue header, STUDENT NAME | subject columns | OVERALL GRADE; footer TOTAL STUDENTS.
  Widget _buildSchoolGradeTable(Color accentColor) {
    const blueHeader = Color(0xFF1E3A8A);
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(blueHeader),
              headingTextStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.white,
                fontSize: 13,
              ),
              columns: [
                const DataColumn(
                  label: Text('STUDENT NAME', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
                ..._examSubjects.map(
                  (s) => DataColumn(
                    label: Text(s.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
                const DataColumn(
                  label: Text('OVERALL GRADE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ],
              rows: List.generate(_studentGradeRows.length, (i) {
                final r = _studentGradeRows[i];
                return DataRow(
                  cells: [
                    DataCell(Text('${r.rollNo}  ${r.name}')),
                    ..._examSubjects.map((subj) {
                      final marks = r.subjectMarks[subj];
                      final total = _examTotalMarks[subj] ?? 100;
                      if (marks == null || marks < 0) {
                        return const DataCell(Text('-'));
                      }
                      final pct = total > 0 ? (marks / total) * 100 : 0.0;
                      final letter = getGradeLetterFromPercentage(pct);
                      return DataCell(Text('${marks.round()} ($letter)'));
                    }),
                    DataCell(
                      Text(
                        r.overallLetter,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Text(
              'TOTAL STUDENTS: ${_studentGradeRows.length}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersSection(
    List<DropdownMenuItem<String>> classItems,
    List<DropdownMenuItem<String>> sectionItems,
    Color accentColor,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 20,
          runSpacing: 20,
          children: [
            _buildDropdown('CLASS', classItems, selectedClass, (newValue) {
              setState(() {
                selectedClass = newValue;
              });
            }),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SECTION',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF333333)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: _filterFieldWidth,
                  height: _filterFieldHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextFormField(
                      controller: _sectionController,
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [FirstLetterUpperCaseFormatter()],
                      decoration: const InputDecoration(
                        hintText: 'e.g. A, B',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        setState(() {
                          selectedSection = v.trim().isEmpty ? null : v.trim();
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Exam Type',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF333333)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: _filterFieldWidth,
                  height: _filterFieldHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextFormField(
                      controller: _examTypeController,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                      decoration: const InputDecoration(
                        hintText: 'e.g. Final Exam 1, Half-yearly',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
              ],
            ),
            Container(
              alignment: Alignment.bottomLeft,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isDataLoading ? null : _loadGrades,
                icon: const Icon(Icons.refresh, size: 20),
                label: const Text(
                  'LOAD DATA',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(150, 48),
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }
}
