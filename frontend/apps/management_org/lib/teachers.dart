import 'dart:ui';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/material.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:main_login/main.dart' as main_login;
import 'main.dart' as app;
import 'dashboard.dart';
import 'fees.dart';
import 'teacher_timetable.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';

class Teacher {
  final String employeeNo;
  final String name;
  final String department;
  final String phone;
  final String email;
  final String address;
  final String initials;
  final String? classTeacher;
  final bool isClassTeacher;
  final String? classTeacherClass;
  final String? classTeacherSection;
  final dynamic experience;
  final String qualifications;
  final String specializations;
  final List<String> subjects;
  final String joiningDate;
  final String emergencyContact;
  final String status;
  final String? profilePhotoUrl;
  final String? dob;
  final String? gender;
  final String? bloodGroup;

  Teacher({
    required this.employeeNo,
    required this.name,
    required this.department,
    required this.phone,
    required this.email,
    required this.address,
    required this.initials,
    required this.classTeacher,
    required this.isClassTeacher,
    required this.experience,
    required this.qualifications,
    required this.specializations,
    required this.subjects,
    required this.joiningDate,
    required this.emergencyContact,
    required this.status,
    this.profilePhotoUrl,
    this.classTeacherClass,
    this.classTeacherSection,
    this.dob,
    this.gender,
    this.bloodGroup,
  });

  /// Department display: use department name only, never the raw ID (e.g. 12).
  static String _departmentDisplay(Map<String, dynamic> json) {
    final name = json['department_name'];
    if (name != null && name is String && name.trim().isNotEmpty) return name.trim();
    final dept = json['department'];
    if (dept is Map && dept['name'] != null) {
      final n = dept['name'].toString().trim();
      if (n.isNotEmpty) return n;
    }
    // If department is an ID (number), do not show it - backend should send department_name
    return 'No Department';
  }

  // Factory constructor to parse from JSON (database response)
  factory Teacher.fromJson(Map<String, dynamic> json) {
    final firstName = json['first_name'] as String? ?? json['user']?['first_name'] as String? ?? '';
    final lastName = json['last_name'] as String? ?? json['user']?['last_name'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();
    
    // Get profile photo URL
    String? profilePhotoUrl;
    if (json['profile_photo_url'] != null && json['profile_photo_url'].toString().isNotEmpty) {
      profilePhotoUrl = json['profile_photo_url'] as String;
    } else if (json['profile_photo'] != null) {
      if (json['profile_photo'] is Map) {
        final profilePhoto = json['profile_photo'] as Map<String, dynamic>;
        profilePhotoUrl = profilePhoto['file_url'] as String?;
      } else if (json['profile_photo'] is String && (json['profile_photo'] as String).isNotEmpty) {
        // profile_photo might be a direct URL string
        profilePhotoUrl = json['profile_photo'] as String;
      }
    }
    
    return Teacher(
      employeeNo: json['employee_no'] as String? ?? '',
      name: fullName.isNotEmpty ? fullName : 'Unknown Teacher',
      department: Teacher._departmentDisplay(json),
      phone: json['mobile_no'] as String? ?? json['phone'] as String? ?? '',
      email: json['email'] as String? ?? json['user']?['email'] as String? ?? '',
      address: json['address'] as String? ?? '',
      initials: _getInitials(firstName, lastName),
      classTeacher: json['class_teacher'] as String?,
      isClassTeacher: json['is_class_teacher'] as bool? ?? false,
      classTeacherClass: json['class_teacher_class'] as String?,
      classTeacherSection: json['class_teacher_section'] as String?,
      experience: (json['experience'] ?? '0').toString(),
      qualifications: json['qualification'] as String? ?? json['qualifications'] as String? ?? '',
      specializations: json['subject_specialization'] as String? ?? json['specializations'] as String? ?? '',
      subjects: [],
      joiningDate: json['joining_date'] as String? ?? json['hire_date'] as String? ?? '',
      emergencyContact: json['emergency_contact'] as String? ?? '',
      status: json['is_active'] == true ? 'Active' : 'Inactive',
      profilePhotoUrl: profilePhotoUrl,
      dob: json['dob'] != null ? (json['dob'] is String ? json['dob'] as String : (json['dob'] as dynamic).toString()) : null,
      gender: json['gender'] as String?,
      bloodGroup: json['blood_group'] as String?,
    );
  }

  static String _getInitials(String firstName, String lastName) {
    return (firstName.isNotEmpty ? firstName[0] : '') +
        (lastName.isNotEmpty ? lastName[0] : '');
  }

  /// Display string for class assignment (uses class_teacher or class + section from API).
  String get classDisplay {
    if (classTeacher != null && classTeacher!.trim().isNotEmpty) return classTeacher!.trim();
    final hasClass = (classTeacherClass ?? '').trim().isNotEmpty || (classTeacherSection ?? '').trim().isNotEmpty;
    if (hasClass) return '${(classTeacherClass ?? '').trim()} ${(classTeacherSection ?? '').trim()}'.trim();
    return 'No Class Assigned';
  }
}

class TeachersManagementPage extends StatefulWidget {
  const TeachersManagementPage({super.key});

