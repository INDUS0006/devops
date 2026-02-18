import 'dart:ui';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:main_login/main.dart' as main_login;
import 'main.dart' as app;
import 'dashboard.dart';
import 'fees.dart';
import 'admissions.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';

class StudentAcademics {
  final String overallScore;
  final String subjects;
  final String performance;
  final String lastExam;

  const StudentAcademics({
    required this.overallScore,
    required this.subjects,
    required this.performance,
    required this.lastExam,
  });
}

class StudentExtracurricular {
  final String activities;
  final String leadership;
  final String achievements;
  final String participation;

  const StudentExtracurricular({
    required this.activities,
    required this.leadership,
    required this.achievements,
    required this.participation,
  });
}

class StudentFees {
  final String total;
  final String paid;
  final String due;
  final String status;

  const StudentFees({
    required this.total,
    required this.paid,
    required this.due,
    required this.status,
  });
}

class Student {
  /// Backend uses email as primary key; id is the API identifier (email string).
  final String id;
  final String name;
  final String studentClass;
  final String section;
  final String bloodGroup;
  final String initials;
  final String fatherName;
  final String motherName;
  final String guardianName;
  final String fatherPhone;
  final String motherPhone;
  // parentsName and contact preserved for backward compat if needed, or derived
  final String contact; // Keep as fallback or main contact
  final String email;
  final String address;
  final String admissionDate;
  final String studentId;
  final double attendance;
  final String busRoute;
  final String busNumber;
  final String emergencyContact;
  final String medicalInfo;
  final String status;
  final StudentAcademics academics;
  final StudentExtracurricular extracurricular;
  final StudentFees fees;
  final String? profilePhotoUrl;
  final List<Map<String, dynamic>> awards;

  Student({
    required this.id,
    required this.name,
    required this.studentClass,
    required this.section,
    required this.bloodGroup,
    required this.initials,
    required this.fatherName,
    required this.motherName,
    required this.guardianName,
    required this.fatherPhone,
    required this.motherPhone,
    required this.contact,
    required this.email,
    required this.address,
    required this.admissionDate,
    required this.studentId,
    required this.attendance,
    required this.busRoute,
    required this.busNumber,
    required this.emergencyContact,
    required this.medicalInfo,
    required this.status,
    required this.academics,
    required this.extracurricular,
    required this.fees,
    this.profilePhotoUrl,
    this.awards = const [],
  });

