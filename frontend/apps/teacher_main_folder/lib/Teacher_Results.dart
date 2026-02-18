import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import 'package:main_login/main.dart' as main_login;
import 'package:core/utils/capitalization_formatters.dart';
import 'teacher-profile.dart';
import 'services/api_service.dart' as api;

// --- Data Models ---

class Class {
  final String id;
  final String grade;
  final String section;
  final List<String> subjects;

  Class(this.id, this.grade, this.section, this.subjects);

  String get name => "$grade - $section";
}

class StudentResult {
  final String id;
  final String name;
  final String rollNumber;
  final String admissionNumber;
  double marks;
  String percentage;
  String grade;
  String status;

  StudentResult({
    required this.id,
    required this.name,
    required this.rollNumber,
    required this.admissionNumber,
    this.marks = -1, // Use -1 to denote marks not entered
    this.percentage = '-',
    this.grade = '-',
    this.status = '-',
  });
}

class ExamDetails {
  final int? id;
  final String classId;
  final String className;
  final String section;
  final String subject;
  final String examType;
  final String examDate;
  final int totalMarks;
  final int passingMarks;

  ExamDetails({
    this.id,
    required this.classId,
    required this.className,
    required this.section,
    required this.subject,
    required this.examType,
    required this.examDate,
    required this.totalMarks,
    required this.passingMarks,
  });
}

// --- Main Application ---

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Enter Results - Teacher Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Segoe UI',
        colorScheme: ColorScheme.fromSwatch(
          primarySwatch: Colors.deepPurple,
        ).copyWith(secondary: const Color(0xFF51cf66)),
        useMaterial3: true,
      ),
      home: const EnterResultsScreen(),
    );
  }
}

class EnterResultsScreen extends StatefulWidget {
  final bool isEmbedded;
  final ValueNotifier<int>? refreshNotifier;
  final void Function(bool isInEnterMarksView)? onEnterMarksViewChanged;
  final ValueNotifier<int>? backToExamsNotifier;
  const EnterResultsScreen({
    super.key,
    this.isEmbedded = false,
    this.refreshNotifier,
    this.onEnterMarksViewChanged,
    this.backToExamsNotifier,
  });

  @override
  State<EnterResultsScreen> createState() => _EnterResultsScreenState();
}