  @override
  State<TeachersManagementPage> createState() => _TeachersManagementPageState();
}

class _TeachersManagementPageState extends State<TeachersManagementPage> {
  List<Teacher> _teachers = [];
  List<Teacher> _visibleTeachers = [];
  
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _userRole;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
    _fetchTeachers();
  }

  Future<void> _loadUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _userRole = prefs.getString('user_role');
      });
    }
  }

  Future<void> _fetchTeachers() async {
    try {
      // Use the core ApiService that includes authentication
      final apiService = ApiService();
      await apiService.initialize();
      
      final response = await apiService.get(Endpoints.teachers);
      
      if (response.success && response.data != null) {
        List<dynamic> data = [];
        if (response.data is List) {
          data = response.data as List;
        } else if (response.data is Map && (response.data as Map)['results'] != null) {
          data = (response.data as Map)['results'] as List;
        }
        
        final teachers = data
            .map((item) => Teacher.fromJson(item as Map<String, dynamic>))
            .toList();
        if (!mounted) return;
        setState(() {
          _teachers = teachers;
          _visibleTeachers = List<Teacher>.from(_teachers);
        });
      } else {
        throw Exception(response.error ?? 'Failed to fetch teachers');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching teachers: $e')),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _totalTeachers => _teachers.length;
  int get _activeTeachers =>
      _teachers.where((teacher) => teacher.status == 'Active').length;
  int get _classTeachers => _teachers.where((teacher) {
    if ((teacher.classTeacher ?? '').isNotEmpty) return true;
    return teacher.isClassTeacher &&
        ((teacher.classTeacherClass ?? '').isNotEmpty ||
            (teacher.classTeacherSection ?? '').isNotEmpty);
  }).length;
  double get _avgExperience {
    if (_teachers.isEmpty) return 0.0;
    double total = 0;
    for (var teacher in _teachers) {
      final exp = double.tryParse(teacher.experience.toString()) ?? 0.0;
      total += exp;
    }
    return total / _teachers.length;
  }

  void _filterTeachers(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        _visibleTeachers = List<Teacher>.from(_teachers);
        return;
      }
      final lower = query.toLowerCase();
      _visibleTeachers = _teachers.where((teacher) {
        return teacher.name.toLowerCase().contains(lower) ||
            teacher.department.toLowerCase().contains(lower) ||
            (teacher.classTeacher?.toLowerCase().contains(lower) ?? false);
      }).toList();
    });
  }

  void _addTeacher() {
    app.SchoolManagementApp.navigatorKey.currentState?.pushNamed('/add-teacher');
  }

  void _editTeacher(Teacher teacher) {
    if (_userRole?.toLowerCase() == 'financial') return;
    app.SchoolManagementApp.navigatorKey.currentState?.pushNamed('/edit-teacher', arguments: teacher.employeeNo);
  }

  void _deleteTeacher(Teacher teacher) async {
    if (_userRole?.toLowerCase() == 'financial') return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: Text('Delete ${teacher.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              try {
                // Use the core ApiService for authenticated delete
                final apiService = ApiService();
                await apiService.initialize();
                final response = await apiService.delete('${Endpoints.teachers}${teacher.employeeNo}/');
                
                if (!response.success) {
                  throw Exception(response.error ?? 'Failed to delete teacher');
                }
                
                if (!mounted) return;
                Navigator.of(context).pop();
                setState(() {
                  _teachers.removeWhere((t) => t.employeeNo == teacher.employeeNo);
                  _filterTeachers(_searchQuery);
                });
                final rootContext = app.SchoolManagementApp.navigatorKey.currentContext;
                if (rootContext != null) {
                  ScaffoldMessenger.of(rootContext).showSnackBar(
                    const SnackBar(content: Text('Teacher deleted successfully!')),
                  );
                }
              } catch (e) {
                if (!mounted) return;
                Navigator.of(context).pop();
                final rootContext = app.SchoolManagementApp.navigatorKey.currentContext;
                if (rootContext != null) {
                  ScaffoldMessenger.of(rootContext).showSnackBar(
                    SnackBar(content: Text('Error deleting teacher: $e')),
                  );
                }
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _viewTeacher(Teacher teacher) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 820,
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${teacher.name} - Teacher Profile',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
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
                                children: [
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final isNarrow = constraints.maxWidth < 600;
                                      return Flex(
                                        direction:
                                            isNarrow ? Axis.vertical : Axis.horizontal,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(
                                            width:
                                                isNarrow ? double.infinity : 220,
                                            child: Column(
                                              children: [
                                                Container(
                                                  width: 150,
                                                  height: 150,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    gradient: teacher.profilePhotoUrl != null && teacher.profilePhotoUrl!.isNotEmpty
                                                        ? null
                                                        : const LinearGradient(
                                                            colors: [
                                                              Color(0xFF667EEA),
                                                              Color(0xFF764BA2),
                                                            ],
                                                          ),
                                                  ),
                                                  child: teacher.profilePhotoUrl != null && teacher.profilePhotoUrl!.isNotEmpty
                                                      ? ClipOval(
                                                          child: Image.network(
                                                            teacher.profilePhotoUrl!,
                                                            width: 150,
                                                            height: 150,
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (context, error, stackTrace) {
                                                              // If image fails to load, show initials
                                                              return Container(
                                                                decoration: const BoxDecoration(
                                                                  shape: BoxShape.circle,
                                                                  gradient: LinearGradient(
                                                                    colors: [
                                                                      Color(0xFF667EEA),
                                                                      Color(0xFF764BA2),
                                                                    ],
                                                                  ),
                                                                ),
                                                                child: Center(
                                                                  child: Text(
                                                                    teacher.initials,
                                                                    style: const TextStyle(
                                                                      color: Colors.white,
                                                                      fontSize: 48,
                                                                      fontWeight: FontWeight.bold,
                                                                    ),
                                                                  ),
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        )
                                                      : Center(
                                                          child: Text(
                                                            teacher.initials,
                                                            style: const TextStyle(
                                                              color: Colors.white,
                                                              fontSize: 48,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  teacher.name,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  teacher.department,
                                                  style: const TextStyle(
                                                    color: Color(0xFF666666),
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  teacher.status,
                                                  style: const TextStyle(
                                                    color: Color(0xFF667EEA),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 16, width: 30),
                                          Flexible(
                                            fit: FlexFit.loose,
                                            child: isNarrow 
                                              ? Column(
                                                  children: [
                                                    _DetailCard(
                                                      title: 'Academic Information',
                                                      lines: [
                                                        () {
                                                          if (teacher.isClassTeacher &&
                                                              (teacher.classTeacherClass != null ||
                                                                  teacher.classTeacherSection != null)) {
                                                            return 'Class Teacher: ${teacher.classDisplay}';
                                                          } else if (teacher.isClassTeacher) {
                                                            return 'Class Teacher: Assigned';
                                                          } else {
                                                            return 'Class Teacher: Not Assigned';
                                                          }
                                                        }(),
                                                        'Class: ${teacher.classTeacherClass ?? "N/A"}',
                                                        'Section: ${teacher.classTeacherSection ?? "N/A"}',
                                                        'Teacher ID: ${teacher.employeeNo}',
                                                        if (teacher.subjects.isNotEmpty) 'Subjects: ${teacher.subjects.join(', ')}',
                                                        if (teacher.qualifications.isNotEmpty) 'Qualifications: ${teacher.qualifications}',
                                                        if (teacher.specializations.isNotEmpty) 'Subject Specialization: ${teacher.specializations}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Contact Information',
                                                      lines: [
                                                        'Email: ${teacher.email}',
                                                        'Phone: ${teacher.phone}',
                                                        'Address: ${teacher.address.isNotEmpty ? teacher.address : "—"}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Emergency / Other',
                                                      lines: [
                                                        'Emergency Contact: ${teacher.emergencyContact.isNotEmpty ? teacher.emergencyContact : "—"}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Professional Details',
                                                      lines: [
                                                        'Experience: ${(double.tryParse(teacher.experience.toString()) ?? 0).toStringAsFixed(0)} years',
                                                        'Joining Date: ${teacher.joiningDate.isNotEmpty ? teacher.joiningDate : "—"}',
                                                      ],
                                                    ),
                                                    if (teacher.dob?.trim().isNotEmpty == true ||
                                                        teacher.gender?.trim().isNotEmpty == true ||
                                                        teacher.bloodGroup?.trim().isNotEmpty == true) ...[
                                                      const SizedBox(height: 16),
                                                      _DetailCard(
                                                        title: 'Personal Details',
                                                        lines: [
                                                          if (teacher.dob?.trim().isNotEmpty == true) 'Date of Birth: ${teacher.dob}',
                                                          if (teacher.gender?.trim().isNotEmpty == true) 'Gender: ${teacher.gender}',
                                                          if (teacher.bloodGroup?.trim().isNotEmpty == true) 'Blood Group: ${teacher.bloodGroup}',
                                                        ],
                                                      ),
                                                    ],
                                                    if (teacher.specializations.isNotEmpty && !(teacher.qualifications.isNotEmpty)) ...[
                                                      const SizedBox(height: 16),
                                                      _DetailCard(
                                                        title: 'Specializations',
                                                        lines: [teacher.specializations],
                                                      ),
                                                    ],
                                                  ],
                                                )
                                              : Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    _DetailCard(
                                                      title: 'Academic Information',
                                                      lines: [
                                                        'Class: ${teacher.classTeacherClass ?? "N/A"}',
                                                        'Section: ${teacher.classTeacherSection ?? "N/A"}',
                                                        'Teacher ID: ${teacher.employeeNo}',
                                                        if (teacher.subjects.isNotEmpty) 'Subjects: ${teacher.subjects.join(', ')}',
                                                        if (teacher.qualifications.isNotEmpty) 'Qualifications: ${teacher.qualifications}',
                                                        if (teacher.specializations.isNotEmpty) 'Subject Specialization: ${teacher.specializations}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Contact Information',
                                                      lines: [
                                                        'Email: ${teacher.email}',
                                                        'Phone: ${teacher.phone}',
                                                        'Address: ${teacher.address.isNotEmpty ? teacher.address : "—"}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Emergency / Other',
                                                      lines: [
                                                        'Emergency Contact: ${teacher.emergencyContact.isNotEmpty ? teacher.emergencyContact : "—"}',
                                                      ],
                                                    ),
                                                    const SizedBox(height: 16),
                                                    _DetailCard(
                                                      title: 'Professional Details',
                                                      lines: [
                                                        'Experience: ${(double.tryParse(teacher.experience.toString()) ?? 0).toStringAsFixed(0)} years',
                                                        'Joining Date: ${teacher.joiningDate.isNotEmpty ? teacher.joiningDate : "—"}',
                                                      ],
                                                    ),
                                                    if (teacher.dob?.trim().isNotEmpty == true ||
                                                        teacher.gender?.trim().isNotEmpty == true ||
                                                        teacher.bloodGroup?.trim().isNotEmpty == true) ...[
                                                      const SizedBox(height: 16),
                                                      _DetailCard(
                                                        title: 'Personal Details',
                                                        lines: [
                                                          if (teacher.dob?.trim().isNotEmpty == true) 'Date of Birth: ${teacher.dob}',
                                                          if (teacher.gender?.trim().isNotEmpty == true) 'Gender: ${teacher.gender}',
                                                          if (teacher.bloodGroup?.trim().isNotEmpty == true) 'Blood Group: ${teacher.bloodGroup}',
                                                        ],
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 20),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      if (ApiService().userRole != 'financial')
                                        _GradientButton(
                                          label: 'Edit Profile',
                                          colors: const [
                                            Color(0xFF667EEA),
                                            Color(0xFF764BA2)
                                          ],
                                          onTap: () {
                                            Navigator.of(context).pop();
                                            _editTeacher(teacher);
                                          },
                                        ),
                                      _GradientButton(
                                        label: 'Timetable',
                                        colors: const [
                                          Color(0xFF48BB78),
                                          Color(0xFF38A169)
                                        ],
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => TeacherTimetablePage(
                                                teacherId: teacher.employeeNo,
                                                teacherName: teacher.name,
                                                canEdit: ApiService().userRole != 'financial',
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      _GradientButton(
                                        label: 'Close',
                                        colors: const [
                                          Color(0xFF6C757D),
                                          Color(0xFF495057)
                                        ],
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
                ],
              ),
            ),
          ),
        );
      },
    );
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
                    activeRoute: '/teachers',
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
                          const Text('👨‍🏫', style: TextStyle(fontSize: 32)),
                          const SizedBox(width: 15),
                          Text(
                            'Teachers',
                            style: TextStyle(
                              fontSize: isMobile ? 22 : 28,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF333333),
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
              // Same as students: 4 cards in one row when width >= 900; compact cards so all 4 fit
              final crossAxisCount = w < 400 ? 1 : w < 600 ? 2 : w < 900 ? 3 : 4;
              final childAspectRatio = w < 400 ? 2.4 : w < 600 ? 1.6 : 1.5;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                childAspectRatio: childAspectRatio,
                shrinkWrap: true,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _StatCard(
                    label: 'Total Teachers',
                    value: '$_totalTeachers',
                    icon: '👨‍🏫',
                    color: const Color(0xFF667EEA),
                  ),
                  _StatCard(
                    label: 'Active Teachers',
                    value: '$_activeTeachers',
                    icon: '✅',
                    color: Colors.green,
                  ),
                  _StatCard(
                    label: 'Class Teachers',
                    value: '$_classTeachers',
                    icon: '🏫',
                    color: Colors.orange,
                  ),
                  _StatCard(
                    label: 'Avg Experience',
                    value: _avgExperience.toStringAsFixed(1),
                    icon: '🎓',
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
            child: Flex(
              mainAxisSize: MainAxisSize.min,
              direction: isMobile ? Axis.vertical : Axis.horizontal,
              children: [
                Flexible(
                  fit: FlexFit.loose,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE1E5E9), width: 2),
                      borderRadius: BorderRadius.circular(10),
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: _filterTeachers,
                      decoration: const InputDecoration(
                        hintText:
                            'Search teachers by name, department, or class...',
                        border: InputBorder.none,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        prefixIcon: Icon(Icons.search, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: isMobile ? 0 : 20, height: isMobile ? 15 : 0),
                if (ApiService().userRole != 'financial')
                  _GradientButton(
                    label: '+ Add New Teacher',
                    colors: const [Color(0xFF51CF66), Color(0xFF40C057)],
                    onTap: _addTeacher,
                  ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              const minWidth = 350.0;
              final w = constraints.maxWidth;
              // Small screens (Android/iOS): one record per row
              final columns = w < 600 ? 1 : (w / minWidth).floor().clamp(1, 4);
              final spacing = 20.0;
              final totalSpacing = spacing * (columns - 1);
              final width =
                  (constraints.maxWidth - totalSpacing) / columns.toDouble();

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: _visibleTeachers
                    .map(
                      (teacher) => SizedBox(
                        width: width,
                        child: _buildTeacherCard(teacher),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherCard(Teacher teacher) {
    return _TeacherCardWithHover(
      teacher: teacher,
      onView: () => _viewTeacher(teacher),
      onEdit: () => _editTeacher(teacher),
      onDelete: () => _deleteTeacher(teacher),
    );
  }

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
}

class _TeacherCardWithHover extends StatefulWidget {
  final Teacher teacher;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TeacherCardWithHover({
    required this.teacher,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_TeacherCardWithHover> createState() => _TeacherCardWithHoverState();
}

class _TeacherCardWithHoverState extends State<_TeacherCardWithHover> {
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
        transform: Matrix4.identity()
          ..translate(0.0, _isHovered ? -8.0 : 0.0),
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
                      gradient: widget.teacher.profilePhotoUrl != null && widget.teacher.profilePhotoUrl!.isNotEmpty
                          ? null
                          : const LinearGradient(
                              colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                            ),
                    ),
                    child: widget.teacher.profilePhotoUrl != null && widget.teacher.profilePhotoUrl!.isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              widget.teacher.profilePhotoUrl!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                // If image fails to load, show initials
                                return Container(
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      widget.teacher.initials,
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
                              widget.teacher.initials,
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
                          widget.teacher.name,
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
                          '${widget.teacher.department} • ${widget.teacher.classDisplay}',
                          style: const TextStyle(
                            color: Color(0xFF666666),
                            fontSize: 13,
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
                  final itemWidth = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Experience',
                          value: '${(double.tryParse(widget.teacher.experience.toString()) ?? 0).toStringAsFixed(0)} years',
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Phone',
                          value: widget.teacher.phone,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Email',
                          value: widget.teacher.email,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _DetailItem(
                          title: 'Status',
                          value: widget.teacher.status,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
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
    final radius =
        drawRightBorder ? BorderRadius.zero : BorderRadius.circular(borderRadius);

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

class _NavItem extends StatelessWidget {
  final String icon;
  final String title;
  final VoidCallback? onTap;
  final bool isActive;

  const _NavItem({
    required this.icon,
    required this.title,
    this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isActive
            ? Colors.white.withValues(alpha: 0.3)
            : Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Text(
          icon,
          style: const TextStyle(fontSize: 18),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onTap: onTap,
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(icon, style: TextStyle(fontSize: 28, color: color)),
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
              const SizedBox(height: 4),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 10,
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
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
  final VoidCallback? onTap;

  const _GradientButton({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled ? 1 : 0.6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(colors: colors),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.25),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final String title;
  final List<String> lines;

  const _DetailCard({required this.title, required this.lines});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA), // Light background color as in design
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF9E9E9E), // Lighter grey for header
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                line,
                maxLines: 10,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