  // Factory constructor to parse from JSON (database response)
  factory Student.fromJson(Map<String, dynamic> json) {
    final firstName = json['user']?['first_name'] as String? ?? '';
    final lastName = json['user']?['last_name'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();

    // Parse fee amounts from API
    final totalFeeAmount = (json['total_fee_amount'] as num?)?.toDouble() ?? 0.0;
    final paidFeeAmount = (json['paid_fee_amount'] as num?)?.toDouble() ?? 0.0;
    final dueFeeAmount = (json['due_fee_amount'] as num?)?.toDouble() ?? 0.0;
    
    // Determine fee status
    String feeStatus = '';
    if (dueFeeAmount > 0) {
      feeStatus = 'Due: ₹${dueFeeAmount.toStringAsFixed(0)}';
    } else if (totalFeeAmount > 0) {
      feeStatus = 'Paid';
    } else {
      feeStatus = 'No Fees';
    }

    // Get profile photo URL
    String? profilePhotoUrl;
    if (json['profile_photo_url'] != null) {
      profilePhotoUrl = json['profile_photo_url'] as String;
    } else if (json['profile_photo'] != null && json['profile_photo'] is Map) {
      final profilePhoto = json['profile_photo'] as Map<String, dynamic>;
      profilePhotoUrl = profilePhoto['file_url'] as String?;
    }

    return Student(
      id: json['id']?.toString() ?? json['email']?.toString() ?? '',
      name: fullName.isNotEmpty ? fullName : json['student_name'] as String? ?? 'Unknown Student',
      studentClass: json['applying_class'] as String? ?? json['class_name'] as String? ?? '',
      section: json['section'] as String? ?? '',
      bloodGroup: json['blood_group'] as String? ?? '',
      initials: _getInitials(
        firstName.isNotEmpty ? firstName : (json['student_name'] as String? ?? '').split(' ').first,
        lastName.isNotEmpty ? lastName : (json['student_name'] as String? ?? '').split(' ').last,
      ),
      fatherName: json['father_name'] as String? ?? json['parent_name'] as String? ?? '', // Fallback to parent_name if father_name missing
      motherName: json['mother_name'] as String? ?? '',
      guardianName: json['guardian_name'] as String? ?? '',
      fatherPhone: json['father_phone'] as String? ?? json['parent_phone'] as String? ?? '',
      motherPhone: json['mother_phone'] as String? ?? '',
      contact: json['parent_phone'] as String? ?? '', // Fallback contact
      email:
          json['email'] as String? ?? json['user']?['email'] as String? ?? '',
      address: json['address'] as String? ?? '',
      admissionDate: json['admission_date'] as String? ?? '',
      studentId: json['student_id']?.toString() ?? '',
      attendance: 0.0,
      busRoute: json['bus_route'] ?? '',
      busNumber: json['bus_number'] ?? '',
      emergencyContact: json['emergency_contact'] as String? ?? '',
      medicalInfo: json['medical_information'] as String? ?? '',
      status: 'Active',
      academics: const StudentAcademics(
        overallScore: '0%',
        subjects: '',
        performance: '',
        lastExam: '',
      ),
      extracurricular: const StudentExtracurricular(
        activities: '',
        leadership: '',
        achievements: '',
        participation: '',
      ),
      fees: StudentFees(
        total: '₹${totalFeeAmount.toStringAsFixed(0)}',
        paid: '₹${paidFeeAmount.toStringAsFixed(0)}',
        due: '₹${dueFeeAmount.toStringAsFixed(0)}',
        status: feeStatus,
      ),
      profilePhotoUrl: profilePhotoUrl,
      awards: json['awards'] != null ? List<Map<String, dynamic>>.from(json['awards']) : [],
    );
  }

  static String _getInitials(String firstName, String lastName) {
    return (firstName.isNotEmpty ? firstName[0] : '') +
        (lastName.isNotEmpty ? lastName[0] : '');
  }
}

class StudentsManagementPage extends StatefulWidget {
  const StudentsManagementPage({super.key});

  @override
  State<StudentsManagementPage> createState() => _StudentsManagementPageState();
}

class _StudentsManagementPageState extends State<StudentsManagementPage> with WidgetsBindingObserver {
  List<Student> _students = [];
  List<Student> _visibleStudents = [];
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  String? _userRole;
  String? _selectedClass;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserRole();
    _fetchStudents();
  }