class _EnterResultsScreenState extends State<EnterResultsScreen> {
  // Hardcoded list of classes as requested
  final List<String> _definedClasses = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
    'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
    'Class 11', 'Class 12'
  ];

  // Real Data
  List<Class> _classes = [];
  late List<String> _uniqueGrades;
  List<String> _currentSections = [];
  List<String> _availableSubjects = [];
  Map<String, TextEditingController> _marksControllers = {};
  List<dynamic> _savedExams = [];
  bool _viewingSavedExams = true;
  bool _isExamsLoading = false;
  /// When non-null, the "Enter Marks" button for this exam id is showing a loading indicator.
  int? _viewResultsLoadingExamId;

  // Form State
  String? _selectedClassId;
  String? _selectedGrade;
  String? _selectedSection;
  String? _selectedSubject;
  String? _selectedExamType;
  final TextEditingController _dateController = TextEditingController(
    text: _getTodayDate(),
  );
  final TextEditingController _sectionController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _totalMarksController = TextEditingController(
    text: '100',
  );
  final TextEditingController _passingMarksController = TextEditingController(
    text: '40',
  );
  final TextEditingController _examTypeController = TextEditingController();
  final _setupFormKey = GlobalKey<FormState>();

  // Results State
  ExamDetails? _currentExamDetails; // Start null for manual selection
  List<StudentResult> _currentStudents = [];
  bool _isLoading = false;
  bool _isEditing = false;
  bool _hasSavedOnce = false;

  @override
  void initState() {
    super.initState();
    _uniqueGrades = List.from(_definedClasses);
    _updateUniqueLists();
    _loadClasses();
    _loadSubjects();
    _loadSavedExams();
    widget.backToExamsNotifier?.addListener(_onBackToExamsRequested);

    // Listen for refreshes from other tabs
    widget.refreshNotifier?.addListener(_handleExternalRefresh);
  }

  void _handleExternalRefresh() {
    if (mounted) {
      _loadSavedExams();
    }
  }

  void _onBackToExamsRequested() {
    _goBackToExams();
  }

  void _goBackToExams() {
    if (!_viewingSavedExams) {
      setState(() {
        _viewingSavedExams = true;
        _currentExamDetails = null;
        _currentStudents = [];
        _hasSavedOnce = false;
        _isEditing = false;
      });
      widget.onEnterMarksViewChanged?.call(false);
    }
  }

  @override
  void dispose() {
    widget.refreshNotifier?.removeListener(_handleExternalRefresh);
    widget.backToExamsNotifier?.removeListener(_onBackToExamsRequested);
    for (var controller in _marksControllers.values) {
      controller.dispose();
    }
    _dateController.dispose();
    _sectionController.dispose();
    _subjectController.dispose();
    _totalMarksController.dispose();
    _passingMarksController.dispose();
    _examTypeController.dispose();
    super.dispose();
  }
  
  static String _getTodayDate() {
    return DateTime.now().toIso8601String().split('T').first;
  }

  Future<void> _loadClasses() async {
    try {
      final data = await api.ApiService.fetchTeacherClasses();
      if (data.isEmpty) {
        // Trigger fallback if data is empty (likely due to API timeout/error handled internally by service)
        throw Exception('No classes fetched');
      }
      setState(() {
        _classes = data.map<Class>((json) {
           // Safely handle id as String
           final id = json['id'].toString(); 
           final grade = json['name']?.toString() ?? 'Class';
           final section = json['section']?.toString() ?? 'A';
           // Use subjects from API if available, else defaults
           List<String> subjs = ['General'];
           if (json['subjects'] != null && (json['subjects'] as List).isNotEmpty) {
              subjs = (json['subjects'] as List).map((e) => e.toString()).toList();
           } else {
             // Fallback subjects
             subjs = ['Mathematics', 'Science', 'English', 'History', 'Geography', 'Physics', 'Chemistry', 'Biology'];
           }
           return Class(id, grade, section, subjs);
        }).toList();
        _updateUniqueLists();
      });
    } catch (e) {
      debugPrint('Error loading classes: $e');
      _showSnackBar('Error loading classes. Please check your connection.');
    }
  }

  void _updateUniqueLists() {
    // Instead of using dynamic grades from fetched classes, use the hardcoded list
    _uniqueGrades = List.from(_definedClasses);
    
    if (_selectedGrade != null) {
      _currentSections = _classes
          .where((c) => c.grade == _selectedGrade)
          .map((c) => c.section)
          .toSet()
          .toList();
      _currentSections.sort();
      
      // If no sections found for this grade in API, provide default A, B, C, D
      if (_currentSections.isEmpty) {
        _currentSections = ['A', 'B', 'C', 'D'];
      }
    } else {
      _currentSections = [];
    }
  }

  void _sortGrades(List<String> grades) {
    final order = [
      'Nursery', 'LKG', 'UKG',
      'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
      'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
      'Class 11', 'Class 12'
    ];
    grades.sort((a, b) {
      int indexA = order.indexOf(a);
      int indexB = order.indexOf(b);
      if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
      if (indexA != -1) return -1;
      if (indexB != -1) return 1;
      return a.compareTo(b);
    });
  }

  Future<void> _loadSavedExams() async {
    setState(() => _isExamsLoading = true);
    try {
      final data = await api.ApiService.fetchTeacherExams();
      setState(() {
        _savedExams = data;
      });
    } catch (e) {
      debugPrint('Error loading saved exams: $e');
    } finally {
      if (mounted) {
        setState(() => _isExamsLoading = false);
      }
    }
  }

  Future<void> _deleteExam(int id) async {
    try {
      final success = await api.ApiService.deleteExam(id);
      if (success) {
        _showSnackBar('Exam record deleted successfully', isError: false);
        _loadSavedExams();
        setState(() {
           _currentExamDetails = null;
           _currentStudents = [];
           _viewingSavedExams = true;
        });
      } else {
        _showSnackBar('Failed to delete exam record');
      }
    } catch (e) {
      _showSnackBar('Error deleting record: $e');
    }
  }

  Future<void> _loadSubjects() async {
    try {
      final data = await api.ApiService.fetchDepartments();
      if (data.isEmpty) throw Exception('No departments fetched');
      
      setState(() {
        _availableSubjects = data.map<String>((json) {
          // Assuming department name is the subject
          return json['name']?.toString() ?? 'General';
        }).toList();
        
        // Ensure we have unique subjects
        _availableSubjects = _availableSubjects.toSet().toList();
        _availableSubjects.sort();
      });
    } catch (e) {
      debugPrint('Error loading subjects: $e');
      _showSnackBar('Error loading subjects.');
    }
  }

  // --- Utility Functions ---

  Class? get _selectedClass => _classes.isEmpty ? null : _classes.firstWhere(
    (cls) => cls.id == _selectedClassId,
    orElse: () => _classes.first, // Fallback might need adjustment if logic requires strict matching
  );

  void _updateSelectedClassId() {
    _selectedSubject = null; // Reset subject
    if (_selectedGrade != null && _selectedSection != null) {
      try {
        final cls = _classes.firstWhere(
          (c) => c.grade == _selectedGrade && c.section == _selectedSection
        );
        _selectedClassId = cls.id;
      } catch (e) {
        _selectedClassId = null; // Combination not found
      }
    } else {
      _selectedClassId = null;
    }
  }

  // --- Business Logic ---

  void _loadStudents() async {
    if (!_setupFormKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _currentStudents = [];
      _isEditing = false;
    });

    final selectedClass = _selectedClass;
    if (selectedClass == null) {
      _showSnackBar('Please select a valid class.');
      setState(() => _isLoading = false);
      return;
    }

    _currentExamDetails = ExamDetails(
      classId: _selectedClassId ?? '0',
      className: _selectedGrade ?? 'Unknown',
      section: _sectionController.text.trim(),
      subject: _subjectController.text.trim(),
      examType: _examTypeController.text.trim().isEmpty ? (_selectedExamType ?? 'N/A') : _examTypeController.text.trim(),
      examDate: _dateController.text,
      totalMarks: int.tryParse(_totalMarksController.text) ?? 100,
      passingMarks: int.tryParse(_passingMarksController.text) ?? 40,
    );

    try {
      // Fetch students with existing marks for the selected context
      final studentsData = await api.ApiService.fetchClassStudentsByName(
        _selectedGrade ?? '', 
        _sectionController.text.trim(),
        subject: _subjectController.text.trim(),
        examType: _examTypeController.text.trim().isEmpty ? (_selectedExamType ?? '') : _examTypeController.text.trim(),
        date: _dateController.text,
      );
      
      List<StudentResult> fetchedStudents = [];
      for (var s in studentsData) {
         final studentObj = s['student'] ?? s; 
         final name = studentObj['student_name'] ?? studentObj['name'] ?? 'Unknown';
         final id = studentObj['id']?.toString() ?? '0';
         final roll = studentObj['student_id']?.toString() ?? 'N/A';
         final admission = studentObj['admission_number']?.toString() ?? 'N/A';
         final marks = (s['marks'] as num?)?.toDouble() ?? -1.0;
         
         final student = StudentResult(
           id: id,
           name: name,
           rollNumber: roll,
           admissionNumber: admission,
           marks: marks,
         );
         // Storing student_id for display if needed separately, 
         // but for now we'll just update the UI to use rollNumber or a specific field.
         // Actually, let's keep it simple and just use the rollNumber in the UI.
         
         // If marks exist, calculate percentage/status
         if (marks >= 0) {
            final totalMarks = int.tryParse(_totalMarksController.text) ?? 100;
            final passingMarks = int.tryParse(_passingMarksController.text) ?? 40;
            final percentage = (marks / totalMarks) * 100;
            student.percentage = '${percentage.toStringAsFixed(1)}%';
            student.status = marks >= passingMarks ? 'Pass' : 'Fail';
            
            // Basic grade logic
            if (percentage >= 90) student.grade = 'A+';
            else if (percentage >= 80) student.grade = 'A';
            else if (percentage >= 70) student.grade = 'B+';
            else if (percentage >= 60) student.grade = 'B';
            else if (percentage >= 50) student.grade = 'C+';
            else if (percentage >= 40) student.grade = 'C';
            else student.grade = 'F';
         }

         fetchedStudents.add(student);
      }
      
      setState(() {
        _currentStudents = fetchedStudents;
        _isLoading = false;
      });
      
    } catch (e) {
       debugPrint('Error loading students: $e');
       _showSnackBar('Failed to load students', isError: true);
       setState(() => _isLoading = false);
    }
  }

  void _updateStudentResult(String studentId, String value) {
    if (_currentExamDetails == null) return;
    
    final marks = double.tryParse(value);

    if (marks == null || marks < 0 || marks > _currentExamDetails!.totalMarks) {
      setState(() {
        final student = _currentStudents.firstWhere((s) => s.id == studentId);
        student.marks = -1;
        student.percentage = '-';
        student.grade = '-';
        student.status = '-';
      });
      return;
    }

    final totalMarks = _currentExamDetails!.totalMarks;
    final passingMarks = _currentExamDetails!.passingMarks;

    final percentage = (marks / totalMarks) * 100;
    String grade;
    if (percentage >= 90) {
      grade = 'A+';
    } else if (percentage >= 80)
      grade = 'A';
    else if (percentage >= 70)
      grade = 'B+';
    else if (percentage >= 60)
      grade = 'B';
    else if (percentage >= 50)
      grade = 'C+';
    else if (percentage >= 40)
      grade = 'C';
    else
      grade = 'F';

    final status = marks >= passingMarks ? 'Pass' : 'Fail';

    setState(() {
      final student = _currentStudents.firstWhere((s) => s.id == studentId);
      student.marks = marks;
      student.percentage = '${percentage.toStringAsFixed(1)}%';
      student.grade = grade;
      student.status = status;
    });
  }

  void _saveResults() async {
    final studentsWithMarks = _currentStudents
        .where((s) => s.marks >= 0)
        .toList();

    if (studentsWithMarks.isEmpty) {
      _showSnackBar(
        'Please enter marks for at least one student.',
        isError: true,
      );
      return;
    }

    final studentsWithoutMarks = _currentStudents
        .where((s) => s.marks == -1)
        .toList();
    if (studentsWithoutMarks.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm Save'),
          content: Text(
            '${studentsWithoutMarks.length} students do not have marks entered. Do you want to save anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(
                'Save Anyway',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isLoading = true);
    _showSnackBar('Saving results...');

    final details = _currentExamDetails!;
    final payload = <String, dynamic>{
      'class_name': details.className,
      'section': details.section,
      'subject': details.subject,
      'exam_type': details.examType,
      'exam_date': details.examDate,
      'total_marks': details.totalMarks,
      'passing_marks': details.passingMarks,
      'grades': studentsWithMarks.map((s) => {
        'student_id': s.id,
        'marks': s.marks,
      }).toList(),
    };
    if (details.id != null) {
      payload['exam_id'] = details.id;
    }

    final response = await api.ApiService.bulkSaveGrades(payload);
    
    if (!mounted) return;
    setState(() => _isLoading = false);
    
    if (response != null) {
      if (response is Map && response.containsKey('error')) {
        _showSnackBar(response['error'], isError: true);
        return;
      }
      
      final int savedCount = response['saved_count'] ?? 0;
      _showSnackBar('Successfully saved $savedCount student results!', isSuccess: true);
      
      if (widget.refreshNotifier != null) {
        widget.refreshNotifier!.value++;
      }

      if (details.id != null) {
        await _loadSavedExams();
        if (!mounted) return;
        setState(() {
          _hasSavedOnce = true;
          _isEditing = false;
        });
      } else {
        await _loadSavedExams();
        if (!mounted) return;
        setState(() {
          _currentExamDetails = null;
          _currentStudents = [];
          _viewingSavedExams = true;
          _isEditing = false;
        });
      }
    } else {
      _showSnackBar('Failed to save results. Please try again.', isError: true);
    }
  }

  void _viewExamResults(dynamic exam) async {
    final examId = int.tryParse(exam['id']?.toString() ?? '');
    setState(() {
      _isLoading = true;
      _viewResultsLoadingExamId = examId;
    });
    try {
      final className = exam['class_obj']?['name']?.toString() ?? 'Class';
      final section = exam['class_obj']?['section']?.toString() ?? 'A';
      final subject = exam['subject']?.toString() ?? 'General';
      final examType = exam['exam_type']?.toString() ?? 'N/A';
      final date = exam['exam_date']?.toString().split('T').first ?? _getTodayDate();
      final totalMarks = int.tryParse(exam['total_marks']?.toString() ?? '100') ?? 100;

      // Parse passing_marks (API may return int or decimal e.g. 40.0)
      int passingMarksVal = 40;
      final pm = exam['passing_marks'];
      if (pm != null) {
        if (pm is num) {
          passingMarksVal = pm.toInt();
        } else {
          final s = pm.toString().trim();
          if (s.isNotEmpty) passingMarksVal = int.tryParse(s.split('.').first) ?? 40;
        }
      }
      _currentExamDetails = ExamDetails(
        id: int.tryParse(exam['id']?.toString() ?? ''),
        classId: exam['class_id']?.toString() ?? '0',
        className: className,
        section: section,
        subject: subject,
        examType: examType,
        examDate: date,
        totalMarks: totalMarks,
        passingMarks: passingMarksVal,
      );

      // Load students with marks for this exam
      final studentsData = await api.ApiService.fetchClassStudentsByName(
        className,
        section,
        subject: subject,
        examType: examType,
        date: date,
        examId: int.tryParse(exam['id']?.toString() ?? ''),
      );

      for (var k in _marksControllers.keys.toList()) {
        _marksControllers[k]?.dispose();
        _marksControllers.remove(k);
      }

      List<StudentResult> fetchedStudents = [];
      for (var s in studentsData) {
        final studentObj = s['student'] ?? s;
        final name = studentObj['student_name'] ?? studentObj['name'] ?? 'Unknown';
        final id = studentObj['id']?.toString() ?? '0';
        final roll = studentObj['student_id']?.toString() ?? 'N/A';
        final admission = studentObj['admission_number']?.toString() ?? 'N/A';
        final marks = (s['marks'] as num?)?.toDouble() ?? -1.0;

        final student = StudentResult(
          id: id,
          name: name,
          rollNumber: roll,
          admissionNumber: admission,
          marks: marks,
        );

        if (marks >= 0) {
          final percentage = (marks / totalMarks) * 100;
          student.percentage = '${percentage.toStringAsFixed(1)}%';
          student.status = marks >= _currentExamDetails!.passingMarks ? 'Pass' : 'Fail';
          
          if (percentage >= 90) student.grade = 'A+';
          else if (percentage >= 80) student.grade = 'A';
          else if (percentage >= 70) student.grade = 'B+';
          else if (percentage >= 60) student.grade = 'B';
          else if (percentage >= 50) student.grade = 'C+';
          else if (percentage >= 40) student.grade = 'C';
          else student.grade = 'F';
        }
        fetchedStudents.add(student);
      }

      final alreadyHasMarks = fetchedStudents.any((s) => s.marks >= 0);
      setState(() {
        _currentStudents = fetchedStudents;
        _viewingSavedExams = false;
        _isLoading = false;
        _viewResultsLoadingExamId = null;
        _hasSavedOnce = alreadyHasMarks;
        _isEditing = !alreadyHasMarks;
      });
      widget.onEnterMarksViewChanged?.call(true);
    } catch (e) {
      debugPrint('Error viewing exam results: $e');
      _showSnackBar('Failed to load exam results');
      setState(() {
        _isLoading = false;
        _viewResultsLoadingExamId = null;
      });
    }
  }

  static String _gradeFromPercentage(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B+';
    if (percentage >= 60) return 'B';
    if (percentage >= 50) return 'C+';
    if (percentage >= 40) return 'C';
    return 'F';
  }

  void _clearResults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Clear'),
        content: const Text(
          'Are you sure you want to clear all entered marks?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(true);
              setState(() {
                for (var student in _currentStudents) {
                  student.marks = -1;
                }
              });
              _showSnackBar('All marks cleared', isSuccess: true);
            },
            child: const Text('Clear All', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        for (var student in _currentStudents) {
          student
            ..marks = -1
            ..percentage = '-'
            ..grade = '-'
            ..status = '-';
        }
      });
      _showSnackBar('All marks cleared!');
    }
  }

  void _showSnackBar(
    String message, {
    bool isError = false,
    bool isSuccess = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Colors.red
            : (isSuccess ? Colors.green : Colors.blueGrey),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // --- Widget Builders ---

  @override
  Widget build(BuildContext context) {
    final isLargeScreen = MediaQuery.of(context).size.width > 900;
    final isResultsLoaded =
        _currentExamDetails != null &&
        !_isLoading &&
        _currentStudents.isNotEmpty; // Check if students are loaded

    final body = CustomScrollView(
      slivers: [
        if (!widget.isEmbedded) _buildHeader(context),
        SliverList(
          delegate: SliverChildListDelegate([
            Padding(
              padding: EdgeInsets.all(isLargeScreen ? 40.0 : 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_viewingSavedExams)
                    _buildSavedExamsList(isLargeScreen)
                  else ...[
                    if (_currentExamDetails == null && !_isLoading)
                      _buildSetupSection(isLargeScreen),
                    if (_isLoading) _buildLoadingSpinner(),
                    if (_currentStudents.isEmpty &&
                        !_isLoading &&
                        _currentExamDetails != null)
                      _buildEmptyResultsMessage(),
                    if (isResultsLoaded) _buildResultsSection(isLargeScreen),
                  ],
                ],
              ),
            ),
          ]),
        ),
      ],
    );

    if (widget.isEmbedded) {
      return body;
    }

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (!_viewingSavedExams) {
          _goBackToExams();
        } else {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: body,
      ),
    );
  }

  Widget _buildSavedExamsList(bool isLargeScreen) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Exams',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (_isExamsLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40.0),
              child: Column(
                children: [
                   SizedBox(
                     width: 40,
                     height: 40,
                     child: CircularProgressIndicator(color: Color(0xFF667eea), strokeWidth: 3),
                   ),
                   SizedBox(height: 15),
                   Text('Loading saved exams...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          )
        else if (_savedExams.isEmpty)
           Center(
             child: Padding(
               padding: const EdgeInsets.all(40.0),
               child: Column(
                 mainAxisSize: MainAxisSize.min,
                 children: [
                   const Text(
                     'There are no added exams.',
                     style: TextStyle(fontSize: 16, color: Color(0xFF666666)),
                     textAlign: TextAlign.center,
                   ),
                   const SizedBox(height: 8),
                   Text(
                     'Click Exam To Enter Marks',
                     style: TextStyle(
                       fontSize: 14,
                       color: Colors.grey.shade600,
                       fontStyle: FontStyle.italic,
                     ),
                     textAlign: TextAlign.center,
                   ),
                 ],
               ),
             ),
           )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isLargeScreen ? 3 : 1,
              childAspectRatio: 2.5,
              crossAxisSpacing: 20,
              mainAxisSpacing: 20,
            ),
            itemCount: _savedExams.length,
            itemBuilder: (context, index) {
              return _buildExamCard(_savedExams[index]);
            },
          ),
      ],
    );
  }

  Widget _buildExamCard(dynamic exam) {
    final title = exam['title']?.toString() ?? 'Exam';
    final className = exam['class_obj']?['name']?.toString() ?? 'Class';
    final subject = exam['subject']?.toString() ?? 'General';
    final date = exam['exam_date']?.toString().split('T').first ?? '';
    final section = exam['class_obj']?['section']?.toString() ?? 'A';
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: const Border(
          top: BorderSide(color: Color(0xFF667eea), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF333333),
                      ),
                    ),
                    Text(
                      '$className ($section) - $title',
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.assignment, color: Color(0xFF667eea)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                date,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              ElevatedButton(
                onPressed: (_viewResultsLoadingExamId != null &&
                        _viewResultsLoadingExamId == int.tryParse(exam['id']?.toString() ?? ''))
                    ? null
                    : () => _viewExamResults(exam),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF667eea),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: (_viewResultsLoadingExamId != null &&
                        _viewResultsLoadingExamId == int.tryParse(exam['id']?.toString() ?? ''))
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Enter Marks', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyResultsMessage() {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF667eea).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 45,
                height: 45,
                child: CircularProgressIndicator(
                  color: Color(0xFF667eea),
                  strokeWidth: 4,
                ),
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Fetching Student Records...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                color: Color(0xFF333333),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'We are searching for students matching your criteria.\nPlease wait a moment.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Color(0xFF666666),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    const Color primaryColor = Color(0xFF667eea);
    const Color secondaryColor = Color(0xFF764ba2);
    final isLargeScreen = MediaQuery.of(context).size.width > 600;

    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.transparent,
      title: const Text('Enter Results', style: TextStyle(color: Colors.white)),
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            // Matching the gradient from the image as closely as possible
            colors: [primaryColor, secondaryColor, Color(0xFFf093fb)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 4,
              offset: Offset(0, 4),
            ),
          ],
        ),
      ),
      // Added back button as per image reference (arrow on left)
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.white),
        onPressed: () {
          if (!_viewingSavedExams) {
            setState(() {
              _viewingSavedExams = true;
              _currentExamDetails = null;
              _currentStudents = [];
            });
          } else {
            Navigator.of(context).pop();
          }
        },
      ),
      actions: const [],
    );
  }


  Widget _buildSetupSection(bool isLargeScreen) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Form(
        key: _setupFormKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '⚙️ Setup Exam Details',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                // Determine layout columns based on available width
                int crossAxisCount = constraints.maxWidth > 800
                    ? 3
                    : (constraints.maxWidth > 500 ? 2 : 1);

                return Wrap(
                  spacing: 20.0,
                  runSpacing: 20.0,
                  children: [
                    // Class Dropdown
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildDropdownField(
                        'Select Class',
                        _uniqueGrades,
                        (value) {
                          setState(() {
                            _selectedGrade = value;
                            _selectedSection = null; // Reset section when class changes
                            _updateUniqueLists();
                            _updateSelectedClassId();
                          });
                        },
                        _selectedGrade,
                      ),
                    ),
                    // Section Field (Text)
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildTextField(
                        'Section',
                        _sectionController,
                        onChanged: (value) {
                          setState(() {
                             _selectedSection = value;
                             _updateSelectedClassId();
                          });
                        },
                        inputFormatters: [FirstLetterUpperCaseFormatter()],
                      ),
                    ),
                    // Subject Field (Text)
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildTextField(
                        'Subject',
                        _subjectController,
                        onChanged: (value) {
                           setState(() {
                             _selectedSubject = value;
                           });
                        },
                      ),
                    ),
                    // Exam Type (text field, first letter uppercase)
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildExamTypeTextField(),
                    ),
                    // Exam Date
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildDateField('Exam Date', _dateController),
                    ),
                    // Total Marks
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildNumberField(
                        'Total Marks',
                        _totalMarksController,
                        min: 1,
                        max: 200,
                      ),
                    ),
                    // Passing Marks
                    SizedBox(
                      width: crossAxisCount > 1
                          ? (constraints.maxWidth / crossAxisCount) - 20
                          : constraints.maxWidth,
                      child: _buildNumberField(
                        'Pass Marks',
                        _passingMarksController,
                        min: 1,
                        max: 200,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _loadStudents(),
              icon: const Icon(Icons.list_alt),
              label: Text(_isLoading ? 'Loading Students...' : 'Load Students'),
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: const Color(0xFF51cf66),
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingSpinner() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 80.0),
      child: Center(
        child: Column(
          children: [
            SizedBox(
              width: 50,
              height: 50,
              child: CircularProgressIndicator(
                color: Color(0xFF667eea),
                strokeWidth: 4,
              ),
            ),
            SizedBox(height: 25),
            Text(
              'Loading students list...',
              style: TextStyle(
                color: Color(0xFF333333),
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection(bool isLargeScreen) {
    return Container(
      margin: const EdgeInsets.only(top: 30),
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        // The inner content of the results section (header, details, table, actions)
        // is inside a Column, which is safe since the outer scroll view manages the overall height.
        children: [
          _buildResultsHeader(),
          _buildExamInfoDetails(),
          if (_hasSavedOnce && !_isEditing) _buildEditOptionBelowExamInfo(),
          _buildStudentsTable(isLargeScreen),
          _buildActionsSection(),
        ],
      ),
    );
  }

  Widget _buildResultsHeader() {
    return const Padding(
      padding: EdgeInsets.only(bottom: 15),
      child: Text(
        '📝 Enter Marks',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: Color(0xFF333333),
        ),
      ),
    );
  }

  Widget _buildEditToggleButton() {
    return ElevatedButton.icon(
      onPressed: () {
        setState(() {
          _isEditing = !_isEditing;
        });
      },
      icon: Icon(_isEditing ? Icons.close : Icons.edit, color: Colors.white),
      label: Text(_isEditing ? 'Cancel' : 'Edit Mode', style: const TextStyle(color: Colors.white)),
      style: ElevatedButton.styleFrom(
        backgroundColor: _isEditing ? Colors.grey : const Color(0xFF667eea),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildEditOptionBelowExamInfo() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton.icon(
            onPressed: () {
              setState(() => _isEditing = true);
            },
            icon: const Icon(Icons.edit, size: 20, color: Color(0xFF667eea)),
            label: const Text(
              'Edit',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF667eea),
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExamInfoDetails() {
    final details = _currentExamDetails!;
    return Container(
      margin: const EdgeInsets.only(top: 20, bottom: 20),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFf8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFe9ecef)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '📋 Exam Information',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF333333),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              int columns = constraints.maxWidth > 700 ? 3 : 2;
              return Wrap(
                spacing: 20.0,
                runSpacing: 10.0,
                children: [
                  _buildDetailItem(
                    'Class',
                    details.className,
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Section',
                    details.section,
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Subject',
                    details.subject,
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Exam Type',
                    details.examType,
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Exam Date',
                    details.examDate,
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Total Marks',
                    details.totalMarks.toString(),
                    columns,
                    constraints.maxWidth,
                  ),
                  _buildDetailItem(
                    'Pass Marks',
                    details.passingMarks.toString(),
                    columns,
                    constraints.maxWidth,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(
    String label,
    String value,
    int columns,
    double maxWidth,
  ) {
    return SizedBox(
      width: (maxWidth / columns) - 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentsTable(bool isLargeScreen) {
    final rowCount = _currentStudents.length;
    final tableHeight = (rowCount * 60.0 + 56).clamp(200.0, 800.0);
    return SizedBox(
      height: tableHeight,
      child: Container(
        constraints: const BoxConstraints(minHeight: 200),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFe9ecef)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: max(0.0, MediaQuery.of(context).size.width - 80),
            ),
            child: DataTable(
              columnSpacing: isLargeScreen ? 30 : 15,
              dataRowMinHeight: 60,
              dataRowMaxHeight: 80,
              headingRowColor: WidgetStateProperty.resolveWith(
                (states) => const Color(0xFF667eea),
              ),
              columns: const [
                DataColumn(
                  label: Text(
                    'Student',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Roll Number',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Marks Obtained',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Percentage',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Grade',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Status',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              rows: _currentStudents
                  .map((student) => _buildDataRow(student))
                  .toList(),
            ),
          ),
        ),
        ),
      ),
    );
  }

  DataRow _buildDataRow(StudentResult student) {
    // Get the input controller associated with the student, or create a new one if needed
    if (!_marksControllers.containsKey(student.id)) {
      _marksControllers[student.id] = TextEditingController(
        text: student.marks >= 0 ? student.marks.toString() : '',
      );
    }
    final controller = _marksControllers[student.id]!;
    final inputBorderColor = student.marks >= 0
        ? const Color(0xFF51cf66)
        : (controller.text.isNotEmpty
              ? const Color(0xFFff6b6b)
              : const Color(0xFFe9ecef));
    final statusColor = student.status == 'Pass'
        ? const Color(0xFF51cf66)
        : (student.status == 'Fail'
              ? const Color(0xFFff6b6b)
              : const Color(0xFF666666));

    return DataRow(
      cells: [
        DataCell(
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(50),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  ),
                ),
                child: Center(
                  child: Text(
                    student.name.substring(0, 1),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    student.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'ID: ${student.admissionNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF666666),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        DataCell(Text(student.rollNumber)),
        DataCell(
          SizedBox(
            width: 80,
            child: TextFormField(
              controller: controller,
              enabled: _isEditing,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: inputBorderColor, width: 2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(
                    color: Color(0xFF667eea),
                    width: 2,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: inputBorderColor, width: 2),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: inputBorderColor.withValues(alpha: 0.5), width: 1),
                ),
                hintText: '0-${_currentExamDetails?.totalMarks}',
                fillColor: _isEditing ? Colors.white : Colors.grey.withValues(alpha: 0.05),
                filled: true,
              ),
              onChanged: (value) => _updateStudentResult(student.id, value),
            ),
          ),
        ),
        DataCell(Text(student.percentage)),
        DataCell(Text(student.grade)),
        DataCell(
          Text(
            student.status,
            style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildActionsSection() {
    return Container(
      padding: const EdgeInsets.only(top: 20),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFf8f9fa), width: 2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (_currentExamDetails?.id != null && _isEditing) ...[
            ElevatedButton.icon(
              onPressed: () => _deleteExam(_currentExamDetails!.id!),
              icon: const Icon(Icons.delete_forever, color: Colors.white),
              label: const Text('Delete'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFc92a2a),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              ),
            ),
            const SizedBox(width: 10),
          ],
          if (_isEditing) ...[
            ElevatedButton.icon(
              onPressed: () => _saveResults(),
              icon: Icon(_hasSavedOnce ? Icons.save : Icons.save),
              label: Text(_hasSavedOnce ? 'Update' : 'Save Results'),
              style: ElevatedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: const Color(0xFF51cf66),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              ),
            ),
          ] else if (_hasSavedOnce)
            const SizedBox.shrink()
          else
            const Text(
              'Enter marks and click Save Results',
              style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
            ),
        ],
      ),
    );
  }

  // --- Form Field Helpers ---

  Widget _buildExamTypeTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Exam Type',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _examTypeController,
          inputFormatters: [CapitalizeWordsInputFormatter()],
          decoration: InputDecoration(
            hintText: 'e.g. Final Exam 1, Half-yearly',
            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 15),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF667eea), width: 2),
            ),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField(
    String label,
    List<String> items,
    Function(String?) onSelect,
    String? selectedValue, {
    bool isEnabled = true,
  }) {
    // Ensure valid value (prevent crash if selected value is not in items)
    final validValue = (selectedValue != null && items.contains(selectedValue))
        ? selectedValue
        : null;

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
        DropdownButtonFormField<String>(
          value: validValue,
          isExpanded: true,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF667eea), width: 2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: isEnabled
                    ? const Color(0xFFe9ecef)
                    : const Color(0xFFf0f0f0),
                width: 2,
              ),
            ),
            fillColor: isEnabled ? Colors.white : const Color(0xFFf0f0f0),
            filled: true,
          ),
          hint: Text('Choose $label...'),
          items: items.map((String value) {
            return DropdownMenuItem<String>(value: value, child: Text(value));
          }).toList(),
          onChanged: isEnabled ? onSelect : null,
          validator: (value) => value == null ? 'Please select a $label' : null,
        ),
      ],
    );
  }

  Widget _buildDateField(String label, TextEditingController controller) {
    // ... existing date field helper ...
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
        TextFormField(
          controller: controller,
          readOnly: true,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF667eea), width: 2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            fillColor: Colors.white,
            filled: true,
          ),
          onTap: () async {
            final DateTime? picked = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
            );
            if (picked != null) {
              controller.text = picked.toIso8601String().split('T').first;
            }
          },
          validator: (value) => value!.isEmpty ? 'Please select a date' : null,
        ),
      ],
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    bool isEnabled = true,
    Function(String)? onChanged,
    List<TextInputFormatter>? inputFormatters,
  }) {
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
        TextFormField(
          controller: controller,
          enabled: isEnabled,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 15,
            ),
            hintText: 'Enter $label...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF667eea), width: 2),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFf0f0f0), width: 2),
            ),
            fillColor: isEnabled ? Colors.white : const Color(0xFFf0f0f0),
            filled: true,
          ),
          onChanged: onChanged,
          validator: (value) => value!.isEmpty ? 'Please enter $label' : null,
        ),
      ],
    );
  }

  Widget _buildNumberField(
    String label,
    TextEditingController controller, {
    int min = 1,
    int max = 100,
  }) {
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
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFF667eea), width: 2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFe9ecef), width: 2),
            ),
          ),
          validator: (value) {
            if (value!.isEmpty) return 'Required';
            final num = int.tryParse(value);
            if (num == null || num < min || num > max) {
              return 'Range: $min - $max';
            }
            return null;
          },
        ),
      ],
    );
  }
}
