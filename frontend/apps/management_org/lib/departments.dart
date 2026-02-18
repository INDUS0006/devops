import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:main_login/main.dart' as main_login;
import 'dashboard.dart';
import 'fees.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/validation_errors.dart';
import 'dart:ui';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';

class Department {
  final int id;
  final String? schoolId;
  final String? schoolName;
  final String name;
  final String code;
  final String head;
  final String email;
  final int faculty;
  final int students;
  final int courses;
  final String? description;
  final String? phone;
  final DateTime? establishedDate;

  Department({
    required this.id,
    this.schoolId,
    this.schoolName,
    required this.name,
    required this.code,
    required this.head,
    required this.email,
    required this.faculty,
    required this.students,
    required this.courses,
    this.description,
    this.phone,
    this.establishedDate,
  });

  factory Department.fromJson(Map<String, dynamic> json) {
    return Department(
      id: json['id'],
      schoolId: json['school_id'],
      schoolName: json['school_name'],
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      head: json['head_name'] ?? '',
      email: json['email'] ?? '',
      faculty: json['faculty_count'] ?? 0,
      students: json['student_count'] ?? 0,
      courses: json['course_count'] ?? 0,
      description: json['description'],
      phone: json['phone'],
      establishedDate: json['established_date'] != null
          ? DateTime.parse(json['established_date'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'code': code,
      'head_name': head,
      'email': email,
      'faculty_count': faculty,
      'student_count': students,
      'course_count': courses,
      'description': description,
      'phone': phone,
      'established_date': established_date_str,
    };
  }
  
  String? get established_date_str => establishedDate != null 
    ? "${establishedDate!.year}-${establishedDate!.month.toString().padLeft(2, '0')}-${establishedDate!.day.toString().padLeft(2, '0')}"
    : null;

  Department copyWith({
    int? id,
    String? schoolId,
    String? schoolName,
    String? name,
    String? code,
    String? head,
    String? email,
    int? faculty,
    int? students,
    int? courses,
    String? description,
    String? phone,
    DateTime? establishedDate,
  }) {
    return Department(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      schoolName: schoolName ?? this.schoolName,
      name: name ?? this.name,
      code: code ?? this.code,
      head: head ?? this.head,
      email: email ?? this.email,
      faculty: faculty ?? this.faculty,
      students: students ?? this.students,
      courses: courses ?? this.courses,
      description: description ?? this.description,
      phone: phone ?? this.phone,
      establishedDate: establishedDate ?? this.establishedDate,
    );
  }
}

class DepartmentsManagementPage extends StatefulWidget {
  const DepartmentsManagementPage({super.key});

  @override
  State<DepartmentsManagementPage> createState() =>
      _DepartmentsManagementPageState();
}

class _DepartmentsManagementPageState extends State<DepartmentsManagementPage> {
  List<Department> _allDepartments = [];
  List<Department> _filteredDepartments = [];
  String _searchQuery = '';
  String _sortBy = 'name'; // 'name', 'code', 'faculty', 'students'
  bool _sortAscending = true;
  bool _isLoading = false;
  String? _errorMessage;
  /// Subject (e.g. Telugu) -> list of teacher full names for that subject
  Map<String, List<String>> _subjectToTeachers = {};
  bool _teachersLoading = false;
  int _totalTeacherCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
    _loadTeachersBySubject();
  }

  Future<void> _loadDepartments() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.get(Endpoints.departments);
      if (response.success && response.data != null) {
        List<dynamic> data = [];
        if (response.data is List) {
          data = response.data as List;
        } else if (response.data is Map && (response.data as Map)['results'] != null) {
          data = (response.data as Map)['results'] as List;
        }
        
        setState(() {
          _allDepartments = data.map((d) => Department.fromJson(d)).toList();
          _filterDepartments();
        });
      } else {
        setState(() {
          _errorMessage = response.error ?? 'Failed to load departments';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading departments: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _filterDepartments() {
    setState(() {
      _filteredDepartments = _allDepartments.where((dept) {
        final matchesSearch = _searchQuery.isEmpty ||
            dept.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            dept.code.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            dept.head.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            dept.email.toLowerCase().contains(_searchQuery.toLowerCase());

        return matchesSearch;
      }).toList();
      _sortDepartments();
    });
  }

  void _sortDepartments() {
    _filteredDepartments.sort((a, b) {
      int comparison = 0;
      switch (_sortBy) {
        case 'name':
          comparison = a.name.compareTo(b.name);
          break;
        case 'code':
          comparison = a.code.compareTo(b.code);
          break;
        case 'faculty':
          comparison = a.faculty.compareTo(b.faculty);
          break;
        case 'students':
          comparison = a.students.compareTo(b.students);
          break;
      }
      return _sortAscending ? comparison : -comparison;
    });
  }

  Future<void> _loadTeachersBySubject() async {
    if (!mounted) return;
    setState(() => _teachersLoading = true);
    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.get(Endpoints.teachers);
      final Map<String, List<String>> departmentToNames = {};
      if (response.success && response.data != null) {
        List<dynamic> list = [];
        if (response.data is List) {
          list = response.data as List;
        } else if (response.data is Map && (response.data as Map)['results'] != null) {
          list = (response.data as Map)['results'] as List;
        }
        for (final item in list) {
          if (item is! Map<String, dynamic>) continue;
          final first = (item['first_name'] ?? item['user']?['first_name'] ?? '').toString().trim();
          final last = (item['last_name'] ?? item['user']?['last_name'] ?? '').toString().trim();
          final name = '$first $last'.trim();
          if (name.isEmpty) continue;

          // Use department name from API (same as entered when adding teacher) - department_name from linked Department
          String deptName = (item['department_name'] ?? '').toString().trim();
          if (deptName.isEmpty) deptName = 'Not specified';
          departmentToNames.putIfAbsent(deptName, () => []).add(name);
        }
        int total = list.length;
        if (mounted) setState(() {
          _subjectToTeachers = departmentToNames;
          _totalTeacherCount = total;
        });
      } else if (mounted) {
        setState(() {
          _subjectToTeachers = departmentToNames;
          _totalTeacherCount = 0;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _teachersLoading = false);
  }

  Map<String, dynamic> _getStats() {
    final totalStudents =
        _allDepartments.fold(0, (sum, dept) => sum + dept.students);
    final totalCourses =
        _allDepartments.fold(0, (sum, dept) => sum + dept.courses);
    return {
      'totalDepartments': _subjectToTeachers.length,
      'totalFaculty': _totalTeacherCount,
      'totalStudents': totalStudents,
      'totalCourses': totalCourses,
      'avgFaculty': _subjectToTeachers.isEmpty ? 0 : _totalTeacherCount ~/ _subjectToTeachers.length,
    };
  }

  List<MapEntry<String, List<String>>> get _filteredSubjectEntries {
    var entries = _subjectToTeachers.entries.toList();
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      entries = entries.where((e) => e.key.toLowerCase().contains(q)).toList();
    }
    if (_sortBy == 'faculty') {
      entries.sort((a, b) => b.value.length.compareTo(a.value.length));
    } else {
      entries.sort((a, b) => a.key.compareTo(b.key));
    }
    if (!_sortAscending) entries = entries.reversed.toList();
    return entries;
  }

  Future<void> _updateDepartment(Department updatedDepartment) async {
    setState(() {
      _isLoading = true;
    });
    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.put('${Endpoints.departments}${updatedDepartment.id}/', body: updatedDepartment.toJson());
      if (response.success) {
        await _loadDepartments();
      } else {
        if (mounted) {
          final parsed = parseValidationErrors(data: response.data, errorMessage: response.error);
          final msg = parsed.fieldErrors.isEmpty
              ? parsed.generalMessage
              : '${parsed.generalMessage}\n${parsed.fieldErrors.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating department: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteDepartment(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: const Text('Are you sure you want to delete this department?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isLoading = true;
    });
    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.delete('${Endpoints.departments}$id/');
      if (response.success) {
        await _loadDepartments();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.error ?? 'Failed to delete department'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting department: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    final stats = _getStats();

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          ManagementSidebar(activeRoute: '/departments'),
          // Main Content
          Expanded(
            child: Container(
              color: const Color(0xFFF5F6FA),
              child: SafeArea(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: GlassContainer(
                          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                          child: Builder(
                            builder: (context) {
                              final narrow = MediaQuery.sizeOf(context).width < 500;
                              return Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Departments',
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
                      ),
                    // Stats Overview (subjects count + total faculty from teachers) - same height as buses stat cards
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = constraints.maxWidth < 600 ? 1 : 2;
                          return GridView.count(
                            crossAxisCount: crossAxisCount,
                            childAspectRatio: 2.5,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisSpacing: 20,
                            mainAxisSpacing: 20,
                            children: [
                              _StatCard(
                                label: 'Total Subjects',
                                value: '${_subjectToTeachers.length}',
                                icon: '🏢',
                                color: const Color(0xFF667EEA),
                              ),
                              _StatCard(
                                label: 'Total Faculty',
                                value: '$_totalTeacherCount',
                                icon: '👨‍🏫',
                                color: Colors.green,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    // Search bar only
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: IgnorePointer(
                        ignoring: ApiService().userRole == 'financial',
                        child: Opacity(
                          opacity: ApiService().userRole == 'financial' ? 0.5 : 1.0,
                          child: TextField(
                            decoration: InputDecoration(
                              hintText: 'Search subjects...',
                              prefixIcon: const Icon(Icons.search),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onChanged: (value) {
                              setState(() {
                                _searchQuery = value;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Subject cards grid (one card per subject; faculty count and View from teachers)
                    _teachersLoading
                        ? const Padding(
                            padding: EdgeInsets.all(48),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _filteredSubjectEntries.isEmpty
                            ? Container(
                                padding: const EdgeInsets.all(20),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.menu_book,
                                          size: 64, color: Colors.grey[400]),
                                      const SizedBox(height: 16),
                                      Text(
                                        'No subjects yet. Add teachers with a subject to see cards here.',
                                        style: TextStyle(
                                          fontSize: 18,
                                          color: Colors.grey[600],
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  int crossAxisCount = 4;
                                  if (constraints.maxWidth < 600) {
                                    crossAxisCount = 1;
                                  } else if (constraints.maxWidth < 900) {
                                    crossAxisCount = 2;
                                  } else if (constraints.maxWidth < 1200) {
                                    crossAxisCount = 3;
                                  }
                                  final entries = _filteredSubjectEntries;
                                  return GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(20),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: crossAxisCount,
                                      crossAxisSpacing: 20,
                                      mainAxisSpacing: 20,
                                      mainAxisExtent: 260,
                                    ),
                                    itemCount: entries.length,
                                    itemBuilder: (context, index) {
                                      final e = entries[index];
                                      return _SubjectDepartmentCard(
                                        subject: e.key,
                                        facultyCount: e.value.length,
                                        onView: () => _showTeachersForSubjectDialog(
                                            context, e.key, e.value),
                                      );
                                    },
                                  );
                                },
                              ),
                    const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTeachersForSubjectDialog(BuildContext context, String subject, List<String> teacherNames) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Teachers - $subject'),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${teacherNames.length} faculty',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
                const SizedBox(height: 12),
                ...teacherNames.map((name) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.person_outline, size: 20, color: Color(0xFF667EEA)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(name, style: const TextStyle(fontSize: 15))),
                    ],
                  ),
                )),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _viewDepartment(BuildContext context, Department department) {
    showDialog(
      context: context,
      builder: (context) => _DepartmentDetailDialog(department: department),
    );
  }

  void _showEditDepartmentDialog(BuildContext context, Department department) {
    showDialog(
      context: context,
      builder: (context) => _DepartmentFormDialog(
        department: department,
        onSave: (updatedDepartment) {
          _updateDepartment(updatedDepartment);
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Department updated successfully!')),
          );
        },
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(icon, style: TextStyle(fontSize: 40, color: color)),
              if (value.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 12,
                  letterSpacing: 1,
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


class _SubjectDepartmentCard extends StatelessWidget {
  final String subject;
  final int facultyCount;
  final VoidCallback onView;

  const _SubjectDepartmentCard({
    required this.subject,
    required this.facultyCount,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 55,
                height: 55,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                  ),
                ),
                child: Center(
                  child: Text(
                    subject.isNotEmpty ? subject[0].toUpperCase() : '📖',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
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
                      subject,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Department',
                      style: TextStyle(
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
          const SizedBox(height: 18),
          _CardStatItem(
            title: 'Total Faculty',
            value: '$facultyCount Members',
          ),
          const SizedBox(height: 20),
          _CardButton(
            label: 'View',
            colors: const [Color(0xFF667EEA), Color(0xFF764BA2)],
            textColor: Colors.white,
            onTap: onView,
          ),
        ],
      ),
    );
  }
}

class _DepartmentCard extends StatefulWidget {
  final Department department;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DepartmentCard({
    required this.department,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_DepartmentCard> createState() => _DepartmentCardState();
}

class _DepartmentCardState extends State<_DepartmentCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    // Check role for permission logic (from HEAD)
    final isFinancial = ApiService().userRole == 'financial';

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        transform: Matrix4.identity()
          ..translate(0.0, _isHovered ? -8.0 : 0.0),
        child: GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 55,
                    height: 55,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        widget.department.code.isNotEmpty ? widget.department.code[0] : '🏢',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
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
                          widget.department.name,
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
                          '${widget.department.code} Department',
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
              const SizedBox(height: 18),
              _CardStatItem(
                title: 'Total Faculty',
                value: '${widget.department.faculty} Members',
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _CardButton(
                      label: 'View',
                      colors: const [Color(0xFF667EEA), Color(0xFF764BA2)],
                      textColor: Colors.white,
                      onTap: widget.onView,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!isFinancial) ...[
                    Expanded(
                      child: _CardButton(
                        label: 'Edit',
                        colors: const [Color(0xFFFFD93D), Color(0xFFFCC419)],
                        textColor: const Color(0xFF333333),
                        onTap: widget.onEdit,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CardButton(
                        label: 'Delete',
                        colors: const [Color(0xFFFF6B6B), Color(0xFFEE5A52)],
                        textColor: Colors.white,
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


class _CardButton extends StatelessWidget {
  final String label;
  final List<Color> colors;
  final Color textColor;
  final VoidCallback onTap;

  const _CardButton({
    required this.label,
    required this.colors,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _CardStatItem extends StatelessWidget {
  final String title;
  final String value;

  const _CardStatItem({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9ECEF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[700],
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF333333),
            ),
          ),
        ],
      ),
    );
  }
}

class _DepartmentDetailDialog extends StatelessWidget {
  final Department department;

  const _DepartmentDetailDialog({required this.department});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Department Details',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 16),
              _DetailItem('Name', department.name),
              _DetailItem('Code', department.code),
              _DetailItem('Head of Department', department.head),
              _DetailItem('Email', department.email),
              if (department.phone != null)
                _DetailItem('Phone', department.phone!),
              _DetailItem('Faculty Members', department.faculty.toString()),
              _DetailItem('Students', department.students.toString()),
              _DetailItem('Courses', department.courses.toString()),
              if (department.establishedDate != null)
                _DetailItem('Established',
                    DateFormat('MMM dd, yyyy').format(department.establishedDate!)),
              if (department.description != null)
                _DetailItem('Description', department.description!),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DepartmentFormDialog extends StatefulWidget {
  final Department? department;
  final Function(Department) onSave;

  const _DepartmentFormDialog({
    this.department,
    required this.onSave,
  });

  @override
  State<_DepartmentFormDialog> createState() => _DepartmentFormDialogState();
}

class _DepartmentFormDialogState extends State<_DepartmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _codeController;
  late TextEditingController _headController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _facultyController;
  late TextEditingController _studentsController;
  late TextEditingController _coursesController;
  late TextEditingController _descriptionController;

  DateTime? _establishedDate;

  @override
  void initState() {
    super.initState();
    final dept = widget.department;
    _nameController = TextEditingController(text: dept?.name ?? '');
    _codeController = TextEditingController(text: dept?.code ?? '');
    _headController = TextEditingController(text: dept?.head ?? '');
    _emailController = TextEditingController(text: dept?.email ?? '');
    _phoneController = TextEditingController(text: dept?.phone ?? '');
    _facultyController =
        TextEditingController(text: dept?.faculty.toString() ?? '');
    _studentsController =
        TextEditingController(text: dept?.students.toString() ?? '');
    _coursesController =
        TextEditingController(text: dept?.courses.toString() ?? '');
    _descriptionController =
        TextEditingController(text: dept?.description ?? '');
    _establishedDate = dept?.establishedDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _headController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _facultyController.dispose();
    _studentsController.dispose();
    _coursesController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      final department = Department(
        id: widget.department?.id ??
            DateTime.now().millisecondsSinceEpoch ~/ 1000,
        name: _nameController.text.trim(),
        code: _codeController.text.trim().toUpperCase(),
        head: _headController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        faculty: int.tryParse(_facultyController.text.trim()) ?? 0,
        students: int.tryParse(_studentsController.text.trim()) ?? 0,
        courses: int.tryParse(_coursesController.text.trim()) ?? 0,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        establishedDate: _establishedDate,
      );

      widget.onSave(department);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 800),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.department == null
                        ? 'Add New Department'
                        : 'Edit Department',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Department Name *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter department name';
                                }
                                if (value.length < 3) {
                                  return 'Must be at least 3 characters';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _codeController,
                              decoration: const InputDecoration(
                                labelText: 'Department Code *',
                                border: OutlineInputBorder(),
                                hintText: 'e.g., CS, ME, EE',
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter department code';
                                }
                                if (value.length < 2) {
                                  return 'Must be at least 2 characters';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _headController,
                              decoration: const InputDecoration(
                                labelText: 'Head of Department *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter head of department';
                                }
                                if (value.length < 3) {
                                  return 'Must be at least 3 characters';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _emailController,
                              decoration: const InputDecoration(
                                labelText: 'Email *',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter email';
                                }
                                // Strict email regex
                                final emailRegex = RegExp(
                                  r"^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$",
                                );
                                if (!emailRegex.hasMatch(value)) {
                                  return 'Please enter a valid email';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _phoneController,
                              decoration: const InputDecoration(
                                labelText: 'Phone (Optional)',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.phone,
                              validator: (value) {
                                if (value != null && value.isNotEmpty) {
                                  if (value.length != 10) {
                                    return 'Phone number must be 10 digits';
                                  }
                                  if (int.tryParse(value) == null) {
                                    return 'Must countain only digits';
                                  }
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: _establishedDate ?? DateTime.now(),
                                  firstDate: DateTime(1900),
                                  lastDate: DateTime.now(),
                                );
                                if (date != null) {
                                  setState(() {
                                    _establishedDate = date;
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today),
                                    const SizedBox(width: 8),
                                    Text(
                                      _establishedDate == null
                                          ? 'Established Date (Optional)'
                                          : DateFormat('MMM dd, yyyy')
                                              .format(_establishedDate!),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _facultyController,
                              decoration: const InputDecoration(
                                labelText: 'Number of Faculty *',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter number of faculty';
                                }
                                if (int.tryParse(value) == null) {
                                  return 'Please enter a valid number';
                                }
                                if (int.parse(value) < 0) {
                                  return 'Must be non-negative';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _studentsController,
                              decoration: const InputDecoration(
                                labelText: 'Number of Students *',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter number of students';
                                }
                                if (int.tryParse(value) == null) {
                                  return 'Please enter a valid number';
                                }
                                if (int.parse(value) < 0) {
                                  return 'Must be non-negative';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _coursesController,
                              decoration: const InputDecoration(
                                labelText: 'Number of Courses *',
                                border: OutlineInputBorder(),
                              ),
                              keyboardType: TextInputType.number,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter number of courses';
                                }
                                if (int.tryParse(value) == null) {
                                  return 'Please enter a valid number';
                                }
                                if (int.parse(value) < 0) {
                                  return 'Must be non-negative';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Description (Optional)',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667EEA),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                    ),
                    child: Text(
                        widget.department == null ? 'Add Department' : 'Update Department'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}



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