  Future<void> _loadUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _userRole = prefs.getString('user_role');
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh when app comes to foreground
    if (state == AppLifecycleState.resumed) {
      _fetchStudents();
    }
  }

  Future<void> _fetchStudents() async {
    try {
      // Use the core ApiService that includes authentication
      final apiService = ApiService();
      await apiService.initialize();
      
      final response = await apiService.get(Endpoints.students);
      
      if (response.success && response.data != null) {
        List<dynamic> data = [];
        if (response.data is List) {
          data = response.data as List;
        } else if (response.data is Map && (response.data as Map)['results'] != null) {
          data = (response.data as Map)['results'] as List;
        }
        
        final students = data
            .map((item) => Student.fromJson(item as Map<String, dynamic>))
            .toList();
        if (!mounted) return;
        setState(() {
          _students = students;
          _visibleStudents = List<Student>.from(_students);
        });
      } else {
        throw Exception(response.error ?? 'Failed to fetch students');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error fetching students: $e')));
    }
  }

  int get _totalStudents => _students.length;
  int get _activeStudents =>
      _students.where((s) => s.status == 'Active').length;
  double get _avgAttendance => _students.isEmpty
      ? 0.0
      : _students.fold(0.0, (sum, s) => sum + s.attendance) / _students.length;
  int get _totalClasses => _students.map((s) => s.studentClass).toSet().length;

  // Check if user has edit permissions (Financial users are read-only)
  bool get _canEdit => _userRole != 'financial';

  void _filterStudents() {
    setState(() {
      final query = _searchController.text.toLowerCase();
      final selectedClass = _selectedClass;

      _visibleStudents = _students.where((student) {
        final matchesSearch =
            query.isEmpty ||
            student.name.toLowerCase().contains(query) ||
            student.studentClass.toLowerCase().contains(query) ||
            student.studentId.toLowerCase().contains(query);
        final matchesClass =
            selectedClass == null ||
            selectedClass.isEmpty ||
            student.studentClass.contains(selectedClass);
        return matchesSearch && matchesClass;
      }).toList();
    });
  }

  int _getCertificateCount(Student student) {
    if (student.awards.isEmpty) return 0;
    int total = 0;
    for (final a in student.awards) {
      final certs = a['certificates'];
      if (certs is List) {
        total += certs.length;
      } else {
        total += 1;
      }
    }
    return total;
  }

  void _viewStudent(Student student) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 820,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                color: Colors.white.withValues(alpha: 0.95),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${student.name} - Student Profile',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF333333),
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isNarrow = constraints.maxWidth < 600;
                                return Flex(
                                  direction: isNarrow ? Axis.vertical : Axis.horizontal,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: isNarrow ? null : 220,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _buildProfileImage(student),
                                          const SizedBox(height: 16),
                                          _buildStudentStatCards(student),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: isNarrow ? 16 : 0, width: isNarrow ? 0 : 30),
                                    Flexible(
                                      fit: FlexFit.loose,
                                      child: _buildProfileDetailsColumn(student),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 24),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              alignment: WrapAlignment.center,
                              children: [
                                if (_canEdit)
                                  _GradientButton(
                                    label: 'Edit Profile',
                                    colors: const [Color(0xFF667EEA), Color(0xFF764BA2)],
                                    onTap: () {
                                      Navigator.of(context).pop();
                                      _editStudent(student);
                                    },
                                  ),
                                _GradientButton(
                                  label: 'Close',
                                  colors: const [Color(0xFF6C757D), Color(0xFF495057)],
                                  onTap: () => Navigator.of(context).pop(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileImage(Student student) {
    return Column(
      children: [
        Container(
          width: 150,
          height: 150,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: student.profilePhotoUrl == null
                ? const LinearGradient(
                    colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                  )
                : null,
          ),
          child: student.profilePhotoUrl != null
              ? ClipOval(
                  child: Image.network(
                    student.profilePhotoUrl!,
                    width: 150,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      // Fallback to initials if image fails to load
                      return Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                          ),
                        ),
                        child: Center(
                          child: Text(
                            student.initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 48,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                )
              : Center(
                  child: Text(
                    student.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 48,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 20),
        Text(
          student.name,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          student.studentClass.isEmpty ? '—' : student.studentClass,
          style: const TextStyle(color: Color(0xFF666666)),
        ),
        const SizedBox(height: 4),
        Text(
          student.section.isEmpty ? 'Section —' : 'Section ${student.section}',
          style: const TextStyle(color: Color(0xFF666666), fontSize: 13),
        ),
        const SizedBox(height: 5),
        Text(
          student.studentId.isNotEmpty 
            ? 'Student ID: ${student.studentId}'
            : 'Student ID: N/A',
          style: const TextStyle(
            color: Color(0xFF667EEA),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          student.status,
          style: const TextStyle(
            color: Color(0xFF667EEA),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildStudentStatCards(Student student) {
    final awardsCount = student.awards.length;
    final certCount = _getCertificateCount(student);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildStatCard(
          icon: Icons.emoji_events,
          label: 'Awards',
          count: awardsCount,
          color: const Color(0xFFFFD700),
        ),
        const SizedBox(height: 10),
        _buildStatCard(
          icon: Icons.card_membership,
          label: 'Certificates',
          count: certCount,
          color: const Color(0xFF667EEA),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 24, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileDetailsColumn(Student student) {
    final awardItems = _buildAwardsListWithCount(student.awards);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailCard(
          title: 'Academic Information',
          items: [
            'Class: ${student.studentClass.isEmpty ? "N/A" : student.studentClass}',
            'Section: ${student.section.isEmpty ? "—" : student.section}',
            'Student ID: ${student.studentId.isNotEmpty ? student.studentId : "N/A"}',
            if (student.admissionDate.isNotEmpty) 'Admission Date: ${student.admissionDate}',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Contact Information',
          items: [
            'Email: ${student.email}',
            'Phone: ${student.contact}',
            'Address: ${student.address}',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Parent Information',
          items: [
            if (student.fatherName.isNotEmpty) 'Father: ${student.fatherName}',
            if (student.motherName.isNotEmpty) 'Mother: ${student.motherName}',
            if (student.guardianName.isNotEmpty) 'Guardian: ${student.guardianName}',
            if (student.fatherPhone.isNotEmpty) 'Father Phone: ${student.fatherPhone}',
            if (student.motherPhone.isNotEmpty) 'Mother Phone: ${student.motherPhone}',
            'Emergency Contact: ${student.emergencyContact}',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Additional Details',
          items: [
            'Blood Group: ${student.bloodGroup}',
            'Bus Route: ${student.busRoute}',
            'Attendance: ${student.attendance}%',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(title: 'Medical Information', items: [student.medicalInfo]),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Academics',
          items: [
            'Overall Score: ${student.academics.overallScore}',
            'Subjects: ${student.academics.subjects}',
            'Performance: ${student.academics.performance}',
            'Last Exam: ${student.academics.lastExam}',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Extracurricular Activities',
          items: [
            'Activities: ${student.extracurricular.activities}',
            'Leadership: ${student.extracurricular.leadership}',
            'Achievements: ${student.extracurricular.achievements}',
            'Participation: ${student.extracurricular.participation}',
          ],
        ),
        const SizedBox(height: 16),
        _DetailCard(
          title: 'Fees Information',
          items: [
            'Total Fees: ${student.fees.total}',
            'Paid Amount: ${student.fees.paid}',
            'Due Amount: ${student.fees.due}',
            'Payment Status: ${student.fees.status}',
          ],
        ),
        if (student.awards.isNotEmpty) ...[
          const SizedBox(height: 16),
          _DetailCard(
            title: 'Awards & Achievements',
            items: awardItems,
          ),
        ],
      ],
    );
  }

  List<String> _buildAwardsListWithCount(List<Map<String, dynamic>> awards) {
    final List<String> items = [];
    for (var i = 0; i < awards.length; i++) {
      final award = awards[i];
      final num = i + 1;
      final key = '${award['title']} (${award['level']})';
      final dateStr = award['date'] != null ? award['date'].toString().split(' ')[0] : '';
      final category = award['category'] ?? '';
      items.add('$num. $key\n$category • $dateStr');
    }
    return items;
  }

  void _editStudent(Student student) {
    Navigator.pushNamed(
      context, 
      '/admissions', // ManagementRoutes.admissions
      arguments: {
        'action': 'edit', 
        'studentId': student.studentId, // Pass the String studentId to match Admission
        'dbId': student.id, // Also pass integer ID just in case
      }
    );
  }

  void _deleteStudent(Student student) {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: Text('Delete ${student.name}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                // Close the confirmation dialog first
                Navigator.of(context).pop();

                // Use root navigator so the loading dialog is guaranteed to close
                final rootContext = app.SchoolManagementApp.navigatorKey.currentContext ?? context;

                showDialog(
                  context: rootContext,
                  barrierDismissible: false,
                  builder: (_) => const Center(
                    child: CircularProgressIndicator(),
                  ),
                );

                Future<void> closeLoading() async {
                  if (Navigator.of(rootContext, rootNavigator: true).canPop()) {
                    Navigator.of(rootContext, rootNavigator: true).pop();
                  }
                }

                try {
                  // Use the core ApiService for authenticated requests
                  final apiService = ApiService();
                  await apiService.initialize();
                  await apiService.delete('${Endpoints.students}${Uri.encodeComponent(student.id)}/');
                  await closeLoading();

                  if (!mounted) return;
                  setState(() {
                    _students.removeWhere((s) => s.id == student.id);
                    _visibleStudents.removeWhere((s) => s.id == student.id);
                  });

                  // Attempt to close any profile dialog underneath
                  if (Navigator.of(rootContext, rootNavigator: true).canPop()) {
                    Navigator.of(rootContext, rootNavigator: true).maybePop();
                  }

                  final messengerContext = app.SchoolManagementApp.navigatorKey.currentContext;
                  if (messengerContext != null) {
                    ScaffoldMessenger.of(messengerContext).showSnackBar(
                      const SnackBar(content: Text('Student deleted successfully!')),
                    );
                  }
                } catch (e) {
                  await closeLoading();
                  final messengerContext = app.SchoolManagementApp.navigatorKey.currentContext;
                  if (messengerContext != null) {
                    ScaffoldMessenger.of(messengerContext).showSnackBar(
                      SnackBar(content: Text('Error deleting student: $e')),
                    );
                  }
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void _addStudent() async {
    // Navigate to admissions screen and refresh when returning
    await Navigator.push(
      context, 
      MaterialPageRoute(builder: (_) => const AdmissionsManagementPage())
    );
    // Refresh students list when returning from admissions
    if (mounted) {
      await _fetchStudents();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 900;

            if (isCompact) {
              return Column(
                children: [
                  Expanded(
                    child: Container(
                      color: const Color(0xFFF5F6FA),
                      child: SafeArea(
                        child: _buildMainContent(isMobile: true),
                      ),
                    ),
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 280,
                  child: ManagementSidebar(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    activeRoute: '/students',
                  ),
                ),
                Expanded(
                  child: Container(
                    color: const Color(0xFFF5F6FA),
                    child: SafeArea(
                      child: _buildMainContent(isMobile: false),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),

    );
  }

  Widget _buildMainContent({required bool isMobile}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassContainer(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 30),
            margin: const EdgeInsets.only(bottom: 30),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('👥', style: TextStyle(fontSize: 32)),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Text(
                              'Students',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isMobile ? 22 : 28,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF333333),
                              ),
                            ),
                          ),

                        ],
                      ),
                    ],
                  ),
                ),
                if (!isMobile) ...[
                  _buildUserInfo(),
                  const SizedBox(width: 20),
                  _buildBackButton(),
                ] else ...[
                  _buildBackButtonCompact(),
                  const SizedBox(width: 8),
                  _buildLogoutButtonCompact(),
                ],
              ],
            ),
          ),
          if (isMobile)
            GlassContainer(
              padding: const EdgeInsets.all(20),
              margin: const EdgeInsets.only(bottom: 20),
              child: Row(
                children: [
                  Expanded(child: SchoolProfileHeader(apiService: ApiService(), isMobile: true)),
                  const Icon(Icons.arrow_back_ios_new, size: 16),
                ],
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final crossAxisCount = w < 400 ? 1 : w < 600 ? 2 : w < 900 ? 3 : 4;
              final childAspectRatio = w < 400 ? 2.2 : w < 600 ? 1.5 : 1.35;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                childAspectRatio: childAspectRatio,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  _StatCard(
                    label: 'Total Students',
                    value: '$_totalStudents',
                    icon: '👥',
                    color: const Color(0xFF667EEA),
                  ),
                  _StatCard(
                    label: 'Active Students',
                    value: '$_activeStudents',
                    icon: '📈',
                    color: Colors.green,
                  ),
                  _StatCard(
                    label: 'Avg Attendance',
                    value: _avgAttendance.toStringAsFixed(1),
                    icon: '📅',
                    color: Colors.orange,
                  ),
                  _StatCard(
                    label: 'Total Classes',
                    value: '$_totalClasses',
                    icon: '🏫',
                    color: Colors.blue,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 30),
          GlassContainer(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.only(bottom: 30),
            child: isMobile 
                ? Column(
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE1E5E9),
                            width: 2,
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => _filterStudents(),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Search students...',
                            prefixIcon: Icon(Icons.search),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE1E5E9),
                            width: 2,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedClass,
                            hint: const Text('All Classes'),
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All Classes'),
                              ),
                              ...['Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12'].map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              )),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedClass = value;
                              });
                              _filterStudents();
                            },
                          ),
                        ),
                      ),
                      if (ApiService().userRole != 'financial') ...[
                        const SizedBox(height: 15),
                        InkWell(
                          onTap: _addStudent,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 24,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF51CF66), Color(0xFF40C057)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF51CF66,
                                  ).withValues(alpha: 0.25),
                                  blurRadius: 15,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.add, color: Colors.white),
                                SizedBox(width: 8),
                                Text(
                                  'Add New Student',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFE1E5E9),
                              width: 2,
                            ),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (_) => _filterStudents(),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText:
                                  'Search students by name, class, or ID...',
                              prefixIcon: Icon(Icons.search),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE1E5E9),
                            width: 2,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedClass,
                            hint: const Text('All Classes'),
                            isExpanded: false,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All Classes'),
                              ),
                              ...['Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12'].map((c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              )),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _selectedClass = value;
                              });
                              _filterStudents();
                            },
                          ),
                        ),
                      ),
                      if (ApiService().userRole != 'financial') ...[
                        const SizedBox(width: 20),
                        InkWell(
                          onTap: _addStudent,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 24,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF51CF66), Color(0xFF40C057)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF51CF66,
                                  ).withValues(alpha: 0.25),
                                  blurRadius: 15,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.add, color: Colors.white),
                                SizedBox(width: 8),
                                Text(
                                  'Add New Student',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = 350.0;
              final spacing = 20.0;
              final availableWidth = constraints.maxWidth;
              // Small screens (e.g. Android/iOS): one record per row
              final crossAxisCount = availableWidth < 600
                  ? 1
                  : ((availableWidth + spacing) / (cardWidth + spacing))
                      .floor()
                      .clamp(1, 4);
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: _visibleStudents.map((student) {
                  return SizedBox(
                    width:
                        (availableWidth - (spacing * (crossAxisCount - 1))) /
                        crossAxisCount,
                    child: _buildStudentCard(student),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStudentCard(Student student) {
    return _StudentCardWithHover(
      student: student,
      onView: () => _viewStudent(student),
      onEdit: () => _editStudent(student),
      onDelete: () => _deleteStudent(student),
    );
  }

  Widget _buildUserInfo() {
    return SchoolProfileHeader(apiService: ApiService());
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
}

class _StudentCardWithHover extends StatefulWidget {
  final Student student;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _StudentCardWithHover({
    required this.student,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_StudentCardWithHover> createState() => _StudentCardWithHoverState();
}

class _StudentCardWithHoverState extends State<_StudentCardWithHover> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        transform: Matrix4.identity()..translate(0.0, _isHovered ? -8.0 : 0.0),
        child: GlassContainer(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: widget.student.profilePhotoUrl == null
                          ? const LinearGradient(
                              colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                            )
                          : null,
                    ),
                    child: widget.student.profilePhotoUrl != null
                        ? ClipOval(
                            child: Image.network(
                              widget.student.profilePhotoUrl!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      widget.student.initials,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 20,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        : Center(
                            child: Text(
                              widget.student.initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.student.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF333333),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.student.section.isNotEmpty
                            ? '${widget.student.studentClass} • Section ${widget.student.section} • Student ID: ${widget.student.studentId}'
                            : '${widget.student.studentClass} • Student ID: ${widget.student.studentId}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF666666),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 400;
                  final itemWidth = isNarrow ? constraints.maxWidth : (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Attendance',
                          value: '${widget.student.attendance}%',
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Blood Group',
                          value: widget.student.bloodGroup,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Father Name',
                          value: widget.student.fatherName,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Contact',
                          value: widget.student.contact,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _GradientButton(
                      label: 'View',
                      colors: const [Color(0xFF667EEA), Color(0xFF764BA2)],
                      onTap: widget.onView,
                    ),
                  ),
                  if (ApiService().userRole != 'financial') ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: _GradientButton(
                        label: 'Edit',
                        colors: const [Color(0xFFFFD93D), Color(0xFFFCC419)],
                        textColor: const Color(0xFF333333),
                        onTap: widget.onEdit,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _GradientButton(
                        label: 'Delete',
                        colors: const [Color(0xFFFF6B6B), Color(0xFFEE5A52)],
                        onTap: widget.onDelete,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool drawRightBorder;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.borderRadius = 15,
    this.drawRightBorder = false,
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

class _DetailItem extends StatelessWidget {
  final String title;
  final String value;

  const _DetailItem({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF666666),
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final List<Color> colors;
  final Color textColor;
  final VoidCallback onTap;

  const _GradientButton({
    required this.label,
    required this.colors,
    this.textColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: LinearGradient(colors: colors),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final String title;
  final List<String> items;

  const _DetailCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF666666),
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                item,
                maxLines: 10,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
