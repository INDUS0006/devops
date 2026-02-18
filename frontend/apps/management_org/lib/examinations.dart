import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'package:main_login/main.dart' as main_login;
import 'main.dart' as app;
import 'dashboard.dart';
import 'fees.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';
import 'widgets/edit_exam_dialog.dart';
import 'widgets/add_exam_section.dart';

import 'models/examination.dart';
// Examination class moved to models/examination.dart

String _capitalizeSectionFirst(String s) {
  if (s.isEmpty) return s;
  return s.length == 1 ? s.toUpperCase() : s[0].toUpperCase() + s.substring(1);
}

class ExaminationManagementPage extends StatefulWidget {
  const ExaminationManagementPage({super.key});

  @override
  State<ExaminationManagementPage> createState() =>
      _ExaminationManagementPageState();
}

class _ExaminationManagementPageState
    extends State<ExaminationManagementPage> {
  List<Examination> _allExams = [];
  late List<Examination> _visibleExams;
  
  final ApiService _apiService = ApiService();
  bool get _canEdit => ApiService().userRole != 'financial';

  bool _isLoading = false;
  bool _isSubmitting = false;
  Timer? _statusCheckTimer;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _durationController = TextEditingController();
  final _marksController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  String? _newType;
  String? _newClass;
  String? _newSection;
  final _sectionController = TextEditingController();
  // String? _newSubject; // Changed to text controller
  final _subjectController = TextEditingController();
  DateTime? _newDate;
  TimeOfDay? _newTime;

  String _searchQuery = '';
  String? _statusFilter;
  String? _classFilter;
  // List<DropdownMenuItem<String>> _sectionOptions = []; // Store fetched sections

  // -- Helper Widgets --

  Widget _buildUserInfo() {
    return SchoolProfileHeader(apiService: ApiService());
  }

  void _goToDashboard() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ApiService().userRole == 'financial'
            ? FeesManagementPage()
            : DashboardPage(),
      ),
    );
  }

  Widget _buildBackButton() {
    return InkWell(
      onTap: _goToDashboard,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6C757D), Color(0xFF495057)],
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF495057).withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          children: [
            Icon(Icons.arrow_back, size: 16, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Back to Dashboard',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButtonCompact() {
    return IconButton(
      onPressed: _goToDashboard,
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Back to Dashboard',
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF6C757D).withValues(alpha: 0.15),
      ),
    );
  }

  Widget _buildLogoutButtonCompact() {
    return IconButton(
      onPressed: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Logout'),
            content: const Text('Are you sure you want to logout?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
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
          ),
        );
      },
      icon: const Icon(Icons.logout, color: Color(0xFFFF6B6B)),
      tooltip: 'Logout',
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFFFF6B6B).withValues(alpha: 0.15),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _visibleExams = List<Examination>.from(_allExams);
    _loadExaminations();
    // Start periodic status checking (every minute)
    _statusCheckTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _checkAndUpdateExamStatuses();
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    _marksController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _subjectController.dispose();
    _sectionController.dispose();
    _statusCheckTimer?.cancel();
    super.dispose();
  }

  // -- API Methods --
  
  Future<void> _loadExaminations() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await _apiService.get(Endpoints.examinations);

      if (response.success && response.data != null) {
        List<Examination> exams = [];
        
        // Handle different response formats
        dynamic data = response.data;
        
        // If response is a list, use it directly
        if (data is List) {
          for (var item in data) {
            if (item is Map<String, dynamic>) {
              final exam = _parseExaminationFromJson(item);
              if (exam != null) {
                exams.add(exam);
              }
            }
          }
        }
        // If response is an object with a 'results' field (pagination)
        else if (data is Map<String, dynamic>) {
          if (data['results'] != null && data['results'] is List) {
            for (var item in data['results'] as List) {
              if (item is Map<String, dynamic>) {
                final exam = _parseExaminationFromJson(item);
                if (exam != null) {
                  exams.add(exam);
                }
              }
            }
          }
          // If data itself is a list-like structure
          else if (data['data'] != null && data['data'] is List) {
            for (var item in data['data'] as List) {
              if (item is Map<String, dynamic>) {
                final exam = _parseExaminationFromJson(item);
                if (exam != null) {
                  exams.add(exam);
                }
              }
            }
          }
        }

        setState(() {
          _allExams = exams;
          _filterExams();
        });
        
        // Check and update statuses immediately after loading
        _checkAndUpdateExamStatuses();
      } else {
        // Handle error
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to load examinations: ${response.error ?? "Unknown error"}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading examinations: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Examination? _parseExaminationFromJson(Map<String, dynamic> json) {
    try {
      // Parse dates and times from backend format
      DateTime? examDate;
      TimeOfDay? examTime;
      
      // Parse Exam_Date (DateTime field)
      if (json['Exam_Date'] != null) {
        if (json['Exam_Date'] is String) {
          examDate = DateTime.tryParse(json['Exam_Date']);
        } else if (json['Exam_Date'] is DateTime) {
          examDate = json['Exam_Date'];
        }
      }
      
      // Parse Exam_Time (Time field)
      if (json['Exam_Time'] != null) {
        if (json['Exam_Time'] is String) {
          // Parse time string (format: "HH:MM:SS" or "HH:MM")
          final timeStr = json['Exam_Time'] as String;
          final timeParts = timeStr.split(':');
          if (timeParts.length >= 2) {
            final hour = int.tryParse(timeParts[0]) ?? 0;
            final minute = int.tryParse(timeParts[1]) ?? 0;
            examTime = TimeOfDay(hour: hour, minute: minute);
          }
        }
      }
      
      // If Exam_Date contains time info, extract it
      if (examDate != null && examTime == null) {
        examTime = TimeOfDay(hour: examDate.hour, minute: examDate.minute);
        // Reset date to just the date part
        examDate = DateTime(examDate.year, examDate.month, examDate.day);
      }
      
      // Default values
      examDate ??= DateTime.now();
      examTime ??= TimeOfDay.now();

      return Examination(
        id: json['id'] ?? 0,
        title: json['Exam_Title'] ?? '',
        type: json['Exam_Type'] ?? '',
        date: examDate,
        time: examTime,
        grade: json['Exam_Class'] ?? json['Exam_Grade'] ?? json['grade'] ?? '', // Handle multiple formats
        subject: json['Exam_Subject'] ?? json['subject'] ?? '', // Handle both formats
        durationMinutes: json['Exam_Duration'] ?? 0,
        maxMarks: json['Exam_Marks'] ?? 0,
        description: json['Exam_Description'] ?? '',
        location: json['Exam_Location'] ?? '',
        status: json['Exam_Status'] ?? 'upcoming',
        section: json['Exam_Section'] ?? 'ALL',
      );
    } catch (e) {
      print('Error parsing examination: $e');
      return null;
    }
  }

  static bool _isSlotFilledError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('slot') && lower.contains('filled');
  }

  void _showSlotFilledDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Slot not available'),
        content: const Text(
          'The slot is filled. Another exam is already scheduled for this class, section, date and time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _examinationToJson(Examination exam) {
    // Combine date and time into a single DateTime for Exam_Date
    final examDateTime = DateTime(
      exam.date.year,
      exam.date.month,
      exam.date.day,
      exam.time.hour,
      exam.time.minute,
    );

    return {
      'Exam_Title': exam.title,
      'Exam_Type': exam.type,
      'Exam_Date': examDateTime.toIso8601String(),
      'Exam_Time': '${exam.time.hour.toString().padLeft(2, '0')}:${exam.time.minute.toString().padLeft(2, '0')}:00',
      'Exam_Subject': exam.subject,
      'Exam_Class': exam.grade,
      'Exam_Duration': exam.durationMinutes,
      'Exam_Marks': exam.maxMarks,
      'Exam_Description': exam.description,
      'Exam_Location': exam.location,
      'Exam_Status': exam.status,
      'Exam_Section': exam.section,
    };
  }

  // Check and update exam statuses based on current time
  Future<void> _checkAndUpdateExamStatuses() async {
    if (!mounted || _allExams.isEmpty) return;
    
    final now = DateTime.now();
    List<Map<String, dynamic>> updates = []; // Store {id, newStatus}
    
    for (var exam in _allExams) {
      // Only check upcoming and ongoing exams (skip completed)
      if (exam.status == 'completed') continue;
      
      // Create exam start DateTime
      final examStartDateTime = DateTime(
        exam.date.year,
        exam.date.month,
        exam.date.day,
        exam.time.hour,
        exam.time.minute,
      );
      
      // Calculate exam end time
      final examEndDateTime = examStartDateTime.add(
        Duration(minutes: exam.durationMinutes),
      );
      
      String? newStatus;
      
      // Check if exam should be ongoing
      if (exam.status == 'upcoming' && 
          now.isAfter(examStartDateTime.subtract(const Duration(seconds: 1))) && 
          now.isBefore(examEndDateTime)) {
        newStatus = 'ongoing';
      }
      // Check if exam should be completed
      else if (now.isAfter(examEndDateTime.subtract(const Duration(seconds: 1)))) {
        newStatus = 'completed';
      }
      
      // Only update if status actually changed
      if (newStatus != null && newStatus != exam.status) {
        updates.add({'id': exam.id, 'status': newStatus, 'exam': exam});
      }
    }
    
    // Update database and local state
    if (updates.isNotEmpty) {
      // Update in database
      for (var update in updates) {
        await _updateExamStatus(update['id'], update['status']);
      }
      
      // Update local state
      if (mounted) {
        setState(() {
          for (var update in updates) {
            final exam = update['exam'] as Examination;
            final newStatus = update['status'] as String;
            final index = _allExams.indexWhere((e) => e.id == exam.id);
            if (index != -1) {
              _allExams[index] = exam.copyWith(status: newStatus);
            }
          }
          _filterExams();
        });
      }
    }
  }

  // Update exam status in the database
  Future<void> _updateExamStatus(int examId, String newStatus) async {
    try {
      final response = await _apiService.patch(
        '${Endpoints.examinations}$examId/',
        body: {'Exam_Status': newStatus},
      );
      
      if (!response.success) {
        print('Failed to update exam status: ${response.error}');
      }
    } catch (e) {
      print('Error updating exam status: $e');
    }
  }

  void _filterExams() {
    setState(() {
      _visibleExams = _allExams.where((exam) {
        final matchesSearch = _searchQuery.isEmpty ||
            exam.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            exam.subject.toLowerCase().contains(_searchQuery.toLowerCase());
        final matchesStatus =
            _statusFilter == null || exam.status == _statusFilter;
        final matchesClass = _classFilter == null || exam.grade == _classFilter;
        return matchesSearch && matchesStatus && matchesClass;
      }).toList();
    });
  }

  Map<String, int> _stats() {
    final total = _allExams.length;
    final upcoming =
        _allExams.where((exam) => exam.status == 'upcoming').length;
    final completed =
        _allExams.where((exam) => exam.status == 'completed').length;
    final ongoing =
        _allExams.where((exam) => exam.status == 'ongoing').length;
    final avgScore = completed == 0
        ? 0
        : (_allExams
                .where((exam) => exam.status == 'completed')
                .fold<int>(0, (sum, exam) => sum + exam.maxMarks) /
            completed);
    return {
      'total': total,
      'upcoming': upcoming,
      'completed': completed,
      'ongoing': ongoing,
      'avg': avgScore.round(),
    };
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _newDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() => _newDate = date);
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _newTime ?? TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _newTime = time);
    }
  }



  Future<void> _addExam() async {
    if (!_formKey.currentState!.validate()) return;
    if (_newType == null ||
        _newClass == null ||
        _subjectController.text.isEmpty ||
        _newDate == null ||
        _newTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    // Prepare exam data
    final exam = Examination(
      id: 0, // Will be set by backend
      title: _titleController.text.trim(),
      type: _newType!,
      date: _newDate!,
      time: _newTime!,
      grade: _newClass!,
      subject: _subjectController.text.trim(),
      section: (_newSection != null && _newSection!.trim().isNotEmpty)
          ? _capitalizeSectionFirst(_newSection!.trim())
          : 'ALL',
      durationMinutes: int.parse(_durationController.text.trim()),
      maxMarks: int.parse(_marksController.text.trim()),
      description: _descriptionController.text.trim(),
      location: _locationController.text.trim(),
      status: 'upcoming',
    );

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Convert to backend format
      final examData = _examinationToJson(exam);
      
      // Call API to create examination
      final response = await _apiService.post(
        Endpoints.examinations,
        body: examData,
      );

      if (response.success && response.data != null) {
        // Parse the created exam from response
        final createdExam = _parseExaminationFromJson(response.data);
        
        if (createdExam != null) {
          setState(() {
            _allExams.insert(0, createdExam);
            _filterExams();
          });

          // Clear form
          _formKey.currentState!.reset();
          _titleController.clear();
          _durationController.clear();
          _marksController.clear();
          _descriptionController.clear();
          _locationController.clear();
          _sectionController.clear();
          setState(() {
            _newType = null;
            _newClass = null;
            _newSection = null;
            _subjectController.clear();
            _newDate = null;
            _newTime = null;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Examination added successfully!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          throw Exception('Failed to parse created examination');
        }
      } else {
        final err = response.error ?? 'Failed to create examination';
        if (_isSlotFilledError(err)) {
          if (mounted) _showSlotFilledDialog();
          return;
        }
        throw Exception(err);
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString();
        if (_isSlotFilledError(msg)) {
          _showSlotFilledDialog();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error adding examination: $msg'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _handleDeleteExam(Examination exam) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Examination'),
        content: Text('Are you sure you want to delete "${exam.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final response = await _apiService.delete('${Endpoints.examinations}${exam.id}/');
        
        if (!response.success) {
            throw Exception(response.error ?? 'Failed to delete');
        }

        setState(() {
          _allExams.removeWhere((e) => e.id == exam.id);
          _filterExams();
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Examination deleted successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting: $e')),
          );
        }
      }
    }
  }

  void _handleEditExam(Examination exam) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _EditExamDialog(
        exam: exam,
        onUpdate: (id, data) async {
          final response = await _apiService.put(
            '${Endpoints.examinations}$id/',
            body: data,
          );

          if (response.success) {
            final updatedExam = _parseExaminationFromJson(response.data);
            if (updatedExam != null) {
              setState(() {
                final index = _allExams.indexWhere((e) => e.id == id);
                if (index != -1) {
                  _allExams[index] = updatedExam;
                  _filterExams();
                }
              });
              if (mounted) {
                try {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Examination updated successfully!')),
                  );
                } catch (e) {
                  debugPrint('Ignored SnackBar error: $e');
                }
              }
            }
          } else {
            final err = response.error ?? 'Failed to update';
            if (mounted && _isSlotFilledError(err)) {
              Navigator.of(context).pop(context); // close edit dialog
              _showSlotFilledDialog();
            } else {
              throw Exception(err);
            }
          }
        },
      ),
    );
  }

  void _handleViewExam(Examination exam) {
    showDialog(
      context: context,
      builder: (context) => _EditExamDialog(
        exam: exam,
        onUpdate: (id, data) {
           // No-op for view mode
        }, 
        isReadOnly: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final stats = _stats();

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 1100;
        return Scaffold(
          key: _scaffoldKey,
          drawer: showSidebar
              ? null
              : Drawer(
                  child: SizedBox(
                    width: 280,
                    child: ManagementSidebar(gradient: gradient, activeRoute: '/examinations'),
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar) ManagementSidebar(gradient: gradient, activeRoute: '/examinations'),
              Expanded(
                child: Container(
                  color: const Color(0xFFF5F6FA),
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- TOP HEADER ---
                          GlassContainer(
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                            margin: const EdgeInsets.only(bottom: 30),
                            child: Builder(
                              builder: (context) {
                                final narrow = MediaQuery.sizeOf(context).width < 500;
                                return Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Examinations',
                                        style: TextStyle(
                                          fontSize: narrow ? 20 : 28,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF333333),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ),
                                    if (narrow) ...[
                                      SchoolProfileHeader(apiService: ApiService(), compact: true),
                                      const SizedBox(width: 8),
                                      _buildBackButtonCompact(),
                                      const SizedBox(width: 8),
                                      _buildLogoutButtonCompact(),
                                    ] else ...[
                                      _buildUserInfo(),
                                      const SizedBox(width: 20),
                                      _buildBackButton(),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                          _StatsOverview(stats: stats),
                          const SizedBox(height: 24),
                          LayoutBuilder(
                            builder: (context, inner) {
                              final stacked = inner.maxWidth < 1100;
                              return Flex(
                                mainAxisSize: MainAxisSize.min,
                                direction:
                                    stacked ? Axis.vertical : Axis.horizontal,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              if (ApiService().userRole != 'financial') ...[
                                Flexible(
                                  fit: FlexFit.loose,
                                  child: AddExamSection(
                                    formKey: _formKey,
                                    titleController: _titleController,
                                    typeValue: _newType,
                                    onTypeChanged: (value) =>
                                        setState(() => _newType = value),
                                    dateValue: _newDate,
                                    onPickDate: _pickDate,
                                    timeValue: _newTime,
                                    onPickTime: _pickTime,
                                    classValue: _newClass,
                                    onClassChanged: (value) =>
                                        setState(() => _newClass = value),
                                    sectionValue: _newSection,
                                    onSectionChanged: (value) =>
                                        setState(() => _newSection = value),
                                    subjectController: _subjectController,
                                    // subjectValue: _newSubject,
                                    // onSubjectChanged: (value) =>
                                    //     setState(() => _newSubject = value),
                                    durationController: _durationController,
                                    marksController: _marksController,
                                    descriptionController:
                                        _descriptionController,
                                    locationController: _locationController,
                                    onSubmit: _addExam,
                                    isSubmitting: _isSubmitting,
                                  ),
                                ),
                                SizedBox(
                                  width: stacked ? 0 : 24,
                                  height: stacked ? 24 : 0,
                                ),
                              ],
                              Flexible(
                                fit: FlexFit.loose,
                                    child: _SearchFilterSection(
                                      searchQuery: _searchQuery,
                                      onSearchChanged: (value) {
                                        setState(() => _searchQuery = value);
                                        _filterExams();
                                      },
                                      statusFilter: _statusFilter,
                                      onStatusChanged: (value) {
                                        setState(() => _statusFilter = value);
                                        _filterExams();
                                      },
                                      classFilter: _classFilter,
                                      onClassChanged: (value) {
                                        setState(() => _classFilter = value);
                                        _filterExams();
                                      },
                                      exams: _visibleExams,
                                      isLoading: _isLoading,
                                      onEdit: _handleEditExam,
                                      onDelete: _handleDeleteExam,
                                      onView: _handleViewExam,
                                    ),
                                  ),
                                ],
                              );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}



class _StatsOverview extends StatelessWidget {
  final Map<String, int> stats;

  const _StatsOverview({required this.stats});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w < 400 ? 1 : w < 600 ? 2 : w < 900 ? 3 : 4;
        final childAspectRatio = w < 400 ? 2.2 : w < 600 ? 1.5 : 1.35;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 24),
          child: GridView.count(
            crossAxisCount: crossAxisCount,
            childAspectRatio: childAspectRatio,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _StatCard(
                label: 'Total Exams',
                value: '${stats['total'] ?? 0}',
                icon: '📝',
                color: const Color(0xFF667EEA),
              ),
              _StatCard(
                label: 'Upcoming',
                value: '${stats['upcoming'] ?? 0}',
                icon: '📅',
                color: Colors.orange,
              ),
              _StatCard(
                label: 'Completed',
                value: '${stats['completed'] ?? 0}',
                icon: '✅',
                color: Colors.green,
              ),
              _StatCard(
                label: 'Avg Marks',
                value: '${stats['avg'] ?? 0}',
                icon: '📈',
                color: Colors.blue,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(10.0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(icon, style: TextStyle(fontSize: 32, color: color)),
              if (value.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 11,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddExamSection extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController titleController;
  final String? typeValue;
  final ValueChanged<String?> onTypeChanged;
  final DateTime? dateValue;
  final Future<void> Function() onPickDate;
  final TimeOfDay? timeValue;
  final Future<void> Function() onPickTime;
  final String? classValue;
  final ValueChanged<String?> onClassChanged;
  final TextEditingController sectionController; // Changed to controller
  final TextEditingController subjectController;
  final TextEditingController durationController;
  final TextEditingController marksController;
  final TextEditingController descriptionController;
  final TextEditingController locationController;
  final Future<void> Function() onSubmit;
  final bool isSubmitting;
  final String title;
  final String buttonLabel;
  final bool isReadOnly;

  const _AddExamSection({
    required this.formKey,
    required this.titleController,
    required this.typeValue,
    required this.onTypeChanged,
    required this.dateValue,
    required this.onPickDate,
    required this.timeValue,
    required this.onPickTime,
    required this.classValue,
    required this.onClassChanged,
    required this.sectionController, // Changed
    required this.subjectController,
    required this.durationController,
    required this.marksController,
    required this.descriptionController,
    required this.locationController,
    required this.onSubmit,
    required this.isSubmitting,
    this.title = '➕ Add New Examination',
    this.buttonLabel = 'Add Examination',
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isReadOnly) {
       return _buildReadOnlyView(context);
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 600;
            const gap = 16.0;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.description_outlined, color: Colors.blue),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2D3748),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _buildSectionHeader('General Information', Icons.info_outline),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: titleController,
                    label: 'Exam Title *',
                    hint: 'Enter exam title',
                    icon: Icons.title,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                  ),
                  if (isNarrow) ...[
                    const SizedBox(height: gap),
                    _buildDropdown(
                      label: 'Exam Type *',
                      value: typeValue,
                      onChanged: onTypeChanged,
                      icon: Icons.category_outlined,
                      items: const [
                        DropdownMenuItem(value: 'unit-test', child: Text('Unit Test')),
                        DropdownMenuItem(value: 'mid-term', child: Text('Mid Term')),
                        DropdownMenuItem(value: 'final', child: Text('Final Exam')),
                        DropdownMenuItem(value: 'practical', child: Text('Practical')),
                        DropdownMenuItem(value: 'project', child: Text('Project')),
                      ],
                    ),
                    const SizedBox(height: gap),
                    _buildTextField(
                      controller: subjectController,
                      label: 'Subject *',
                      hint: 'Enter subject name',
                      icon: Icons.book_outlined,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdown(
                            label: 'Exam Type *',
                            value: typeValue,
                            onChanged: onTypeChanged,
                            icon: Icons.category_outlined,
                            items: const [
                              DropdownMenuItem(value: 'unit-test', child: Text('Unit Test')),
                              DropdownMenuItem(value: 'mid-term', child: Text('Mid Term')),
                              DropdownMenuItem(value: 'final', child: Text('Final Exam')),
                              DropdownMenuItem(value: 'practical', child: Text('Practical')),
                              DropdownMenuItem(value: 'project', child: Text('Project')),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: subjectController,
                            label: 'Subject *',
                            hint: 'Enter subject name',
                            icon: Icons.book_outlined,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: [CapitalizeWordsInputFormatter()],
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 24),
                  _buildSectionHeader('Schedule Details', Icons.schedule),
                  const SizedBox(height: 16),
                  if (isNarrow) ...[
                    FormField<DateTime>(
                      initialValue: dateValue,
                      validator: (v) => v == null ? 'Required' : null,
                      builder: (state) => _DatePickerField(
                        label: 'Exam Date *',
                        value: dateValue,
                        onTap: () async {
                          await onPickDate();
                          state.didChange(dateValue);
                        },
                        errorText: state.errorText,
                      ),
                    ),
                    const SizedBox(height: gap),
                    FormField<TimeOfDay>(
                      initialValue: timeValue,
                      validator: (v) => v == null ? 'Required' : null,
                      builder: (state) => _TimePickerField(
                        label: 'Exam Time *',
                        value: timeValue,
                        onTap: () async {
                          await onPickTime();
                          state.didChange(timeValue);
                        },
                        errorText: state.errorText,
                      ),
                    ),
                    const SizedBox(height: gap),
                    _buildTextField(
                      controller: durationController,
                      label: 'Duration (mins) *',
                      hint: 'e.g. 120',
                      icon: Icons.timer_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final n = int.tryParse(v.trim());
                        if (n == null) return 'Enter a valid number';
                        if (n < 1 || n > 600) return 'Duration must be 1–600 minutes';
                        return null;
                      },
                    ),
                    const SizedBox(height: gap),
                    _buildTextField(
                      controller: marksController,
                      label: 'Max Marks *',
                      hint: 'e.g. 100',
                      icon: Icons.grade_outlined,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final n = int.tryParse(v.trim());
                        if (n == null) return 'Enter a valid number';
                        if (n < 1 || n > 1000) return 'Marks must be 1–1000';
                        return null;
                      },
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: FormField<DateTime>(
                            initialValue: dateValue,
                            validator: (v) => v == null ? 'Required' : null,
                            builder: (state) => _DatePickerField(
                              label: 'Exam Date *',
                              value: dateValue,
                              onTap: () async {
                                await onPickDate();
                                state.didChange(dateValue);
                              },
                              errorText: state.errorText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: FormField<TimeOfDay>(
                            initialValue: timeValue,
                            validator: (v) => v == null ? 'Required' : null,
                            builder: (state) => _TimePickerField(
                              label: 'Exam Time *',
                              value: timeValue,
                              onTap: () async {
                                await onPickTime();
                                state.didChange(timeValue);
                              },
                              errorText: state.errorText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: durationController,
                            label: 'Duration (mins) *',
                            hint: 'e.g. 120',
                            icon: Icons.timer_outlined,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null) return 'Enter a valid number';
                              if (n < 1 || n > 600) return 'Duration must be 1–600 minutes';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: marksController,
                            label: 'Max Marks *',
                            hint: 'e.g. 100',
                            icon: Icons.grade_outlined,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null) return 'Enter a valid number';
                              if (n < 1 || n > 1000) return 'Marks must be 1–1000';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  _buildSectionHeader('Academic & Location', Icons.school_outlined),
                  const SizedBox(height: 16),
                  if (isNarrow) ...[
                    _buildDropdown(
                      label: 'Class *',
                      value: classValue,
                      onChanged: onClassChanged,
                      icon: Icons.class_outlined,
                      items: _classOptions,
                    ),
                    const SizedBox(height: gap),
                    _buildTextField(
                      controller: sectionController,
                      label: 'Section *',
                      hint: 'e.g. A, ALL',
                      icon: Icons.group_outlined,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[A-Z]')),
                        UpperCaseTextFormatter(),
                      ],
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdown(
                            label: 'Class *',
                            value: classValue,
                            onChanged: onClassChanged,
                            icon: Icons.class_outlined,
                            items: _classOptions,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: sectionController,
                            label: 'Section *',
                            hint: 'e.g. A, ALL',
                            icon: Icons.group_outlined,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[A-Z]')),
                              UpperCaseTextFormatter(),
                            ],
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                        ),
                      ],
                    ),
                  _buildTextField(
                    controller: locationController,
                    label: 'Location/Hall (optional)',
                    hint: 'e.g. Main Hall, Room 101',
                    icon: Icons.location_on_outlined,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    validator: (_) => null,
                  ),
                  _buildTextField(
                    controller: descriptionController,
                    label: 'Description (optional)',
                    hint: 'Enter exam topics or notes',
                    icon: Icons.notes_outlined,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [CapitalizeFirstLetterFormatter()],
                    validator: (_) => null,
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : onSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF667EEA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        shadowColor: Colors.blueAccent.withOpacity(0.5),
                      ),
                      child: isSubmitting
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              buttonLabel,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildReadOnlyView(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.visibility_outlined, color: Colors.blueAccent),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 32),
          
          _buildSectionHeader('General Information', Icons.info_outline),
          const SizedBox(height: 16),
          _buildInfoTile('Exam Title', titleController.text, Icons.title),
          Row(
            children: [
              Expanded(child: _buildInfoTile('Type', typeValue ?? '-', Icons.category_outlined)),
              const SizedBox(width: 16),
              Expanded(child: _buildInfoTile('Subject', subjectController.text, Icons.book_outlined)),
            ],
          ),
          
          const SizedBox(height: 24),
          _buildSectionHeader('Schedule Details', Icons.schedule),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildInfoTile('Date', dateValue != null ? '${dateValue!.day}/${dateValue!.month}/${dateValue!.year}' : '-', Icons.calendar_today)),
              const SizedBox(width: 16),
              Expanded(child: _buildInfoTile('Time', timeValue != null ? '${timeValue!.format(context)}' : '-', Icons.access_time)),
            ],
          ),
          Row(
            children: [
              Expanded(child: _buildInfoTile('Duration', '${durationController.text} mins', Icons.timer_outlined)),
              const SizedBox(width: 16),
              Expanded(child: _buildInfoTile('Max Marks', marksController.text, Icons.grade_outlined)),
            ],
          ),

          const SizedBox(height: 24),
          _buildSectionHeader('Academic & Location', Icons.school_outlined),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildInfoTile('Class', classValue ?? '-', Icons.class_outlined)),
              const SizedBox(width: 16),
              Expanded(child: _buildInfoTile('Section', sectionController.text, Icons.group_outlined)),
            ],
          ),
          _buildInfoTile('Location', locationController.text, Icons.location_on_outlined),
          if (descriptionController.text.isNotEmpty)
            _buildInfoTile('Description', descriptionController.text, Icons.notes_outlined),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.blueGrey),
        const SizedBox(width: 8),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Colors.blueGrey.shade600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(child: Divider(color: Colors.grey.shade200)),
      ],
    );
  }

  Widget _buildInfoTile(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.blueAccent),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF2D3748)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        validator: validator ??
            (value) {
              if (value == null || value.isEmpty) {
                return '$label is required';
              }
              return null;
            },
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, color: Colors.blueAccent),
          alignLabelWithHint: maxLines > 1,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.blueAccent.shade200, width: 2),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required ValueChanged<String?> onChanged,
    required IconData icon,
    required List<DropdownMenuItem<String>> items,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.blueAccent),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('Select')),
          ...items,
        ],
        validator: (val) => val == null ? 'Required' : null,
        onChanged: onChanged,
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final Future<void> Function() onTap;
  final String? errorText;

  const _DatePickerField({
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Select date'
        : '${value!.day}/${value!.month}/${value!.year}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            prefixIcon: const Icon(Icons.calendar_today, color: Colors.blueAccent),
            filled: true,
            fillColor: Colors.grey.shade50,
            errorText: errorText,
          ),
          child: Text(
            text,
            style: TextStyle(
              color: value == null ? Colors.grey : const Color(0xFF2D3748),
              fontWeight: value == null ? FontWeight.normal : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _TimePickerField extends StatelessWidget {
  final String label;
  final TimeOfDay? value;
  final Future<void> Function() onTap;
  final String? errorText;

  const _TimePickerField({
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final text =
        value == null ? 'Select time' : value!.format(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            prefixIcon: const Icon(Icons.access_time, color: Colors.blueAccent),
            filled: true,
            fillColor: Colors.grey.shade50,
            errorText: errorText,
          ),
          child: Text(
            text,
            style: TextStyle(
              color: value == null ? Colors.grey : const Color(0xFF2D3748),
              fontWeight: value == null ? FontWeight.normal : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchFilterSection extends StatelessWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String? statusFilter;
  final ValueChanged<String?> onStatusChanged;
  final String? classFilter;
  final ValueChanged<String?> onClassChanged;
  final List<Examination> exams;
  final bool isLoading;
  final Function(Examination) onEdit;
  final Function(Examination) onDelete;
  final Function(Examination) onView; // Add onView callbck

  const _SearchFilterSection({
    required this.searchQuery,
    required this.onSearchChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.classFilter,
    required this.onClassChanged,
    required this.exams,
    required this.isLoading,
    required this.onEdit,
    required this.onDelete,
    required this.onView, // Add param
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔍 Search & Filter',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          const SizedBox(height: 16),
          TextField(
            decoration: InputDecoration(
              hintText: 'Search examinations...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            textCapitalization: TextCapitalization.words,
            onChanged: onSearchChanged,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: statusFilter,
                  decoration: InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Status')),
                    DropdownMenuItem(value: 'upcoming', child: Text('Upcoming')),
                    DropdownMenuItem(value: 'ongoing', child: Text('Ongoing')),
                    DropdownMenuItem(value: 'completed', child: Text('Completed')),
                  ],
                  onChanged: onStatusChanged,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: classFilter,
                  decoration: InputDecoration(
                    labelText: 'Class',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Classes')),
                    ..._classOptions,
                  ],
                  onChanged: onClassChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: CircularProgressIndicator(),
              ),
            )
          else if (exams.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  children: [
                    Icon(
                      Icons.assignment_outlined,
                      size: 64,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No examinations found',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            _ExamGrid(exams: exams,      onEdit: onEdit,
      onDelete: onDelete,
      onView: onView, // Pass onView
    ),
        ],
      ),
    );
  }
}

class _ExamGrid extends StatelessWidget {
  final List<Examination> exams;
  final Function(Examination) onEdit;
  final Function(Examination) onDelete;
  final Function(Examination) onView; // Add onView callback

  const _ExamGrid({
    required this.exams,
    required this.onEdit,
    required this.onDelete,
    required this.onView, // Add param
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'upcoming':
        return const Color(0xFFFEEBC8);
      case 'ongoing':
        return const Color(0xFFC6F6D5);
      case 'completed':
        return const Color(0xFFBEE3F8);
      default:
        return Colors.grey.shade200;
    }
  }

  Color _statusTextColor(String status) {
    switch (status) {
      case 'upcoming':
        return const Color(0xFF7B341E);
      case 'ongoing':
        return const Color(0xFF2F855A);
      case 'completed':
        return const Color(0xFF2C5282);
      default:
        return Colors.black54;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (exams.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: const [
            Icon(Icons.error_outline, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text('No examinations match your filters'),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < 600 ? 1 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            mainAxisExtent: 300,
          ),
          itemCount: exams.length,
      itemBuilder: (context, index) {
        final exam = exams[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 15,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border(
              left: BorderSide(
                color: _statusTextColor(exam.status),
                width: 5,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                   Expanded(
                    child: Text(
                      exam.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Colors.grey),
                    onSelected: (value) {
                      if (value == 'view') {
                        onView(exam);
                      } else if (value == 'edit') {
                        onEdit(exam);
                      } else if (value == 'delete') {
                        onDelete(exam);
                      }
                    },
                    itemBuilder: (context) {
                      final isRestricted = ApiService().userRole == 'financial';
                      return [
                        const PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(Icons.visibility, size: 20, color: Colors.green),
                              SizedBox(width: 8),
                              Text('View'),
                            ],
                          ),
                        ),
                        if (!isRestricted) ...[
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, size: 20, color: Colors.blue),
                                SizedBox(width: 8),
                                Text('Edit'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, size: 20, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Delete'),
                              ],
                            ),
                          ),
                        ],
                      ];
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _Chip(label: exam.type.replaceAll('-', ' ').toUpperCase()),
                  _Chip(label: exam.grade.replaceAll('-', ' ').toUpperCase()),
                  _Chip(label: 'Sec: ${exam.section}'),
                  _Chip(label: exam.subject.replaceAll('-', ' ').toUpperCase()),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Date: ${exam.date.day}/${exam.date.month}/${exam.date.year}',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Time: ${exam.time.format(context)}',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Duration: ${exam.durationMinutes} mins',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Max Marks: ${exam.maxMarks}',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Location: ${exam.location.isEmpty ? 'TBA' : exam.location}',
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _statusColor(exam.status),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    exam.status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _statusTextColor(exam.status),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
        );
      },
    );
  }
  
  void _showStudentsDialog(BuildContext context, Examination exam) {
    showDialog(
      context: context,
      builder: (context) => _ExamStudentsDialog(exam: exam),
    );
  }
}

class _ExamStudentsDialog extends StatefulWidget {
  final Examination exam;

  const _ExamStudentsDialog({required this.exam});

  @override
  State<_ExamStudentsDialog> createState() => _ExamStudentsDialogState();
}

class _ExamStudentsDialogState extends State<_ExamStudentsDialog> {
  List<dynamic> _students = [];
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  Future<void> _fetchStudents() async {
    try {
      final apiService = ApiService();
      // Mocking fetch logic - in real app, filter by class and section from backend
      // Assuming GET /api/management/students/ has filters
      // Mapping class-1 -> 1, etc.
      String classFilter = widget.exam.grade; // e.g., "class-1"
      String sectionFilter = widget.exam.section;
      
      // Fetch all students (optimize with backend filters if available)
      final response = await apiService.get(Endpoints.students);
      
      if (response.success && response.data != null) {
        List<dynamic> allStudents = [];
        if (response.data is List) {
          allStudents = response.data;
        } else if (response.data is Map && (response.data as Map)['results'] != null) {
          allStudents = (response.data as Map)['results'];
        }

        // Filter locally if backend doesn't support complex filtering yet
        // This is a temporary solution until backend search is optimized
        final filtered = allStudents.where((student) {
             // Basic matching logic
             final studentClass = student['applying_class'] ?? student['class_name'] ?? '';
             final studentSection = student['grade'] ?? ''; // Assuming 'grade' field holds section (A, B, C...) or use proper field
             
             // Normalize strings - remove "class" and "grade" text for easier comparison
             final sClassNorm = studentClass.toString().toLowerCase().replaceAll('class', '').replaceAll('grade', '').trim();
             final eClassNorm = classFilter.toLowerCase().replaceAll('class', '').replaceAll('grade', '').trim();
             
             bool classMatch = sClassNorm == eClassNorm || sClassNorm.contains(eClassNorm) || eClassNorm.contains(sClassNorm);
             bool sectionMatch = sectionFilter == 'ALL' || studentSection.toString().toUpperCase() == sectionFilter;
             
             return classMatch && sectionMatch;
        }).toList();

        if (mounted) {
          setState(() {
            _students = filtered;
            _isLoading = false;
          });
        }
      } else {
         if (mounted) setState(() => _error = 'Failed to load students');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: Container(
          width: 600,
          height: 500,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
               Text(
                'Students for ${widget.exam.title}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              Text(
                'Class: ${widget.exam.grade}, Section: ${widget.exam.section}',
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              if (_isLoading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else if (_error.isNotEmpty)
                Expanded(child: Center(child: Text(_error, style: const TextStyle(color: Colors.red))))
              else if (_students.isEmpty)
                const Expanded(child: Center(child: Text('No students found for this class and section.')))
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: _students.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (context, index) {
                      final student = _students[index];
                      final name = student['student_name'] ?? student['user']?['first_name'] ?? 'Unknown';
                      final id = student['student_id'] ?? 'N/A';
                      return ListTile(
                        leading: CircleAvatar(child: Text(name[0])),
                        title: Text(name),
                        subtitle: Text('ID: $id'),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              )
            ],
          ),
        ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;

  const _Chip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, color: Colors.black54),
      ),
    );
  }
}

List<DropdownMenuItem<String>> get _classOptions => [
      'Nursery', 'LKG', 'UKG',
      'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
      'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
      'Class 11', 'Class 12'
    ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList();

List<DropdownMenuItem<String>> get _subjectOptions => const [
      DropdownMenuItem(value: 'mathematics', child: Text('Mathematics')),
      DropdownMenuItem(value: 'science', child: Text('Science')),
      DropdownMenuItem(value: 'english', child: Text('English')),
      DropdownMenuItem(value: 'hindi', child: Text('Hindi')),
      DropdownMenuItem(value: 'social-studies', child: Text('Social Studies')),
      DropdownMenuItem(value: 'computer-science', child: Text('Computer Science')),
      DropdownMenuItem(value: 'physics', child: Text('Physics')),
      DropdownMenuItem(value: 'chemistry', child: Text('Chemistry')),
      DropdownMenuItem(value: 'biology', child: Text('Biology')),
    ];



// Glass Container Widget
class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool drawRightBorder;
  final double borderRadius;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.drawRightBorder = false,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final radius = drawRightBorder
        ? BorderRadius.zero
        : BorderRadius.circular(borderRadius);

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: radius,
              border: Border(
                right: drawRightBorder
                    ? BorderSide(color: Colors.white.withValues(alpha: 0.2))
                    : BorderSide.none,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 24,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _EditExamDialog extends StatefulWidget {
  final Examination exam;
  final Function(int, Map<String, dynamic>) onUpdate;
  final bool isReadOnly;

  const _EditExamDialog({
      required this.exam, 
      required this.onUpdate,
      this.isReadOnly = false,
  });

  @override
  State<_EditExamDialog> createState() => _EditExamDialogState();
}

class _EditExamDialogState extends State<_EditExamDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _subjectController;
  late TextEditingController _durationController;
  late TextEditingController _marksController;
  late TextEditingController _descriptionController;

  late TextEditingController _locationController;
  late TextEditingController _sectionController; // Added
  
  String? _type;
  String? _class;
  // String? _section; // Removed
  DateTime? _date;
  TimeOfDay? _time;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final e = widget.exam;
    _titleController = TextEditingController(text: e.title);
    _subjectController = TextEditingController(text: e.subject);
    _durationController = TextEditingController(text: e.durationMinutes.toString());
    _marksController = TextEditingController(text: e.maxMarks.toString());
    _descriptionController = TextEditingController(text: e.description);
    _locationController = TextEditingController(text: e.location);
    _sectionController = TextEditingController(text: e.section); // Added
    
    _type = e.type;
    _class = e.grade; // e.g., 'class-1'
    // _section = e.section; // Removed
    _date = e.date;
    _time = e.time;
  }
  
  Future<void> _pickDate() async {
    if (widget.isReadOnly) return; // Disable picker if read-only
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (date != null) {
      setState(() => _date = date);
    }
  }

  Future<void> _pickTime() async {
     if (widget.isReadOnly) return; // Disable picker if read-only
    final time = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (time != null) {
      setState(() => _time = time);
    }
  }

  Future<void> _onSubmit() async {
    if (widget.isReadOnly) return;

    if (!_formKey.currentState!.validate()) return;
    if (_type == null || _class == null || _date == null || _time == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill all required fields')),
        );
        return;
    }

    setState(() => _isSubmitting = true);
    
    try {
      // Create date object
      final examDateTime = DateTime(
        _date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute
      );
      
      final data = {
        'Exam_Title': _titleController.text.trim(),
        'Exam_Type': _type,
        'Exam_Date': examDateTime.toIso8601String(),
        'Exam_Time': '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}:00',
        'Exam_Subject': _subjectController.text.trim(),
        'Exam_Class': _class,
        'Exam_Section': _sectionController.text.trim().isEmpty ? 'ALL' : _sectionController.text.trim(), // Use controller
        'Exam_Duration': int.parse(_durationController.text.trim()),
        'Exam_Marks': int.parse(_marksController.text.trim()),
        'Exam_Description': _descriptionController.text.trim(),
        'Exam_Location': _locationController.text.trim(),
        'Exam_Status': widget.exam.status,
      };

      await widget.onUpdate(widget.exam.id, data);
      
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop(true);
      }
    } catch (e) {
      if (mounted) {
         try {
           debugPrint('Update failed with error: $e'); // Log original error
           ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error updating: $e')),
          );
         } catch (err) {
           debugPrint('Error showing snackbar: $err');
         }
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: SizedBox(
        width: 600,
        height: 700, 
          child: SingleChildScrollView(
            child: _AddExamSection(
              title: widget.isReadOnly ? '👀 View Examination' : '✏️ Edit Examination',
              buttonLabel: widget.isReadOnly ? 'Close' : 'Update Examination',
              formKey: _formKey,
              titleController: _titleController,
              typeValue: _type,
              onTypeChanged: (v) => widget.isReadOnly ? null : setState(() => _type = v),
              dateValue: _date,
              onPickDate: _pickDate,
              timeValue: _time,
              onPickTime: _pickTime,
              classValue: _class,
              onClassChanged: (v) => widget.isReadOnly ? null : setState(() => _class = v),
              sectionController: _sectionController, // Updated
              // sectionValue: _section, // Removed
              // onSectionChanged: (v) => widget.isReadOnly ? null : setState(() => _section = v), // Removed
              subjectController: _subjectController,
              durationController: _durationController,
              marksController: _marksController,
              descriptionController: _descriptionController,
              locationController: _locationController,
              onSubmit: () async {
                  if (widget.isReadOnly) {
                      Navigator.of(context).pop();
                  } else {
                      await _onSubmit();
                  }
              },
              isSubmitting: _isSubmitting,
              isReadOnly: widget.isReadOnly,
            ),
          ),
      ),
    );
  }
}
