import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'main.dart' as main_dashboard;
import 'admin-schools.dart' as schools_page;
import 'admin-revenue.dart' as revenue;
import 'admin-billing.dart' as billing;
import 'admin-add-school.dart' as add_school;
import 'services/admin_api_service.dart';
import 'widgets/sidebar.dart' as sidebar_widget;

void main() {
  runApp(const SchoolApp());
}

// --- APP SETUP ---
class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'School Management System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xff007bff),
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        scaffoldBackgroundColor: const Color(0xfff8f9fa),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff007bff)),
        useMaterial3: true,
      ),
      home: const SchoolDashboard(),
    );
  }
}

// --- DATA MODELS ---
class School {
  final String id;
  final String name;
  final String location;
  final String type;
  final String status;
  final int students;
  final int teachers;
  final int buses;
  final double attendance;
  final String principal;
  final String established;
  final String licenseStatus;
  final String licenseExpiry;
  final String annualRevenue;
  final String avatarLetter;

  School({
    required this.id,
    required this.name,
    required this.location,
    required this.type,
    required this.status,
    required this.students,
    required this.teachers,
    required this.buses,
    required this.attendance,
    required this.principal,
    required this.established,
    required this.licenseStatus,
    required this.licenseExpiry,
    required this.annualRevenue,
  }) : avatarLetter = (name.isNotEmpty ? name.substring(0, 1) : 'S').toUpperCase();

  factory School.fromMap(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>?;
    final totalStudents = stats != null ? (stats['total_students'] as int? ?? 0) : 0;
    final totalTeachers = stats != null ? (stats['total_teachers'] as int? ?? 0) : 0;
    final totalBuses = stats != null ? (stats['total_buses'] as int? ?? 0) : 0;
    
    // Parse revenue from stats
    String revenue = 'N/A';
    if (stats != null && stats['total_revenue'] != null) {
      final revenueValue = stats['total_revenue'];
      if (revenueValue is num) {
        revenue = '\$${revenueValue.toStringAsFixed(2)}';
      } else if (revenueValue is String) {
        // Try to parse as number
        final parsed = double.tryParse(revenueValue);
        revenue = parsed != null ? '\$${parsed.toStringAsFixed(2)}' : revenueValue;
      }
    }
    
    // Calculate attendance (placeholder calculation based on students)
    // In a real scenario, this would come from attendance records
    double attendanceRate = 0.0;
    if (totalStudents > 0) {
      // Mock: assume 85-95% attendance
      attendanceRate = 0.90; // This should come from real attendance data
    }
    
    // Determine license status from dates or status field
    String licStatus = 'Active';
    if (json['status'] == 'expired') licStatus = 'Expired';
    if (json['status'] == 'pending') licStatus = 'Pending';
    
    return School(
      id: json['school_id']?.toString() ?? json['id']?.toString() ?? '',
      name: json['school_name'] as String? ?? json['name'] as String? ?? 'Unknown School',
      location: json['location'] as String? ?? 'Unknown Location',
      type: json['school_type'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      students: totalStudents,
      teachers: totalTeachers,
      buses: totalBuses,
      attendance: attendanceRate,
      principal: json['principal_name'] as String? ?? 'Not Assigned',
      established: json['established_year']?.toString() ?? 'N/A',
      licenseStatus: licStatus,
      licenseExpiry: json['license_expiry'] as String? ?? 'N/A',
      annualRevenue: revenue,
    );
  }
}



// --- MAIN DASHBOARD ---

enum ContentView {
  dashboard,
  detailStudents,
  detailTeachers,
  detailBuses,
  detailReports,
}

class SchoolDashboard extends StatefulWidget {
  final ContentView? initialView;
  
  const SchoolDashboard({super.key, this.initialView});

  @override
  State<SchoolDashboard> createState() => _SchoolDashboardState();
}

class _SchoolDashboardState extends State<SchoolDashboard> {
  School? _selectedSchool;
  ContentView _currentView = ContentView.dashboard;
  
  final AdminApiService _adminApiService = AdminApiService();
  List<School> _schools = [];
  bool _isLoading = true;


  @override
  void initState() {
    super.initState();
    // Don't auto-navigate to detail view yet - wait for user to select a school
    // The auto-navigation will happen in the dropdown onChanged handler
    _fetchSchools();
  }

