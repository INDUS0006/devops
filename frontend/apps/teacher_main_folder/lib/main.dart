import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:main_login/main.dart' as main_login;
import 'package:http/http.dart' as http;
import 'dart:convert';
// Navigation imports
import 'teacher-attendance.dart';
import 'teacher-exam.dart';
import 'teacher-grades.dart';
import 'teacher-profile.dart';
import 'teacher-studymaterial.dart' as study_material;
import 'teacher-timetable.dart' as timetable;
import 'Teacher_class_students.dart';
import 'Teacher_Communication.dart';
import 'Teacher_Results.dart';
import 'Teacher_Projects.dart';
import 'Teacher_Tasks.dart';
import 'teacher_homework.dart'; // Added this
import 'teacher_curriculum.dart';
import 'teacher_results_grades_hub.dart'; // Separate hub for results and grades
import 'services/api_service.dart' as api;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'services/fcm_service.dart';
import 'package:core/utils/capitalization_formatters.dart';
// Removed: import 'screens/stat_detail.dart';
// Definition for StatDetailScreen added below main file.

// --- MOCK DATA STRUCTURES ---
class DashboardData {
  final int totalStudents;
  final int totalClasses;
  final int upcomingExams;
  final int pendingAssignments;
  final int totalResults;
  // Metrics corresponding to the file list
  final int totalAttendanceRecords;
  final int totalStudyMaterials;
  final int totalGradesPending;
  final int totalCommunication;
  final int totalTimetableSlots;
  final int projectsCount;
  final int tasksCount;
  final int homeworkCount;
  final int curriculumCount;
  final int profileCompleteness; // New: Profile completeness percentage

  final String attendanceRate;
  final String avgGrade;
  final List<ClassData> classes;

  DashboardData({
    required this.totalStudents,
    required this.totalClasses,
    required this.upcomingExams,
    required this.pendingAssignments,
    required this.totalResults,
    required this.attendanceRate,
    required this.avgGrade,
    required this.classes,
    required this.totalAttendanceRecords,
    required this.totalStudyMaterials,
    required this.totalGradesPending,
    required this.totalCommunication,
    required this.totalTimetableSlots,
    required this.projectsCount,
    required this.tasksCount,
    required this.homeworkCount,
    required this.curriculumCount,
    this.profileCompleteness = 85, // Default 85% complete
  });
}

class ClassData {
  final String name;
  final int students;
  final List<String> subjects;

  ClassData({
    required this.name,
    required this.students,
    required this.subjects,
  });
}

class ChartData {
  final String day;
  final int present;
  final int absent;
  final int late;

  ChartData({
    required this.day,
    required this.present,
    required this.absent,
    required this.late,
  });
}

class SubjectData {
  final String subject;
  final int average;

  SubjectData({required this.subject, required this.average});
}

class ChatMessage {
  final String text;
  final String sender; // 'user', 'teacher', or 'system'
  final String time;
  final String? senderName; // Teacher name for individual chats
  final String? avatarEmoji;

  ChatMessage({
    required this.text,
    required this.sender,
    required this.time,
    this.senderName,
    this.avatarEmoji,
  });
}

class Teacher {
  final String id;
  final String name;
  final String subject;
  final String avatar;
  final bool isOnline;
  final String?
  className; // For students: their class, for teachers: assigned class
  final String? grade; // For students: their grade

  Teacher({
    required this.id,
    required this.name,
    required this.subject,
    required this.avatar,
    required this.isOnline,
    this.className,
    this.grade,
  });
}

class GroupChat {
  final String id;
  final String name;
  final String description;

  final List<Teacher> members;
  final String avatar;
  final int unreadCount;

  GroupChat({
    required this.id,
    required this.name,
    required this.description,
    required this.members,
    required this.avatar,
    required this.unreadCount,
  });
}

// --- API DATA IMPLEMENTATION ---
Future<DashboardData> fetchDashboardData() async {
  try {
    debugPrint('DASHBOARD: Fetching stats from teacher/dashboard-stats/');
    final response = await api.ApiService.authenticatedRequest('teacher/dashboard-stats/', method: 'GET');
    
    if (response.statusCode == 200) {
      final Map<String, dynamic> data = json.decode(response.body);
      
      // Parse classes
      List<ClassData> classesList = [];
      if (data['classes'] is List) {
        classesList = (data['classes'] as List).map((cls) {
          return ClassData(
            name: cls['name']?.toString() ?? 'Unknown Class',
            students: cls['students'] is int ? cls['students'] : int.tryParse(cls['students'].toString()) ?? 0,
            subjects: (cls['subjects'] is List) 
                ? (cls['subjects'] as List).map((s) => s.toString()).toList() 
                : [],
          );
        }).toList();
      }

      return DashboardData(
        totalStudents: data['totalStudents'] ?? 0,
        totalClasses: data['totalClasses'] ?? 0,
        upcomingExams: data['upcomingExams'] ?? 0,
        pendingAssignments: data['pendingAssignments'] ?? 0,
        totalResults: data['totalResults'] ?? 0,
        attendanceRate: data['attendanceRate']?.toString() ?? '0%',
        avgGrade: data['avgGrade']?.toString() ?? 'N/A',
        classes: classesList,
        totalAttendanceRecords: data['totalAttendanceRecords'] ?? 0,
        totalStudyMaterials: data['totalStudyMaterials'] ?? 0,
        totalGradesPending: data['totalGradesPending'] ?? 0,
        totalCommunication: data['totalCommunication'] ?? 0,
        totalTimetableSlots: data['totalTimetableSlots'] ?? 0,
        projectsCount: data['projectsCount'] ?? 0,
        tasksCount: data['tasksCount'] ?? 0,
        homeworkCount: data['homeworkCount'] ?? 0,
        curriculumCount: data['curriculumCount'] ?? 0,
      );
    } else {
      debugPrint('DASHBOARD: Failed to fetch stats: ${response.statusCode}');
      // Fallback or rethrow? Let's return zeros to avoid crash
      return _emptyDashboardData();
    }
  } catch (e, stack) {
    debugPrint('DASHBOARD ERROR: $e\n$stack');
    return _emptyDashboardData();
  }
}

DashboardData _emptyDashboardData() {
  return DashboardData(
    totalStudents: 0,
    totalClasses: 0,
    upcomingExams: 0,
    pendingAssignments: 0,
    totalResults: 0,
    attendanceRate: '0%',
    avgGrade: 'N/A',
    classes: [],
    totalAttendanceRecords: 0,
    totalStudyMaterials: 0,
    totalGradesPending: 0,
    totalCommunication: 0,
    totalTimetableSlots: 0,
    projectsCount: 0,
    tasksCount: 0,
    homeworkCount: 0,
    curriculumCount: 0,
  );
}

// --- MAIN WIDGET ---
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase init (optional): $e');
  }
  runApp(const TeacherDashboardApp());
}

