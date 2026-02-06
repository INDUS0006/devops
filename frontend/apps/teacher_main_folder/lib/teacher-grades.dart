import 'package:flutter/material.dart';
import 'dart:math';
import 'teacher-profile.dart';
import 'services/api_service.dart' as api;

// Mock Sections (Fallback)
const Map<String, List<String>> fallbackSections = {
  'X': ['A', 'B', 'C'],
  'XI': ['A', 'B', 'C'],
};

void main() {
  runApp(const GradesManagementApp());
}

// --- Data Models (Unchanged) ---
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

  // Method to update status based on grade
  void updateStatus() {
    percentage = grade;
    status = getGradeStatus(grade);
  }
}

String getGradeStatus(int grade) {
  if (grade >= 90) return 'A';
  if (grade >= 80) return 'B';
  if (grade >= 70) return 'C';
  if (grade >= 60) return 'D';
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
  // State variables for data
  bool _isDataLoading = false;

  // Filter selections
  String? selectedClass;
  String? selectedSection;
  String? selectedExamType = 'Midterm Exam';
  
  final List<String> _examTypes = [
    'Midterm Exam', 'Final Exam', 'Monthly Test', 'Unit Test', 'Practical', 'Assignment', 'Project', 'Quiz'
  ];

  List<StudentGrade> currentStudents = [];
  double averageGrade = 0.0;
  int highestGrade = 0;
  int lowestGrade = 0;
  int totalStudents = 0;
  Map<String, int> gradeDistribution = {'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0};

  // Predefined options as requested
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
    // Load initial grades for the default selected class/section
    _loadGrades();

    // Listen for refreshes from other tabs
    widget.refreshNotifier?.addListener(_handleExternalRefresh);
  }

  void _handleExternalRefresh() {
    if (mounted) {
      _loadGrades();
    }
  }

  @override
  void dispose() {
    widget.refreshNotifier?.removeListener(_handleExternalRefresh);
    super.dispose();
  }



  Future<void> _loadGrades() async {
    if (selectedClass == null || selectedSection == null) {
      _showSnackBar('Please select Class and Section.', isError: true);
      return;
    }

    setState(() => _isDataLoading = true);
    try {
      final students = await api.ApiService.fetchClassStudentsByName(
        selectedClass!,
        selectedSection!,
        subject: '', // No longer using subject field
        examType: selectedExamType,
        date: '', // Remove date filter to fetch aggregated results
      );

      setState(() {
        currentStudents = students.map((s) {
          final studentObj = s['student'] ?? s;
          final name = studentObj['student_name'] ?? studentObj['name'] ?? 'Unknown';
          final rollNo = studentObj['student_id']?.toString() ?? 'N/A';
          final studentId = studentObj['id']?.toString() ?? studentObj['user_id']?.toString() ?? '0';
          final marksNum = (s['marks'] as num?)?.toDouble() ?? -1.0;
          final marksInt = marksNum >= 0 ? marksNum.round() : -1;
          
          return StudentGrade(
            id: studentId,
            name: name,
            rollNo: rollNo,
            avatar: name.isNotEmpty ? name.substring(0, 1) : 'S',
            grade: marksInt,
            percentage: marksInt,
            status: marksInt >= 0 ? getGradeStatus(marksInt) : 'F',
            remarks: s['feedback']?.toString() ?? '',
          );
        }).toList();
        
        _updateGradeStats();
        _isDataLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading grades: $e');
      if (mounted) {
        setState(() => _isDataLoading = false);
        _showSnackBar('Error loading grades: $e', isError: true);
      }
    }
  }

  void _updateGrade(String studentId, int newGrade) {
    setState(() {
      final studentIndex = currentStudents.indexWhere((s) => s.id == studentId);
      if (studentIndex != -1) {
        currentStudents[studentIndex].grade = max(0, min(100, newGrade));
        currentStudents[studentIndex].updateStatus();
        _updateGradeStats();
      }
    });
  }

  Future<void> _saveAllGrades() async {
    if (currentStudents.isEmpty) return;
    
    setState(() => _isDataLoading = true);
    try {
      final gradesList = currentStudents.map((s) => {
        'student_id': s.id,
        'score': s.grade,
        'feedback': s.remarks,
      }).toList();

      final data = {
        'class_name': selectedClass,
        'section': selectedSection,
        'subject': '', // No longer using subject field
        'exam_type': selectedExamType,
        'exam_date': _getTodayDate(), // Default to today
        'total_marks': 100, // Default total marks
        'passing_marks': 40, // Default passing marks
        'grades': gradesList,
      };

      final result = await api.ApiService.bulkSaveGrades(data);
      
      setState(() => _isDataLoading = false);
      
      if (result != null) {
        _showSnackBar('Grades saved successfully!');
        
        // Trigger refresh for other modules (like Results)
        if (widget.refreshNotifier != null) {
          widget.refreshNotifier!.value++;
        }
      } else {
        _showSnackBar('Failed to save grades.', isError: true);
      }
    } catch (e) {
      debugPrint('Error saving grades: $e');
      if (mounted) {
        setState(() => _isDataLoading = false);
        _showSnackBar('Error: $e', isError: true);
      }
    }
  }

  void _updateGradeStats() {
    if (currentStudents.isEmpty) {
      averageGrade = 0;
      highestGrade = 0;
      lowestGrade = 0;
      totalStudents = 0;
      gradeDistribution = {'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0};
      return;
    }

    final grades = currentStudents.map((s) => s.grade).toList();
    averageGrade = grades.reduce((a, b) => a + b) / grades.length;
    highestGrade = grades.reduce(max);
    lowestGrade = grades.reduce(min);
    totalStudents = currentStudents.length;

    gradeDistribution = {'A': 0, 'B': 0, 'C': 0, 'D': 0, 'F': 0};
    for (var student in currentStudents) {
      student.updateStatus();
      gradeDistribution[student.status] =
          (gradeDistribution[student.status] ?? 0) + 1;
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

  // Refreshed Stat Card (MODIFIED to include UNIFORM BLUE TOP BORDER)
  Widget _buildStatCard(
    String label,
    String value,
    Color
    color, // This color affects the icon and value text, but NOT the border
    IconData icon,
  ) {
    // Define the uniform blue color for the top border
    const Color uniformBlueBorderColor = Color(0xFF3B82F6); // Royal Blue

    // Fixed width for horizontal scrolling
    return SizedBox(
      width: 175,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: const Border(
            // FIXED BLUE TOP BORDER
            top: BorderSide(color: uniformBlueBorderColor, width: 5.0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.2),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          color: Colors.transparent, // Use Container color
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 25,
                      color: color,
                    ), // Icon uses dynamic color
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: color, // Value text uses dynamic color
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Filter Dropdown Helper (Generic)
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
        Container(
          width: 310, // Increased width for better subject visibility
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonFormField<T>(
            initialValue: currentValue,
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              isDense: true,
            ),
            isExpanded: true,
            hint: Text('Choose $label...'),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // Grade Input Field
  Widget _buildGradeInput(StudentGrade student, Color accentColor) {
    return SizedBox(
      width: 80,
      child: TextFormField(
        initialValue: student.grade.toString(),
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 8,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: accentColor, width: 2),
          ),
        ),
        onFieldSubmitted: (value) {
          final grade = int.tryParse(value) ?? 0;
          _updateGrade(student.id, grade);
        },
        onChanged: (value) {
          final grade = int.tryParse(value) ?? 0;
          if (grade >= 0 && grade <= 100) {
            student.grade = grade;
            student.updateStatus();
            _updateGradeStats();
          }
        },
      ),
    );
  }

  // Grade Status Display Colors
  Color _getStatusColor(String status) {
    switch (status) {
      case 'A':
        return const Color(0xFF10B981); // Emerald Green
      case 'B':
        return const Color(0xFF3B82F6); // Royal Blue
      case 'C':
        return const Color(0xFFFBBF24); // Amber Yellow
      case 'D':
        return const Color(0xFFF87171); // Red
      default:
        return const Color(0xFF6B7280); // Grey
    }
  }

  Widget _buildGradeStatus(String status) {
    final color = _getStatusColor(status);
    final isLight = status == 'C';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isLight ? Colors.black87 : Colors.white,
          fontSize: 14,
        ),
      ),
    );
  }

  // --- Main Render ---

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = MediaQuery.of(context).size.width < 700;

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
          // **MODIFIED: Horizontal Sliding Stats**
          _buildSlidingStats(),
          const SizedBox(height: 30),

          // Filters Section
          _buildFiltersSection(
            classMenuItems,
            sectionMenuItems,
            theme.colorScheme.primary,
          ),
          const SizedBox(height: 30),

          // Loading state
          if (_isDataLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: CircularProgressIndicator(),
              ),
            ),

          // Grades Table Section (Conditional Display)
          if (currentStudents.isNotEmpty && !_isDataLoading)
            _buildGradesSection(isMobile, theme.colorScheme.primary),

          if (currentStudents.isEmpty && !_isDataLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: Text(
                  'No students found for the selected filters. Click "Load Data" to refresh.',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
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
  // *** NEW Widget: Horizontal Sliding Stats ***
  Widget _buildSlidingStats() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatCard(
            'Class Average',
            averageGrade.toStringAsFixed(1),
            const Color(0xFF3B82F6), // Royal Blue
            Icons.trending_up,
          ),
          const SizedBox(width: 6), // Space between cards
          _buildStatCard(
            'Highest Grade',
            highestGrade.toString(),
            const Color(0xFF10B981), // Emerald Green
            Icons.stars,
          ),
          const SizedBox(width: 6), // Space between cards
          _buildStatCard(
            'Lowest Grade',
            lowestGrade.toString(),
            const Color(0xFFF87171), // Red
            Icons.warning_amber,
          ),
          const SizedBox(width: 6), // Space between cards
          _buildStatCard(
            'Total Students',
            totalStudents.toString(),
            const Color(0xFF1E3A8A), // Dark Blue (Primary)
            Icons.groups,
          ),
          // Add extra separation for the scroll edge
          const SizedBox(width: 10),
        ],
      ),
    );
  }
  // *** END NEW Widget ***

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
            _buildDropdown('Class', classItems, selectedClass, (newValue) {
              setState(() {
                selectedClass = newValue;
              });
            }),
            _buildDropdown('Section', sectionItems, selectedSection, (
              newValue,
            ) {
              setState(() {
                selectedSection = newValue;
              });
            }),
            _buildDropdown<String>(
              'Exam Type',
              _examTypes.map((type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Text(type),
                );
              }).toList(),
              selectedExamType,
              (newValue) => setState(() => selectedExamType = newValue),
            ),
            Container(
              alignment: Alignment.bottomLeft,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _loadGrades,
                icon: const Icon(Icons.refresh, size: 20),
                label: const Text(
                  'Load Data',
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

  Widget _buildGradesSection(bool isMobile, Color accentColor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Student Roster',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                ElevatedButton.icon(
                  onPressed: _saveAllGrades,
                  icon: const Icon(Icons.save, color: Colors.white),
                  label: const Text(
                    'Save Changes',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(
                      0xFF10B981,
                    ), // Green save button
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Grades Table (Ensured Horizontal Scrollability)
            SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                    const Color(0xFFF3F4F6),
                  ),
                  columns: const [
                    DataColumn(
                      label: Text(
                        'Student Name',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Roll No',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Grade',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Status',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    DataColumn(
                      label: Text(
                        'Remarks',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                  rows: currentStudents
                      .map(
                        (s) => DataRow(
                          cells: [
                            DataCell(
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: accentColor.withValues(
                                      alpha: 0.1,
                                    ),
                                    child: Text(
                                      s.avatar,
                                      style: TextStyle(
                                        color: accentColor,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    s.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(Text(s.rollNo)),
                            DataCell(_buildGradeInput(s, accentColor)),
                            DataCell(_buildGradeStatus(s.status)),
                            DataCell(
                              SizedBox(
                                width: 150,
                                child: TextFormField(
                                  initialValue: s.remarks,
                                  onChanged: (v) => s.remarks = v,
                                  decoration: InputDecoration(
                                    hintText: 'Add remarks...',
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(4),
                                      borderSide: BorderSide(
                                        color: Colors.grey.shade300,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            const SizedBox(height: 30),

            // Grade Distribution
            _buildGradeDistribution(isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildGradeDistribution(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Grade Distribution',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 15),
        GridView.count(
          crossAxisCount: isMobile ? 3 : 5,
          shrinkWrap: true,
          crossAxisSpacing: 15,
          mainAxisSpacing: 15,
          childAspectRatio: 1,
          physics: const NeverScrollableScrollPhysics(),
          children: gradeDistribution.entries.map((entry) {
            final grade = entry.key;
            final count = entry.value;
            return Card(
              elevation: 2,
              color: Colors.white,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Grade $grade',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: _getStatusColor(grade),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  String getGradeStatus(int score) {
    if (score >= 90) return 'A';
    if (score >= 80) return 'B';
    if (score >= 70) return 'C';
    if (score >= 60) return 'D';
    return 'F';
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

  String _getTodayDate() {
    final now = DateTime.now();
    return "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
  }
}