  Future<void> _fetchSchools() async {
    setState(() => _isLoading = true);
    try {
      final schoolsData = await _adminApiService.fetchSchools();
      final List<School> schools = schoolsData.map((data) {
        if (data is Map<String, dynamic>) {
          return School.fromMap(data);
        }
        return School.fromMap({});
      }).toList();

      if (mounted) {
        setState(() {
          _schools = schools;
          // Only auto-select first school if there's no initialView context
          // If initialView is set, user should choose the school
          if (_schools.isNotEmpty && _selectedSchool == null && widget.initialView == null) {
            _selectedSchool = _schools.first;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to load schools")));
      }
    }
  }

  // Helper functions for status colors
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xff28a745);
      case 'pending':
        return const Color(0xffffc107);
      case 'expired':
        return const Color(0xffdc3545);
      default:
        return const Color(0xff6c757d);
    }
  }

  Color _getStatusBgColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xff28a745).withValues(alpha: 0.1);
      case 'pending':
        return const Color(0xffffc107).withValues(alpha: 0.1);
      case 'expired':
        return const Color(0xffdc3545).withValues(alpha: 0.1);
      default:
        return const Color(0xff6c757d).withValues(alpha: 0.1);
    }
  }

  String _getDropdownLabel() {
    if (widget.initialView == null) {
      return "Select School to View";
    }
    
    switch (widget.initialView!) {
      case ContentView.detailStudents:
        return "Select School to View Students";
      case ContentView.detailTeachers:
        return "Select School to View Teachers";
      case ContentView.detailBuses:
        return "Select School to View Buses";
      default:
        return "Select School to View";
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 1100;

        return Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDesktop)
                 const sidebar_widget.Sidebar(initialActiveSection: 'school_management'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      if (_isLoading)
                         const Center(child: CircularProgressIndicator())
                      else if (_schools.isEmpty)
                         const Center(child: Text("No schools found"))
                      else if (_currentView == ContentView.dashboard)
                        Column(
                          children: [
                            // School Selector
                            if (_schools.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 20.0),
                                child: DropdownButtonFormField<String>(
                                  value: _selectedSchool?.id,
                                  decoration: InputDecoration(
                                    labelText: _getDropdownLabel(),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    filled: true,
                                    fillColor: Colors.white,
                                  ),
                                  // Ensure unique IDs to prevent DropdownButton duplicate value crash
                                  items: _schools
                                      .fold<List<School>>([], (list, school) {
                                        if (!list.any((s) => s.id == school.id)) {
                                          list.add(school);
                                        }
                                        return list;
                                      })
                                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                                      .toList(),
                                  onChanged: (id) {
                                    setState(() {
                                      _selectedSchool = _schools.firstWhere((s) => s.id == id);
                                      // Auto-navigate to detail view if initialView is set
                                      if (widget.initialView != null && widget.initialView != ContentView.dashboard) {
                                        _currentView = widget.initialView!;
                                      }
                                    });
                                  },
                                ),
                              ),

                            _buildSchoolInfo(),
                          ],
                        )
                      else
                        _buildDetailView(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.only(bottom: 30),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: const Color(0xffe9ecef), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              _selectedSchool?.name ?? 'School Management',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: Color(0xff333333),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Row(
            children: [
              // Back button removed as per user request
              ElevatedButton.icon(
                onPressed: () {
                  // Navigate back to schools list
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (context) => const main_dashboard.AdminDashboardApp(),
                    ),
                  );
                },
                icon: const Icon(Icons.dashboard, size: 16),
                label: const Text('Main Dashboard'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff007bff),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSchoolInfo() {
    if (_selectedSchool == null) return const SizedBox();

    final school = _selectedSchool!;

    return Container(
      margin: const EdgeInsets.only(bottom: 24), // Add spacing between cards
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.08),
            blurRadius: 20,
            offset: Offset(0, 4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.04),
            blurRadius: 8,
            offset: Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
        border: Border.all(
          color: const Color(0xFFE0E7FF), // Subtle blue tint
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: const LinearGradient(
                    colors: [Color(0xff007bff), Color(0xff0056b3)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Text(
                    school.avatarLetter,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      school.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff333333),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      school.location,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xff666666),
                      ),
                    ),
                    if (school.type.isNotEmpty && school.type != 'K-12')
                      Text(
                        school.type,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xff666666),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _getStatusBgColor(school.status),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  school.licenseStatus,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _getStatusColor(school.status),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Divider for visual separation
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  const Color(0xFFE0E7FF).withValues(alpha: 0.5),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            childAspectRatio: 2,
            children: [
              _buildStatItem(school.students.toString(), 'Students'),
              _buildStatItem(school.teachers.toString(), 'Teachers'),
              _buildStatItem(school.buses.toString(), 'Buses'),
              _buildStatItem(
                '${school.attendance.toStringAsFixed(1)}%',
                'Attendance',
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xfff8f9fa),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xffe9ecef), width: 1),
            ),
            child: Column(
              children: [
                _buildLicenseRow('License Status:', school.licenseStatus),
                _buildLicenseRow('Expiry Date:', school.licenseExpiry),
                _buildLicenseRow('Annual Revenue:', school.annualRevenue),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String number, String label) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfff8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xffe9ecef), width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Color(0xff007bff),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: Color(0xff666666)),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLicenseRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xff333333),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xff007bff),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }


  // Define _buildDetailView placeholder or implementation
  Widget _buildDetailView() {
    if (_selectedSchool == null) {
      return const Center(child: Text("No school selected"));
    }

    final school = _selectedSchool!;

    // Handle different detail views
    switch (_currentView) {
      case ContentView.detailStudents:
        return _buildListDetailView(
          'Students',
          '👥',
          school.students,
          'students',
          'To view and manage the complete list of students for this school, please access the school\'s dedicated management portal.',
        );
      case ContentView.detailTeachers:
        return _buildListDetailView(
          'Teachers',
          '👨‍🏫',
          school.teachers,
          'teachers',
          'To view and manage the complete list of teachers for this school, please access the school\'s dedicated management portal.',
        );
      case ContentView.detailBuses:
        return _buildListDetailView(
          'Buses',
          '🚌',
          school.buses,
          'buses',
          'To view and manage the complete list of buses and routes for this school, please access the school\'s dedicated management portal.',
        );
      default:
        // Show school overview
        return _buildSchoolOverview(school);
    }
  }

  Widget _buildListDetailView(String title, String icon, int count, String type, String message) {
    final school = _selectedSchool!;
    
    return FutureBuilder<Map<String, dynamic>?>(
      future: _fetchListData(type, school.id),
      builder: (context, snapshot) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with back button
              Row(
                children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => setState(() {
                        _currentView = ContentView.dashboard;
                        // If accessed via a specific initial view (e.g., from Dashboard stats),
                        // reset selection to return to the "Select School" state.
                        if (widget.initialView != null) {
                          _selectedSchool = null;
                        }
                      }),
                    ),
                  const SizedBox(width: 10),
                  Text(
                    icon,
                    style: const TextStyle(fontSize: 32),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$title - ${school.name}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF333333),
                          ),
                        ),
                        Text(
                          snapshot.hasData 
                              ? 'Total $title: ${snapshot.data?['total_$type'] ?? count}'
                              : 'Total $title: $count',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF666666),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),

              // Content area
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (snapshot.hasError)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF5350)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Color(0xFFEF5350), size: 24),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Text(
                          'Error loading data: ${snapshot.error}',
                          style: const TextStyle(color: Color(0xFFC62828)),
                        ),
                      ),
                    ],
                  ),
                )
              else if (!snapshot.hasData || snapshot.data == null)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFFB74D)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.warning_amber, color: Color(0xFFFF9800), size: 24),
                      SizedBox(width: 15),
                      Expanded(
                        child: Text(
                          'No data available',
                          style: TextStyle(color: Color(0xFFE65100)),
                        ),
                      ),
                    ],
                  ),
                )
              else
                _buildDataList(type, snapshot.data!),
            ],
          ),
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _fetchListData(String type, String schoolId) async {
    switch (type) {
      case 'students':
        return await _adminApiService.fetchSchoolStudents(schoolId);
      case 'teachers':
        return await _adminApiService.fetchSchoolTeachers(schoolId);
      case 'buses':
        return await _adminApiService.fetchSchoolBuses(schoolId);
      default:
        return null;
    }
  }

  Widget _buildDataList(String type, Map<String, dynamic> data) {
    final items = data[type] as List? ?? [];
    
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFE3F2FD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2196F3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, color: Color(0xFF2196F3), size: 24),
            SizedBox(width: 15),
            Expanded(
              child: Text(
                'No items found for this school',
                style: TextStyle(color: Color(0xFF1976D2)),
              ),
            ),
          ],
        ),
      );
    }

    // Sort items if type is students
    if (type == 'students') {
      items.sort((a, b) {
        final idA = (a['student_id'] ?? '').toString();
        final idB = (b['student_id'] ?? '').toString();
        return idA.compareTo(idB); // Alphanumeric sort
      });
    } else if (type == 'teachers') {
      items.sort((a, b) {
        final idA = (a['employee_no'] ?? '').toString();
        final idB = (b['employee_no'] ?? '').toString();
        return idA.compareTo(idB); // Alphanumeric sort
      });
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildDetailListItem(type, item);
      },
    );
  }

  Widget _buildDetailListItem(String type, Map<String, dynamic> item) {
    String title = '';
    String subtitle = '';
    String trailing = '';

    switch (type) {
      case 'students':
        title = item['student_name'] ?? 'Unknown';
        subtitle = 'Class: ${item['applying_class'] ?? 'N/A'} | Section: ${item['section'] ?? 'N/A'}';
        trailing = item['student_id'] ?? '';
        break;
      case 'teachers':
        title = item['full_name'] ?? '${item['first_name'] ?? ''} ${item['last_name'] ?? ''}'.trim();
        subtitle = 'Dept: ${item['department'] ?? 'N/A'}';
        trailing = item['employee_no'] ?? '';
        break;
      case 'buses':
        title = 'Bus ${item['bus_number'] ?? 'N/A'}';
        subtitle = 'Driver: ${item['driver_name'] ?? 'N/A'} | Route: ${item['route'] ?? 'N/A'}';
        trailing = 'Capacity: ${item['capacity'] ?? 0}';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFe9ecef)),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.05),
            offset: Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF666666),
                  ),
                ),
              ],
            ),
          ),
          if (trailing.isNotEmpty)
            Text(
              trailing,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF999999),
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSchoolOverview(School school) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with back button
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _currentView = ContentView.dashboard),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      school.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF333333),
                      ),
                    ),
                    Text(
                      school.location,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF666666),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),

          // School Stats Grid
          LayoutBuilder(
            builder: (context, constraints) {
              int crossAxisCount = constraints.maxWidth > 800 ? 4 : 2;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: 1.5,
                children: [
                  _buildClickableStatCard(
                    '👥',
                    school.students.toString(),
                    'Students',
                    const Color(0xFF007bff),
                    () => setState(() => _currentView = ContentView.detailStudents),
                  ),
                  _buildClickableStatCard(
                    '👨‍🏫',
                    school.teachers.toString(),
                    'Teachers',
                    const Color(0xFF28a745),
                    () => setState(() => _currentView = ContentView.detailTeachers),
                  ),
                  _buildClickableStatCard(
                    '🚌',
                    school.buses.toString(),
                    'Buses',
                    const Color(0xFFFFC107),
                    () => setState(() => _currentView = ContentView.detailBuses),
                  ),
                  _buildStatCard('📊', school.status.toUpperCase(), 'Status', const Color(0xFF17a2b8)),
                ],
              );
            },
          ),

          const SizedBox(height: 30),

          // School Information Card
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFe9ecef)),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.1),
                  offset: Offset(0, 2),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'School Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 20),
                _buildInfoRow('School ID', school.id),
                _buildInfoRow('Principal', school.principal),
                _buildInfoRow('Established', school.established),
                _buildInfoRow('License Status', school.licenseStatus),
                _buildInfoRow('License Expiry', school.licenseExpiry),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // Information Message
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF2196F3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF2196F3), size: 24),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Detailed Management',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1976D2),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'To view and manage detailed lists of students, teachers, buses, and other resources, please access the school\'s dedicated management portal.',
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFe9ecef)),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            offset: Offset(0, 2),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(icon, style: TextStyle(fontSize: 32, color: color)),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF333333),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF666666),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClickableStatCard(String icon, String value, String label, Color color, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFe9ecef)),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.1),
                offset: Offset(0, 2),
                blurRadius: 10,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(icon, style: TextStyle(fontSize: 32, color: color)),
              const SizedBox(height: 10),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF666666),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Click to view',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF999999),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF666666),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF333333),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