class TeacherDashboardApp extends StatelessWidget {
  const TeacherDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Teacher Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        fontFamily: 'Segoe UI',
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardData> _dashboardData;
  DateTime _currentDate = DateTime.now();
  DateTime? _selectedCalendarDate; // Tapped date for details
  String _selectedAttendancePeriod =
      'Weekly'; // Separate for Attendance Performance
  String _selectedProgressPeriod =
      'Weekly'; // Separate for Class Progress Overview

  // Teacher profile (kept for potential use in dashboard)
  String? _currentTeacherUsername;
  String? _currentTeacherUserId;
  String? _schoolName;
  String? _schoolId;
  String? _logoUrl; // Added logo URL
  int _notificationUnreadCount = 0;
  String? _projectClassLookupMessage; // Shown in Create Project dialog when class+section exist
  String? _createProjectSelectedClass; // Selected class in Create Project dropdown (Nursery to 12)
  bool _createProjectLoading = false; // Loading state for Create Project button

  // Class teacher: calendar shows attendance only for assigned class
  bool _isClassTeacher = false;
  String? _classTeacherClass;
  String? _classTeacherSection;
  Set<String> _attendanceCalendarDates = {}; // 'yyyy-MM-dd' when attendance recorded for my class

  @override
  void initState() {
    super.initState();
    _loadCachedSchoolDetails();
    _dashboardData = fetchDashboardData();
    _loadTeacherProfile();
    _loadAttendanceCalendarDates();
    _initFcm();
    _loadNotificationCount();
  }

  Future<void> _loadNotificationCount() async {
    try {
      final data = await api.ApiService.getMyPushNotifications();
      if (mounted) setState(() => _notificationUnreadCount = data['unread_count'] as int? ?? 0);
    } catch (_) {}
  }

  void _openNotificationsPanel() async {
    await api.ApiService.markMyPushNotificationsRead();
    if (mounted) setState(() => _notificationUnreadCount = 0);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => _TeacherNotificationsPanel(
        onClose: () => Navigator.pop(ctx),
      ),
    );
  }

  Future<void> _initFcm() async {
    try {
      await FcmService.requestPermission();
      FcmService.setupHandlers();
      await FcmService.registerTokenIfNeeded();
    } catch (e) {
      debugPrint('FCM init: $e');
    }
  }

  Future<void> _loadTeacherProfile() async {
    try {
      final teacherProfile = await api.ApiService.fetchTeacherProfile();
      if (teacherProfile != null) {
        final user = teacherProfile['user'] as Map<String, dynamic>?;
        _currentTeacherUsername = user?['username'] as String?;
        _currentTeacherUserId = user?['user_id']?.toString();

        // Extract school_id and school_name from profile
        _schoolId =
            teacherProfile['school_id']?.toString() ??
            teacherProfile['department']?['school']?['school_id']?.toString();
        _schoolName = teacherProfile['school_name']?.toString();
        _logoUrl = teacherProfile['logo_url']?.toString();

        _isClassTeacher = teacherProfile['is_class_teacher'] == true;
        _classTeacherClass = teacherProfile['class_teacher_class']?.toString();
        _classTeacherSection = teacherProfile['class_teacher_section']?.toString();

        debugPrint('Teacher username loaded: $_currentTeacherUsername');
        debugPrint('Teacher user_id loaded: $_currentTeacherUserId');
        debugPrint('School ID loaded: $_schoolId');
        debugPrint('School Name loaded: $_schoolName');
        debugPrint('School Logo loaded: $_logoUrl');

        if (mounted) {
          setState(() {});
          _saveSchoolDetailsToCache(_schoolName, _logoUrl);
          _loadAttendanceCalendarDates();
        }

        // Fetch School Details (including Logo) in background for sync
        _loadSchoolDetails(); 

        if ((_schoolName == null || _schoolName!.isEmpty) && 
            (_schoolId != null && _schoolId!.isNotEmpty)) {
          // Fallback: try to load school name if still not available
          _loadSchoolName();
        }
      } else {
        debugPrint('Teacher profile is null');
      }
    } catch (e) {
      debugPrint('Failed to load teacher profile: $e');
    }
  }

  // New method to fetch school details including logo
  Future<void> _loadSchoolDetails() async {
    try {
      final headers = await api.ApiService.getAuthHeaders();
      final response = await http.get(
        Uri.parse('${api.ApiService.baseUrl}/teacher/school-details/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map) {
          setState(() {
            _schoolName = data['school_name']?.toString() ?? _schoolName;
            _logoUrl = data['logo_url']?.toString();
          });
          _saveSchoolDetailsToCache(_schoolName, _logoUrl);
          debugPrint('Loaded School Details - Name: $_schoolName, Logo: $_logoUrl');
        }
      } else {
        debugPrint('Failed to load school details: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error loading school details: $e');
    }
  }

  Future<void> _loadCachedSchoolDetails() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedName = prefs.getString('school_name');
      final cachedLogo = prefs.getString('logo_url');
      
      if (cachedName != null || cachedLogo != null) {
        if (mounted) {
          setState(() {
            if (cachedName != null) _schoolName = cachedName;
            if (cachedLogo != null) _logoUrl = cachedLogo;
          });
          debugPrint('Loaded Cached Details - Name: $_schoolName, Logo: $_logoUrl');
        }
      }
    } catch (e) {
      debugPrint('Error loading cached details: $e');
    }
  }

  Future<void> _saveSchoolDetailsToCache(String? name, String? logo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (name != null) await prefs.setString('school_name', name);
      if (logo != null) await prefs.setString('logo_url', logo);
    } catch (e) {
      debugPrint('Error saving to cache: $e');
    }
  }

  Future<void> _loadAttendanceCalendarDates() async {
    if (!mounted) return;
    try {
      final data = await api.ApiService.fetchAttendanceCalendarDates(
        _currentDate.year,
        _currentDate.month,
      );
      final list = data['dates'];
      final dates = list is List
          ? Set<String>.from(list.map((e) => e?.toString() ?? ''))
          : <String>{};
      if (mounted) {
        setState(() => _attendanceCalendarDates = dates);
      }
    } catch (e) {
      debugPrint('Failed to load attendance calendar dates: $e');
      if (mounted) setState(() => _attendanceCalendarDates = {});
    }
  }

  Future<void> _loadSchoolName() async {
    try {
      if (_schoolId == null || _schoolId!.isEmpty) return;

      final headers = await api.ApiService.getAuthHeaders();

      // Try super-admin endpoint to get school by school_id
      final response = await http
          .get(
            Uri.parse(
              'http://localhost:8000/api/super-admin/schools/$_schoolId/',
            ),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map) {
          setState(() {
            _schoolName = data['school_name']?.toString() ?? 'School';
            if (_logoUrl == null) {
               _logoUrl = data['logo_url']?.toString();
            }
          });
          return;
        }
      }

      // Fallback: try to extract from teacher profile if department.school is available
      try {
        final teacherProfile = await api.ApiService.fetchTeacherProfile();
        if (teacherProfile != null) {
          final department = teacherProfile['department'];
          if (department is Map) {
            final school = department['school'];
            if (school is Map && school['school_name'] != null) {
              setState(() {
                _schoolName = school['school_name']?.toString() ?? 'School';
              });
              return;
            }
          }
        }
      } catch (e) {
        debugPrint('Failed to extract school from profile: $e');
      }

      setState(() {
        _schoolName = 'School';
      });
    } catch (e) {
      debugPrint('Failed to load school name: $e');
      setState(() {
        _schoolName = 'School';
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  // Chat functionality has been moved to TeacherCommunicationScreen

  // --- Core Functions ---

  // Navigation function to handle routing to different screens
  void _navigateToScreen(String label) {
    switch (label.toLowerCase()) {
      case 'attendance':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AttendanceDashboard()),
        );
        break;
      case 'class-students':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const StudentDashboardScreen(),
          ),
        );
        break;
      case 'communication':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TeacherCommunicationScreen(
              onToggleTheme: () {},
              initialThemeMode: ThemeMode.light,
            ),
          ),
        );
        break;
      case 'exams':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const TeacherDashboard(),
          ),
        );
        break;
      case 'grades':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const TeacherResultsGradesHub(initialTabIndex: 1),
          ),
        );
        break;
      case 'profile':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const TeacherProfilePage()),
        );
        break;
      case 'results & grades':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const TeacherResultsGradesHub(initialTabIndex: 0),
          ),
        );
        break;
      case 'study materials':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const study_material.DashboardScreen(),
          ),
        );
        break;
      case 'time-table':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const timetable.TeacherTimetableScreen(),
          ),
        );
        break;
      case 'projects':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TeacherProjectsScreen(),
          ),
        );
        break;
      case 'tasks':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TeacherTasksScreen(),
          ),
        );
        break;
      case 'homework': // Added this
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const HomeworkDashboardScreen(),
          ),
        );
        break;
      case 'curriculum':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TeacherCurriculumPage(),
          ),
        );
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Navigation to $label not implemented')),
        );
    }
  }

  // Get attendance data based on selected period
  Map<String, String> _getAttendanceData(String period) {
    // Return empty indicators instead of hardcoded mock data
    return {'attendance': '0%', 'grade': 'N/A'};
  }

  // Get progress chart data based on selected period
  List<SubjectData> _getProgressChartData(String period) {
    // Return empty list instead of hardcoded mock subjects
    return [];
  }

  // This is a complex mock function based on the JS logic.
  Map<String, dynamic> _generateAttendanceData(DateTime date) {
    final day = date.weekday;
    final isWeekend = day == DateTime.saturday || day == DateTime.sunday;

    if (isWeekend) {
      return {
        'present': 0,
        'absent': 0,
        'late': 0,
        'total': 0,
        'attendanceRate': 0,
        'classes': [],
      };
    }

    // Generate data based on real classes instead of hardcoded ones
    final classes = _schoolId != null ? [] : []; // Placeholder for real class derivation logic if needed
    
    // Fallback to empty if no classes available
    if (classes.isEmpty) {
      return {
        'present': 0,
        'absent': 0,
        'late': 0,
        'total': 0,
        'attendanceRate': 0,
        'classes': [],
      };
    }

    return {
      'present': 0,
      'absent': 0,
      'late': 0,
      'total': 0,
      'attendanceRate': 0,
      'classes': [],
    };
  }

  // --- UI Builders ---

  String _safeNumber(Object? v) {
    try {
      if (v == null) return '0';
      return v.toString();
    } catch (e) {
      return '0';
    }
  }

  Widget _buildStatCard(
    String icon,
    String number,
    String label, {
    VoidCallback? onTap,
    bool showCreateButton = false,
    VoidCallback? onCreateTap,
    bool showNumber = true,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top Bar
          Container(
            height: 4,
            decoration: const BoxDecoration(
              color: Color(0xFF667eea),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                InkWell(
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(15),
                    bottomRight: Radius.circular(15),
                  ),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(icon, style: const TextStyle(fontSize: 24)),
                            const SizedBox(height: 4),
                            if (showNumber)
                              Text(
                                number,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF333333),
                                ),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            if (showNumber) const SizedBox(height: 2),
                            Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Create button overlay
                if (showCreateButton && onCreateTap != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onCreateTap,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF667eea).withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassCard(ClassData classItem) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: const BoxDecoration(
              color: Color(0xFF667eea),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  classItem.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _buildClassStat(
                        classItem.students.toString(),
                        'Students',
                        const Color(0xFF667eea),
                      ),
                    ),
                    Expanded(
                      child: _buildClassStat(
                        classItem.subjects.length.toString(),
                        'Subjects',
                        const Color(0xFF667eea),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: classItem.subjects
                      .map((subject) => _buildSubjectTag(subject))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassStat(String number, String label, Color color) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          number,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: Color(0xFF666666)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildSubjectTag(String subject) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        subject,
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  // Class options for Create Project / Edit Project: Nursery to Class 12
  static const List<String> _kCreateProjectClassOptions = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6',
    'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12',
  ];

  // Create Project Dialog
  void _showCreateProjectDialog() async {
    setState(() {
      _projectClassLookupMessage = null;
      _createProjectSelectedClass = null;
    });
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController classController = TextEditingController();
    final TextEditingController sectionController = TextEditingController();
    final TextEditingController submissionDateController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void lookupClass() async {
              final c = classController.text.trim();
              final s = sectionController.text.trim();
              if (c.isEmpty || s.isEmpty) {
                setState(() => _projectClassLookupMessage = null);
                return;
              }
              await Future.delayed(const Duration(milliseconds: 400));
              if (!dialogContext.mounted) return;
              try {
                final r = await api.ApiService.authenticatedRequest(
                  'teacher/classes/?name=${Uri.encodeComponent(c)}&section=${Uri.encodeComponent(s)}',
                  method: 'GET',
                );
                if (!dialogContext.mounted) return;
                if (r.statusCode == 200) {
                  final list = json.decode(r.body);
                  if (list is List && list.isNotEmpty) {
                    final first = list[0] as Map<String, dynamic>;
                    final name = first['name']?.toString() ?? c;
                    final sec = first['section']?.toString() ?? s;
                    final students = first['students'] ?? 0;
                    setState(() => _projectClassLookupMessage = '✓ $name - $sec found ($students students)');
                  } else {
                    setState(() => _projectClassLookupMessage = 'No class found for $c - $s');
                  }
                } else {
                  setState(() => _projectClassLookupMessage = 'No class found for $c - $s');
                }
              } catch (_) {
                if (dialogContext.mounted) setState(() => _projectClassLookupMessage = null);
              }
            }
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.folder, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Create New Project',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: 'Project Title',
                        hintText: 'Enter project title',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.title),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'Enter project description',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.description),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _createProjectSelectedClass,
                            decoration: InputDecoration(
                              labelText: 'Class',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              prefixIcon: const Icon(Icons.class_),
                            ),
                            hint: const Text('Select class'),
                            items: _kCreateProjectClassOptions
                                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (v) {
                              setState(() => _createProjectSelectedClass = v);
                              classController.text = v ?? '';
                              lookupClass();
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextField(
                            controller: sectionController,
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [FirstLetterUpperCaseFormatter()],
                            decoration: InputDecoration(
                              labelText: 'Section',
                              hintText: 'e.g., A, B, C',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              prefixIcon: const Icon(Icons.group),
                            ),
                            onChanged: (_) { setState(() {}); lookupClass(); },
                          ),
                        ),
                      ],
                    ),
                    if (_projectClassLookupMessage != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _projectClassLookupMessage!.startsWith('✓') ? const Color(0xFFE8F5E9) : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(_projectClassLookupMessage!.startsWith('✓') ? Icons.check_circle : Icons.info_outline, size: 18, color: _projectClassLookupMessage!.startsWith('✓') ? Colors.green.shade700 : Colors.orange.shade700),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_projectClassLookupMessage!, style: TextStyle(fontSize: 12, color: _projectClassLookupMessage!.startsWith('✓') ? Colors.green.shade800 : Colors.orange.shade800))),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: submissionDateController,
                  decoration: InputDecoration(
                    labelText: 'Submission Date',
                    hintText: 'Select submission date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: const Icon(Icons.calendar_today),
                  ),
                  readOnly: true,
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      submissionDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _createProjectLoading
                  ? null
                  : () async {
                      if (titleController.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a project title'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      setState(() => _createProjectLoading = true);
                      try {
                        int? classId;
                        final String className = classController.text.trim();
                        final String sectionName = sectionController.text.trim();
                        if (className.isNotEmpty && sectionName.isNotEmpty) {
                          try {
                            final classResponse = await api.ApiService.authenticatedRequest(
                              'teacher/classes/?name=${Uri.encodeComponent(className)}&section=${Uri.encodeComponent(sectionName)}',
                              method: 'GET',
                            );
                            if (classResponse.statusCode == 200) {
                              final classList = json.decode(classResponse.body);
                              if (classList is List && classList.isNotEmpty) {
                                classId = classList[0]['id'];
                              }
                            }
                          } catch (e) {
                            debugPrint('Error finding class: $e');
                          }
                        }

                        final Map<String, dynamic> projectData = {
                          'title': titleController.text,
                          'description': descriptionController.text,
                          'subject': className.isNotEmpty ? '$className $sectionName'.trim() : 'General',
                          'due_date': submissionDateController.text.isNotEmpty
                              ? '${submissionDateController.text}T23:59:59Z'
                              : DateTime.now().add(const Duration(days: 7)).toIso8601String(),
                          'target_class': className,
                          'target_section': sectionName,
                        };
                        if (classId != null) projectData['class_id'] = classId;

                        final response = await api.ApiService.authenticatedRequest(
                          'teacher/projects/',
                          method: 'POST',
                          body: projectData,
                        );

                        if (response.statusCode == 201 || response.statusCode == 200) {
                          if (context.mounted) {
                            final title = titleController.text;
                            Navigator.of(context).pop();
                            setState(() {
                              _createProjectLoading = false;
                              _dashboardData = fetchDashboardData();
                            });
                            if (context.mounted) {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Success'),
                                  content: Text('Project "$title" created successfully!'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('OK'),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }
                        } else {
                          if (context.mounted) {
                            setState(() => _createProjectLoading = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Failed to create project: ${response.body}'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        debugPrint('Exception creating project: $e');
                        if (context.mounted) {
                          setState(() => _createProjectLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Error creating project: $e'),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667eea),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _createProjectLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create'),
            ),
          ],
        );
          },
        );
      },
    );
  }


  // Create Task Dialog
  void _showCreateTaskDialog() {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController classController = TextEditingController();
    final TextEditingController sectionController = TextEditingController();
    final TextEditingController submissionDateController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.task_alt, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Text(
                'Create New Task',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleController,
                  decoration: InputDecoration(
                    labelText: 'Task Title',
                    hintText: 'Enter task title',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: const Icon(Icons.title),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    hintText: 'Enter task description',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: const Icon(Icons.description),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: classController,
                        decoration: InputDecoration(
                          labelText: 'Class',
                          hintText: 'e.g., Class 10A',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          prefixIcon: const Icon(Icons.class_),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: sectionController,
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [FirstLetterUpperCaseFormatter()],
                        decoration: InputDecoration(
                          labelText: 'Section',
                          hintText: 'e.g., A, B, C',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          prefixIcon: const Icon(Icons.group),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: submissionDateController,
                  decoration: InputDecoration(
                    labelText: 'Submission Date',
                    hintText: 'Select submission date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: const Icon(Icons.calendar_today),
                  ),
                  readOnly: true,
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      submissionDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (titleController.text.isNotEmpty) {
                  try {
                    // Get or create class first
                    int? classId;
                    if (classController.text.isNotEmpty && sectionController.text.isNotEmpty) {
                      try {
                        // Try to find existing class
                        final classResponse = await api.ApiService.authenticatedRequest(
                          'teacher/classes/?name=${classController.text}&section=${sectionController.text}',
                          method: 'GET',
                        );
                        
                        if (classResponse.statusCode == 200) {
                          final classList = json.decode(classResponse.body);
                          if (classList is List && classList.isNotEmpty) {
                            classId = classList[0]['id'];
                          }
                        }
                      } catch (e) {
                        debugPrint('Error finding class: $e');
                      }
                    }

                    // Prepare task data matching backend expectations
                    final Map<String, dynamic> taskData = {
                      'title': titleController.text,
                      'description': descriptionController.text,
                      'subject': classController.text.isNotEmpty 
                          ? '${classController.text} ${sectionController.text}'.trim() 
                          : 'General',
                      'category': 'homework',
                      'priority': 'medium',
                      'due_date': submissionDateController.text.isNotEmpty 
                          ? submissionDateController.text
                          : DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 7))),
                    };

                    // Add class_obj if we found one
                    if (classId != null) {
                      taskData['class_obj'] = classId;
                    }

                    debugPrint('Creating task with data: $taskData');

                    // Make API call to create task
                    final response = await api.ApiService.authenticatedRequest(
                      'teacher/tasks/',
                      method: 'POST',
                      body: taskData,
                    );

                    debugPrint('Task creation response: ${response.statusCode} - ${response.body}');

                    if (response.statusCode == 201 || response.statusCode == 200) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Task "${titleController.text}" created successfully!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        Navigator.of(context).pop();
                        // Refresh dashboard data
                        setState(() {
                          _dashboardData = fetchDashboardData();
                        });
                      }
                    } else {
                      if (context.mounted) {
                        final errorBody = response.body;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to create task: $errorBody'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  } catch (e) {
                    debugPrint('Exception creating task: $e');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error creating task: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a task title'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667eea),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }


  Future<void> _showAttendanceModal(DateTime date) async {
    final dateString = DateFormat('EEEE, MMMM d, yyyy').format(date);
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final hasAttendance = _isClassTeacher && _attendanceCalendarDates.contains(dateKey);

    if (!_isClassTeacher) {
      showDialog(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('Attendance details'),
          content: const Text(
            'Only class teachers can view attendance details here. '
            'You are not assigned as class teacher.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    if (!hasAttendance) {
      showDialog(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text(DateFormat('MMM d, yyyy').format(date)),
          content: const Text(
            'No attendance recorded for your class on this date.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    // Fetch real attendance summary for class teacher's class on this date
    final summary = await api.ApiService.fetchAttendanceSummary(dateKey);
    final present = (summary['present'] is int) ? summary['present'] as int : (int.tryParse(summary['present']?.toString() ?? '0') ?? 0);
    final absent = (summary['absent'] is int) ? summary['absent'] as int : (int.tryParse(summary['absent']?.toString() ?? '0') ?? 0);
    final late = (summary['late'] is int) ? summary['late'] as int : (int.tryParse(summary['late']?.toString() ?? '0') ?? 0);
    final total = (summary['total'] is int) ? summary['total'] as int : (int.tryParse(summary['total']?.toString() ?? '0') ?? 0);
    final rate = (summary['attendance_rate'] is num) ? (summary['attendance_rate'] as num).round() : (int.tryParse(summary['attendance_rate']?.toString() ?? '0') ?? 0);

    final data = {
      'present': present,
      'absent': absent,
      'late': late,
      'total': total,
      'attendanceRate': rate,
      'classes': <Map<String, dynamic>>[],
    };
    final attendanceRate = rate;
    final classesList = (data['classes'] is List)
        ? List<Map<String, dynamic>>.from(
            (data['classes'] as List).map((e) => e is Map ? Map<String, dynamic>.from(e as Map) : <String, dynamic>{}),
          )
        : <Map<String, dynamic>>[];

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        final screenH = MediaQuery.of(dialogContext).size.height;
        final dialogH = (screenH * 0.82).clamp(400.0, 560.0);
        const dialogW = 420.0;
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: SizedBox(
            width: dialogW,
            height: dialogH,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    ),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          dateString,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_classTeacherClass != null && _classTeacherSection != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Attendance recorded for $_classTeacherClass - $_classTeacherSection',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        if (summary['marked_by_teacher_name'] != null &&
                            summary['marked_by_teacher_name'].toString().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                Icon(Icons.person_outline, size: 18, color: Colors.grey.shade700),
                                const SizedBox(width: 6),
                                Text(
                                  'Marked by: ${summary['marked_by_teacher_name']}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        _buildAttendanceSummaryGrid(data),
                        const SizedBox(height: 20),
                        _buildAttendanceRateCircle(attendanceRate),
                        const SizedBox(height: 20),
                        const Text(
                          'Class-wise breakdown',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF333333),
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (classesList.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.check_circle_rounded, size: 40, color: Colors.green.shade600),
                                const SizedBox(height: 8),
                                Text(
                                  'Attendance was recorded for your class on this date.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          )
                        else
                          ...classesList.map((cls) => _buildClassAttendanceItem(cls)),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Close'),
                        ),
                      ],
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

  Widget _buildAttendanceSummaryGrid(Map<String, dynamic> data) {
    // FIX: Safely retrieve and cast integers, providing a default of 0 if null.
    final present = (data['present'] as int?) ?? 0;
    final absent = (data['absent'] as int?) ?? 0;
    final late = (data['late'] as int?) ?? 0;
    final total = (data['total'] as int?) ?? 0;

    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 2,
      childAspectRatio: 1.1,
      mainAxisSpacing: 15,
      crossAxisSpacing: 15,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildSummaryCard(
          present,
          'Present',
          '✅',
          const Color(0xFF28a745),
          const Color(0xFFd4edda),
        ),
        _buildSummaryCard(
          absent,
          'Absent',
          '❌',
          const Color(0xFFdc3545),
          const Color(0xFFf8d7da),
        ),
        _buildSummaryCard(
          late,
          'Late',
          '⏰',
          const Color(0xFFffc107),
          const Color(0xFFfff3cd),
        ),
        _buildSummaryCard(
          total,
          'Total',
          '👥',
          const Color(0xFF667eea),
          const Color(0xFFe3f2fd),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    int number,
    String label,
    String icon,
    Color borderColor,
    Color backgroundColor,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: borderColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(icon, style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 4),
                Text(
                  number.toString(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceRateCircle(int rate) {
    return Center(
      child: Container(
        width: 140,
        height: 140,
        decoration: BoxDecoration(
          color: const Color(0xFFf0f4ff),
          border: Border.all(color: const Color(0xFF667eea), width: 3),
          borderRadius: BorderRadius.circular(6),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF667eea).withValues(alpha: 0.2),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$rate%',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: Color(0xFF667eea),
              ),
            ),
            const Text(
              'Attendance Rate',
              style: TextStyle(fontSize: 12, color: Color(0xFF666666)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClassAttendanceItem(Map<String, dynamic> cls) {
    final name = cls['name']?.toString() ?? 'Class';
    String subject = cls['subject']?.toString() ?? '—';
    if (subject == '—' && cls['subjects'] is List) {
      final subList = cls['subjects'] as List;
      subject = subList.isEmpty ? '—' : subList.map((e) => e.toString()).join(', ');
    }
    final present = cls['present']?.toString() ?? '0';
    final absent = cls['absent']?.toString() ?? '0';
    final late = cls['late']?.toString() ?? '0';
    final rate = cls['rate']?.toString() ?? '0';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFf8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          left: BorderSide(color: Color(0xFF667eea), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          Text(
            subject,
            style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 10,
            children: [
              _buildStatDetail('Present', present, const Color(0xFF28a745)),
              _buildStatDetail('Absent', absent, const Color(0xFFdc3545)),
              _buildStatDetail('Late', late, const Color(0xFFffc107)),
              _buildStatDetail('Rate', '$rate%', const Color(0xFF667eea)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatDetail(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
        ),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }

  // --- Chart CustomPainter Widgets ---

  Widget _buildTimePeriodButton(String period, String sectionType) {
    final isSelected = sectionType == 'attendance'
        ? _selectedAttendancePeriod == period
        : _selectedProgressPeriod == period;

    return GestureDetector(
      onTap: () {
        setState(() {
          if (sectionType == 'attendance') {
            _selectedAttendancePeriod = period;
          } else {
            _selectedProgressPeriod = period;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF667eea) : Colors.white,
          border: Border.all(color: const Color(0xFF667eea), width: 1.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          period,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF667eea),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  // Removed: Chat UI methods moved to TeacherCommunicationScreen

  // --- Main Layout Build ---

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 900;
    final isTablet = MediaQuery.of(context).size.width > 600;
    final statCardCount = isTablet ? 3 : 2;
    final horizontalPadding = isDesktop ? 20.0 : 10.0;

    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) {
        if (didPop) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(100.0),
          child: _buildHeader(),
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 20,
              ),
              child: FutureBuilder<DashboardData>(
                future: _dashboardData,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildLoadingIndicator();
                  } else if (snapshot.hasError) {
                    return _buildErrorWidget(snapshot.error.toString());
                  } else if (snapshot.hasData) {
                    final data = snapshot.data!;
                    
                    // Pre-calculate stats list for GridView
                    final dyn = data as dynamic;
                    List<Map<String, String>> stats;
                    try {
                      stats = [
                        {'icon': '👤', 'number': '', 'label': 'Profile'},
                        {'icon': '✅', 'number': _safeNumber(dyn.totalAttendanceRecords), 'label': 'Attendance'},
                        {'icon': '👨‍🎓', 'number': _safeNumber(dyn.totalStudents), 'label': 'Class-students'},
                        {'icon': '💬', 'number': _safeNumber(dyn.totalCommunication), 'label': 'communication'},
                        {'icon': '📅', 'number': _safeNumber(dyn.upcomingExams), 'label': 'exam'},
                        {'icon': '📊', 'number': _safeNumber(dyn.totalGradesPending), 'label': 'grades'},
                        {'icon': '📈', 'number': _safeNumber(dyn.totalResults), 'label': 'results'},
                        {'icon': '⏰', 'number': _safeNumber(dyn.totalTimetableSlots), 'label': 'time-table'},
                        {'icon': '🔮', 'number': _safeNumber(dyn.projectsCount), 'label': 'projects'},
                        {'icon': '📖', 'number': _safeNumber(dyn.totalStudyMaterials), 'label': 'study materials'},
                        {'icon': '✅', 'number': _safeNumber(dyn.tasksCount), 'label': 'tasks'},
                        {'icon': '📚', 'number': _safeNumber(dyn.homeworkCount), 'label': 'homework'},
                      ];
                    } catch (e) {
                      stats = [];
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Calendar Section (At the Top)
                        _buildCalendarSection(context),
                        const SizedBox(height: 40),

                        // Stats Grid (Responsive)
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: isDesktop ? 5 : statCardCount,
                                crossAxisSpacing: 20,
                                mainAxisSpacing: 20,
                                childAspectRatio: 1.2,
                              ),
                          itemCount: 11,
                          itemBuilder: (context, index) {
                            List<Map<String, String>> stats;
                            try {
                              final dyn = data as dynamic;
                              stats = [
                                {'icon': '👤', 'number': '', 'label': 'Profile'},
                                {'icon': '✅', 'number': _safeNumber(dyn.totalAttendanceRecords), 'label': 'Attendance'},
                                {'icon': '👨‍🎓', 'number': _safeNumber(dyn.totalStudents), 'label': 'Class-students'},
                                {'icon': '💬', 'number': _safeNumber(dyn.totalCommunication), 'label': 'communication'},
                                {'icon': '📅', 'number': _safeNumber(dyn.upcomingExams), 'label': 'Exams'},
                                {'icon': '📈', 'number': _safeNumber(dyn.totalResults), 'label': 'Results & Grades'},
                                {'icon': '📖', 'number': _safeNumber(dyn.totalStudyMaterials), 'label': 'study materials'},
                                {'icon': '⏰', 'number': _safeNumber(dyn.totalTimetableSlots), 'label': 'time-table'},
                                {'icon': '🔮', 'number': _safeNumber(dyn.projectsCount), 'label': 'projects'},
                                {'icon': '✅', 'number': _safeNumber(dyn.tasksCount), 'label': 'tasks'},
                                {'icon': '📚', 'number': _safeNumber(dyn.homeworkCount), 'label': 'homework'},
                              ];
                            } catch (e) {
                              stats = List.generate(11, (i) => {'icon': 'ℹ️', 'number': '0', 'label': 'N/A'});
                            }
                            final label = stats[index]['label']!;
                            final isProfileCard = label.toLowerCase() == 'profile';
                            return _buildStatCard(
                              stats[index]['icon']!,
                              stats[index]['number']!,
                              stats[index]['label']!,
                              onTap: () => _navigateToScreen(stats[index]['label']!),
                              showCreateButton: false,
                              onCreateTap: null,
                              showNumber: !isProfileCard,
                            );
                          },
                        ),
                        const SizedBox(height: 40),

                        // Sidebar only (My Classes section removed)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            if (isDesktop) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Spacer(),
                                  Expanded(
                                    flex: 1,
                                    child: _buildSidebarSection(),
                                  ),
                                ],
                              );
                            } else {
                              return _buildSidebarSection();
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                      ],
                    );
                  }
                  return Container();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Sub-Section Builders ---

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF667eea), Color(0xFF764ba2), Color(0xFFf093fb)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 20,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.only(top: 20, bottom: 12, left: 24, right: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Logo and School Name
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final double side = (constraints.maxHeight * 0.9).clamp(
                      60.0,
                      120.0,
                    );
                    return Container(
                      decoration: BoxDecoration(
                        // border: Border.all(color: const Color(0xFFFFD700), width: 1.5), // Removed border
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26, 
                            blurRadius: 4, 
                            offset: Offset(0, 2)
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _logoUrl != null && _logoUrl!.isNotEmpty
                            ? Image.network(
                                _logoUrl!,
                                fit: BoxFit.cover,
                                width: side,
                                height: side,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[200],
                                    child: Icon(
                                      Icons.school,
                                      size: side * 0.5,
                                      color: Colors.grey[600],
                                    ),
                                  );
                                },
                              )
                            : Container(
                                color: Colors.grey[200],
                                child: Icon(
                                  Icons.school,
                                  size: side * 0.5,
                                  color: Colors.grey[600],
                                ),
                              ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 16),
                Flexible(
                  child: Text(
                    _schoolName ?? 'School Name',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                      shadows: [
                        Shadow(
                          color: Colors.black26,
                          offset: Offset(0, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
          
          // User Info and Logout
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Notification icon (last right before avatar)
              IconButton(
                onPressed: _openNotificationsPanel,
                icon: Badge(
                  isLabelVisible: _notificationUnreadCount > 0,
                  label: Text('$_notificationUnreadCount'),
                  child: const Icon(Icons.notifications_none, color: Colors.white, size: 26),
                ),
              ),
              const SizedBox(width: 20),
              
              // Logout Button
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (BuildContext dialogContext) {
                        return AlertDialog(
                          title: const Text('Logout'),
                          content: const Text(
                            'Are you sure you want to logout?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(dialogContext).pop(),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () async {
                                // Clear cache
                                try {
                                  final prefs = await SharedPreferences.getInstance();
                                  await prefs.remove('school_name');
                                  await prefs.remove('logo_url');
                                } catch (e) {
                                  debugPrint('Error clearing cache: $e');
                                }

                                if (dialogContext.mounted) {
                                  Navigator.of(dialogContext).pop();
                                }
                                
                                if (context.mounted) {
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const main_login.LoginScreen(),
                                    ),
                                    (route) => false,
                                  );
                                }
                              },
                              child: const Text(
                                'Logout',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF8A80), Color(0xFFF48FB1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.logout, color: Colors.white, size: 22),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTitle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Teacher Dashboard',
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            foreground: Paint()
              ..shader = const LinearGradient(
                colors: [Color(0xFF667eea), Color(0xFF764ba2)],
              ).createShader(const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0)),
          ),
        ),
        const Text(
          'Academic management and student progress',
          style: TextStyle(fontSize: 16, color: Color(0xFF666666)),
        ),
      ],
    );
  }

  Widget _buildLoadingIndicator() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(50.0),
        child: Column(
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
            ),
            SizedBox(height: 20),
            Text(
              'Loading dashboard data...',
              style: TextStyle(color: Color(0xFF666666)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorWidget(String error) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFff6b6b), Color(0xFFee5a52)],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Error: $error',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarSection(BuildContext context) {
    final now = DateTime.now();
    final daysInMonth = DateTime(_currentDate.year, _currentDate.month + 1, 0).day;
    final firstDayOfMonth = DateTime(_currentDate.year, _currentDate.month, 1);
    final weekdayOfFirstDay = firstDayOfMonth.weekday % 7; // 0=Sun, 1=Mon...

    const colorAttendanceRecorded = Color(0xFF28a745); // Green: attendance recorded for my class
    const colorToday = Color(0xFF667eea);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: title + month + nav
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colorToday.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_month_rounded, size: 20, color: colorToday),
                    const SizedBox(width: 8),
                    Text(
                      DateFormat('MMMM yyyy').format(_currentDate),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2D3142),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCalendarNavButton(Icons.chevron_left, () {
                    setState(() => _currentDate = DateTime(_currentDate.year, _currentDate.month - 1));
                    _loadAttendanceCalendarDates();
                  }),
                  const SizedBox(width: 8),
                  _buildCalendarNavButton(Icons.chevron_right, () {
                    setState(() => _currentDate = DateTime(_currentDate.year, _currentDate.month + 1));
                    _loadAttendanceCalendarDates();
                  }),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Weekday labels (short)
          Row(
            children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                .map((d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          // Calendar grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.0,
            ),
            itemCount: daysInMonth + weekdayOfFirstDay,
            itemBuilder: (context, index) {
              if (index < weekdayOfFirstDay) return const SizedBox.shrink();
              final day = index - weekdayOfFirstDay + 1;
              final date = DateTime(_currentDate.year, _currentDate.month, day);
              final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
              final isSelected = _selectedCalendarDate != null &&
                  _selectedCalendarDate!.year == date.year &&
                  _selectedCalendarDate!.month == date.month &&
                  _selectedCalendarDate!.day == date.day;

              final dateKey = DateFormat('yyyy-MM-dd').format(date);
              final hasData = _isClassTeacher &&
                  _attendanceCalendarDates.contains(dateKey);

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedCalendarDate = date);
                    _showAttendanceModal(date);
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: isToday
                          ? colorToday
                          : (isSelected
                              ? colorToday.withValues(alpha: 0.15)
                              : (hasData ? colorAttendanceRecorded.withValues(alpha: 0.2) : Colors.grey.shade50)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? colorToday
                            : (isToday ? colorToday : (hasData ? colorAttendanceRecorded : Colors.grey.shade200)),
                        width: isSelected || isToday ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '$day',
                        style: TextStyle(
                          fontWeight: isToday || isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 14,
                          color: isToday ? Colors.white : (hasData ? colorAttendanceRecorded : Colors.grey.shade700),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          // Day details strip: show selected date summary or hint
          Builder(
            builder: (context) {
              if (!_isClassTeacher) {
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 20, color: Colors.grey.shade600),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Attendance calendar is for your assigned class. You are not assigned as class teacher.',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                );
              }
              if (_selectedCalendarDate == null) {
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.touch_app_rounded, size: 20, color: Colors.grey.shade600),
                      const SizedBox(width: 8),
                      Text(
                        'Tap a date to see attendance details',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }
              final d = _selectedCalendarDate!;
              final dateKey = DateFormat('yyyy-MM-dd').format(d);
              final hasAttendance = _attendanceCalendarDates.contains(dateKey);
              return InkWell(
                onTap: () => _showAttendanceModal(d),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: colorToday.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorToday.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, color: colorToday, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              DateFormat('EEEE, MMM d').format(d),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: Color(0xFF2D3142),
                              ),
                            ),
                            Text(
                              hasAttendance
                                  ? 'Tap for full details'
                                  : 'No attendance recorded for your class on this date.',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: colorToday),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarNavButton(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
           color: Colors.white,
           borderRadius: BorderRadius.circular(8),
           boxShadow: [
             BoxShadow(
               color: Colors.black.withOpacity(0.05),
               blurRadius: 4,
               offset: const Offset(0, 2),
             ),
           ],
        ),
        child: Icon(icon, size: 18, color: Colors.grey.shade700),
      ),
    );
  }

  Widget _buildMainSection(DashboardData data, int classesGridCount) {
    return Card(
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: const Text(
                '📚 My Classes',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
            const Divider(height: 30),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: classesGridCount,
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: 1.2,
              ),
              itemCount: data.classes.length,
              itemBuilder: (context, index) =>
                  _buildClassCard(data.classes[index]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebarSection() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [],
    );
  }

  Widget _buildActionButton(
    String label,
    IconData icon, {
    VoidCallback? onPressed,
  }) {
    return ElevatedButton(
      onPressed:
          onPressed ??
          () {
            if (label.contains('Profile')) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const TeacherProfilePage()),
              );
            } else if (label.contains('Exam')) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TeacherDashboard(),
                ),
              );
            } else if (label.contains('Grades')) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const GradesDashboard(),
                ),
              );
            } else if (label.contains('Results')) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EnterResultsScreen(),
                ),
              );
            } else if (label.contains('Timetable')) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const timetable.TeacherTimetableScreen(),
                ),
              );
            } else if (label.contains('Communication')) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => TeacherCommunicationScreen(
                    onToggleTheme: () {},
                    initialThemeMode: ThemeMode.light,
                  ),
                ),
              );
            }
          },
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.all(15),
        backgroundColor: const Color(0xFF667eea),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                shadows: [
                  Shadow(
                    color: Colors.black26,
                    offset: Offset(0, 1),
                    blurRadius: 1,
                  ),
                ],
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingItem(String title, String details) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        color: const Color(0xFFffffff),
        borderRadius: BorderRadius.circular(12),
        border: const Border(
          left: BorderSide(color: Color(0xFF667eea), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
            softWrap: true,
            overflow: TextOverflow.visible,
            maxLines: 2,
          ),
          const SizedBox(height: 6),
          Text(
            details,
            style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
            softWrap: true,
            overflow: TextOverflow.visible,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceStat(String value, String label, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Removed: Chat methods moved to TeacherCommunicationScreen
}

// Notifications panel (push notifications from management)
class _TeacherNotificationsPanel extends StatefulWidget {
  final VoidCallback onClose;

  const _TeacherNotificationsPanel({required this.onClose});

  @override
  State<_TeacherNotificationsPanel> createState() => _TeacherNotificationsPanelState();
}

class _TeacherNotificationsPanelState extends State<_TeacherNotificationsPanel> {
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await api.ApiService.getMyPushNotifications();
    if (mounted) {
      setState(() {
        final raw = data['notifications'];
        _notifications = raw is List
            ? List<Map<String, dynamic>>.from(
                raw.map((e) => e is Map ? Map<String, dynamic>.from(e as Map) : <String, dynamic>{}),
              )
            : [];
        _loading = false;
      });
    }
  }

  static String _formatTime(dynamic value) {
    if (value == null) return '—';
    if (value is String) {
      try {
        final d = DateTime.tryParse(value);
        if (d != null) {
          final now = DateTime.now();
          final diff = now.difference(d);
          if (diff.inDays > 0) return '${diff.inDays}d ago';
          if (diff.inHours > 0) return '${diff.inHours}h ago';
          if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
          return 'Just now';
        }
      } catch (_) {}
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    const fixedHeight = 420.0;
    final maxH = MediaQuery.of(context).size.height * 0.85;
    final height = fixedHeight > maxH ? maxH : fixedHeight;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          constraints: BoxConstraints(maxWidth: 400, maxHeight: height),
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(color: Colors.black26, blurRadius: 12, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Notifications', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    IconButton(onPressed: widget.onClose, icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: _loading
                    ? const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
                    : _notifications.isEmpty
                        ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No notifications yet')))
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: _notifications.length,
                            itemBuilder: (context, index) {
                              final n = _notifications[index];
                              final title = n['title'] as String? ?? '—';
                              final body = n['body'] as String? ?? '';
                              final createdAt = _formatTime(n['created_at']);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  leading: const CircleAvatar(child: Icon(Icons.notifications, color: Colors.white), backgroundColor: Color(0xFF667eea)),
                                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text('${body.isNotEmpty ? body : ''}\n$createdAt', maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- CUSTOM PAINTERS FOR CHARTS ---

// Removed LineChartPainter as it was unused and marked for removal previously.

class BarChartPainter extends CustomPainter {
  final List<SubjectData> data;
  BarChartPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    const padding = 20.0;
    final chartWidth = width - 2 * padding;
    final chartHeight = height - 2 * padding;

    // Use a 0-10 scale for display; source data is 0-100 so convert by /10
    const maxScale = 10.0;
    final yScale = chartHeight / maxScale;
    final barGroupWidth = chartWidth / data.length;
    final barWidth = barGroupWidth * 0.3;
    // A list of distinct colors to use for different subject bars
    final barColors = [
      const Color(0xFF1E88E5), // blue
      const Color(0xFF51cf66), // green
      const Color(0xFFff6b6b), // red
      const Color(0xFF764ba2), // purple
      const Color(0xFF00BCD4), // cyan
      const Color(0xFF3949AB), // indigo
    ];

    // Draw bars
    for (int i = 0; i < data.length; i++) {
      final subjectData = data[i];
      // Center the bar inside its group
      final startX =
          padding + i * barGroupWidth + (barGroupWidth - barWidth) / 2;
      // Source data 0-100 -> convert to 0-10 scale
      final avgScaleValue = subjectData.average / 10.0;

      // Draw Average Bar
      final avgHeight = avgScaleValue * yScale;
      final avgY = height - padding - avgHeight;
      // Choose color for this subject
      final color = barColors[i % barColors.length];
      final avgPaint = Paint()..color = color;

      final avgRect = Rect.fromLTWH(startX, avgY, barWidth, avgHeight);
      canvas.drawRect(avgRect, avgPaint);

      // Draw average label above average bar (show actual average value 0-100)
      final avgLabel = subjectData.average.toString();
      // Always use black color for average numbers
      final textStyle = const TextStyle(
        color: Colors.black,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      );
      final tp = TextPainter(
        text: TextSpan(text: avgLabel, style: textStyle),
        textDirection: ui.TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 1,
      );
      // Limit the avg label width to the bar width so it's centered over the bar
      tp.layout(minWidth: 0, maxWidth: barWidth);
      final labelX = avgRect.left + (avgRect.width - tp.width) / 2;
      final labelY = (avgRect.top - tp.height - 4).clamp(4.0, double.infinity);

      // Draw white background behind text for better visibility
      final bgRect = Rect.fromLTWH(
        labelX - 2,
        labelY - 1,
        tp.width + 4,
        tp.height + 2,
      );
      final bgPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        bgPaint,
      );

      // Draw the black text
      tp.paint(canvas, Offset(labelX, labelY));

      // (Target bars removed as requested)
    }

    // Draw subject labels below each bar group
    final labelStyle = TextStyle(color: const Color(0xFF333333), fontSize: 12);
    for (int i = 0; i < data.length; i++) {
      final subject = data[i].subject;
      // center under the bar group and allow the label to take up the whole group
      final groupLeft = padding + i * barGroupWidth;
      final tp = TextPainter(
        text: TextSpan(text: subject, style: labelStyle),
        textDirection: ui.TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      );
      // Give the label the full group width so it stays centered under the bar
      tp.layout(minWidth: barGroupWidth, maxWidth: barGroupWidth);
      final labelX = groupLeft + (barGroupWidth - tp.width) / 2;
      final labelY = height - padding + 6; // slightly below the chart area
      tp.paint(canvas, Offset(labelX, labelY));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// --- STAT DETAIL SCREEN DEFINITION (To resolve missing file error) ---
class StatDetailScreen extends StatelessWidget {
  final String title;
  final String value;

  const StatDetailScreen({super.key, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvoked: (didPop) {
        if (didPop) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('$title Details'),
          backgroundColor: const Color(0xFF667eea),
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Current Value: $value',
                style: const TextStyle(fontSize: 24, color: Color(0xFF667eea)),
              ),
              const SizedBox(height: 40),
              const Padding(
                padding: EdgeInsets.all(20.0),
                child: Text(
                  'This screen would typically show detailed analytics, historical trends, and management tools for this specific metric.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Color(0xFF666666)),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF764ba2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 40,
                    vertical: 15,
                  ),
                ),
                child: const Text('Go Back'),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}
