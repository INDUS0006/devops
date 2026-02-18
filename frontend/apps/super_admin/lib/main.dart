import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:core/api/api_service.dart';
import 'package:main_login/main.dart' as main_login;
import 'admin-schools.dart' as schools;
import 'admin-revenue.dart' as revenue;
import 'admin-billing.dart' as billing;
import 'admin-add-school.dart' as add_school;
import 'admin-school-details.dart' as school_details;
import 'admin-school-management.dart' as school_management;
import 'admin-support-requests.dart' as support_requests;
import 'services/admin_api_service.dart';
import 'widgets/sidebar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize ApiService to load stored tokens and handle token refresh
  await ApiService().initialize();
  
  runApp(const AdminDashboardApp());
}

// --- Data Models ---

class School {
  final String id;
  final String name;
  final String location;
  final String status;
  final int students;
  final int teachers;
  final String licenseExpiry;
  final String revenue;
  final String photo; // Avatar initials

  School({
    required this.id,
    required this.name,
    required this.location,
    required this.status,
    required this.students,
    required this.teachers,
    required this.licenseExpiry,
    required this.revenue,
    required this.photo,
  });

  factory School.fromMap(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>?;
    return School(
      id: json['school_id']?.toString() ?? json['id']?.toString() ?? '',
      name: json['school_name'] as String? ?? json['name'] as String? ?? 'Unknown School',
      location: json['location'] as String? ?? 'Unknown Location',
      status: json['status'] as String? ?? 'active',
      students: stats != null ? (stats['total_students'] as int? ?? 0) : 0,
      teachers: stats != null ? (stats['total_teachers'] as int? ?? 0) : 0,
       // License expiry might not be in the basic list response, default to TBD
      licenseExpiry: json['license_expiry'] as String? ?? 'TBD',
      // Revenue might not be in basic list, default to 0
      revenue: json['revenue'] != null ? '\$${json['revenue']}' : '\$0', 
      photo: (json['school_name'] as String? ?? 'S').substring(0, 1).toUpperCase(),
    );
  }
}

// --- Mock Data Removed ---
// Empty lists as placeholders/defaults
List<School> _cachedSchools = [];
Map<String, dynamic> _cachedStats = {};

// --- Styles/Colors Map (for status-based coloring) ---

Map<String, Color> getStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'active':
      return {
        'text': const Color(0xFF28a745),
        'background': const Color(0x1A28a745),
      };
    case 'pending':
      return {
        'text': const Color(0xFFFFC107),
        'background': const Color(0x1AFFC107),
      };
    case 'expired':
      return {
        'text': const Color(0xFFdc3545),
        'background': const Color(0x1Adc3545),
      };
    default:
      return {
        'text': const Color(0xFF333333),
        'background': const Color(0xFFf8f9fa),
      };
  }
}

// --- Main App Widget ---

class AdminDashboardApp extends StatelessWidget {
  const AdminDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Admin Dashboard - School Management System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFf8f9fa),
        textTheme: GoogleFonts.interTextTheme(
          Theme.of(context).textTheme,
        ),
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.blue)
            .copyWith(
              secondary: const Color(0xFF007bff),
              surface: const Color(0xFFf8f9fa),
            ),
      ),
      home: const AdminDashboardScreen(),
    );
  }
}

// --- Dashboard View State Management ---
enum DashboardView { dashboard, schoolsList }

// --- Dashboard Screen (Stateful for responsiveness) ---

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  DashboardView _currentView = DashboardView.dashboard;
  final AdminApiService _adminApiService = AdminApiService();
  
  Map<String, dynamic> dashboardStats = {
    'schools': 0,
    'students': 0,
    'teachers': 0,
    'buses': 0,
    'revenue': 0,
    'licenses': 0,
  };
  List<School> recentSchools = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => isLoading = true);
    
    try {
      final stats = await _adminApiService.fetchDashboardStats();
      final schoolsData = await _adminApiService.fetchSchools();
      
      final List<School> schools = schoolsData.map((data) {
        if (data is Map<String, dynamic>) {
          return School.fromMap(data);
        }
        return School.fromMap({});
      }).toList();

      if (mounted) {
        setState(() {
          dashboardStats = stats;
          recentSchools = schools;
          _cachedSchools = schools; // Cache for other views
          isLoading = false;
        });
      }
    } catch (e) {
      print("Error loading dashboard data: $e");
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _navigateTo(DashboardView view) {
    setState(() {
      _currentView = view;
    });
  }

  Widget _buildCurrentBody(bool isLargeScreen) {
    switch (_currentView) {
      case DashboardView.dashboard:
        return isLoading 
            ? const Center(child: CircularProgressIndicator()) 
            : DashboardBody(stats: dashboardStats, schools: recentSchools);
      case DashboardView.schoolsList:
        return SchoolsListView(
          onBack: () => _navigateTo(DashboardView.dashboard),
          schools: _cachedSchools,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLargeScreen = context.isLargeScreen;

    return Scaffold(
      body: Row(
        children: [
          if (isLargeScreen) const Sidebar(),
          Expanded(
            child: Column(
              children: [
                if (!isLargeScreen)
                  MobileHeader(
                    currentView: _currentView,
                    onBack: () => _navigateTo(DashboardView.dashboard),
                  ),
                if (isLargeScreen)
                  Header(
                    currentView: _currentView,
                    onBack: () => _navigateTo(DashboardView.dashboard),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isLargeScreen ? 30.0 : 15.0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: MediaQuery.of(context).size.height - 200,
                      ),
                      child: _buildCurrentBody(isLargeScreen),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      drawer: isLargeScreen ? null : const Sidebar(),
    );
  }
}

// --- Dashboard Body Widget ---
class DashboardBody extends StatelessWidget {
  final Map<String, dynamic> stats;
  final List<School> schools;

  const DashboardBody({super.key, required this.stats, required this.schools});

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_AdminDashboardScreenState>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatsGrid(stats: stats), // Pass stats here
        const SizedBox(height: 30),
        LicensedSchoolsSection(
          onViewAll: () => state?._navigateTo(DashboardView.schoolsList),
          schools: schools, // Pass data here
        ),

      ],
    );
  }
}



class Header extends StatelessWidget {
  final DashboardView currentView;
  final VoidCallback onBack;

  const Header({super.key, required this.currentView, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final isDetailView = currentView != DashboardView.dashboard;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 30),
      margin: const EdgeInsets.only(bottom: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            offset: Offset(0, 2),
            blurRadius: 10,
          ),
        ],
        border: Border.all(color: const Color(0xFFe9ecef)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            isDetailView ? 'Schools List' : 'Admin Dashboard',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          Row(
            children: [
              const UserInfo(),
              const SizedBox(width: 15),
              ElevatedButton.icon(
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
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFdc3545),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
              ),
              if (isDetailView) ...[
                const SizedBox(width: 15),
                ElevatedButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('Back to Dashboard'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6c757d),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class MobileHeader extends StatelessWidget {
  final DashboardView currentView;
  final VoidCallback onBack;

  const MobileHeader({
    super.key,
    required this.currentView,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isDetailView = currentView != DashboardView.dashboard;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            offset: Offset(0, 2),
            blurRadius: 5,
          ),
        ],
        border: Border.all(color: const Color(0xFFe9ecef)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          isDetailView
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onBack,
                  tooltip: 'Back',
                )
              : IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () {
                    Scaffold.of(context).openDrawer();
                  },
                  tooltip: 'Menu',
                ),
          Expanded(
            child: Text(
              isDetailView ? 'Schools List' : 'Admin Dashboard',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF333333),
              ),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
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
            tooltip: 'Logout',
            color: const Color(0xFFdc3545),
          ),
          if (isDetailView)
             IconButton(
               icon: const Icon(Icons.arrow_back),
               onPressed: onBack,
             ),
        ],
      ),
    );
  }
}

class UserInfo extends StatelessWidget {
  const UserInfo({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22.5),
            gradient: const LinearGradient(
              colors: [Color(0xFF007bff), Color(0xFF0056b3)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Center(
            child: Text(
              'A',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 15),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Admin User',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            Text(
              'System Administrator',
              style: TextStyle(fontSize: 12, color: Color(0xFF666666)),
            ),
          ],
        ),
      ],
    );
  }
}

// --- Stats Grid Widget ---

class StatsGrid extends StatelessWidget {
  final Map<String, dynamic> stats;

  const StatsGrid({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> statsData = [
      {
        'label': 'Total Schools',
        'number': stats['schools'].toString(),
        'icon': '🏫',
        'color': const Color(0xFF007bff),
        'description': 'Click to manage licensed schools',
        'section': 'schools',
      },
      {
        'label': 'Total Students',
        'number': stats['students'].toString(),
        'icon': '👥',
        'color': const Color(0xFF28a745),
        'description': 'Across all licensed schools',
        'section': 'students',
      },
      {
        'label': 'Total Teachers',
        'number': stats['teachers'].toString(),
        'icon': '👨‍🏫',
        'color': const Color(0xFFFFC107),
        'description': 'Across all licensed schools',
        'section': 'teachers',
      },
      {
        'label': 'Total Buses',
        'number': stats['buses'].toString(),
        'icon': '🚌',
        'color': const Color(0xFF17a2b8),
        'description': 'Transportation fleet',
        'section': 'buses',
      },
      {
        'label': 'Total Revenue',
        'number': '\$${stats['revenue']}', // Assuming revenue is int
        'icon': '💰',
        'color': const Color(0xFF6f42c1),
        'description': 'Annual license revenue',
        'section': 'revenue',
      },
      {
        'label': 'Active Licenses',
        'number': stats['licenses'].toString(),
        'icon': '📋',
        'color': const Color(0xFFfd7e14),
        'description': 'Valid school licenses',
        'section': 'licenses',
      },
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        int crossAxisCount;
        double childAspectRatio;
        
        if (screenWidth > 1200) {
          crossAxisCount = 6;
          childAspectRatio = 1.15;
        } else if (screenWidth > 900) {
          crossAxisCount = 4;
          childAspectRatio = 1.15;
        } else if (screenWidth > 600) {
          crossAxisCount = 3;
          childAspectRatio = 1.2;
        } else {
          crossAxisCount = 2;
          childAspectRatio = 1.3;
        }
        
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: childAspectRatio,
            crossAxisSpacing: 18,
            mainAxisSpacing: 18,
          ),
          itemCount: statsData.length,
          itemBuilder: (context, index) {
        final stat = statsData[index];
        return StatCard(
          label: stat['label'],
          number: stat['number'],
          icon: stat['icon'],
          color: stat['color'],
          description: stat['description'],
          onTap: () {
            final section = stat['section'] as String;
            final state = context.findAncestorStateOfType<_AdminDashboardScreenState>();
            if (state != null) {
              switch (section) {
                case 'schools':
                  state._navigateTo(DashboardView.schoolsList);
                  break;
                case 'students':
                  // Navigate to SchoolDashboard with students view
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const school_management.SchoolDashboard(
                        initialView: school_management.ContentView.detailStudents,
                      ),
                    ),
                  );
                  break;
                case 'teachers':
                  // Navigate to SchoolDashboard with teachers view
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const school_management.SchoolDashboard(
                        initialView: school_management.ContentView.detailTeachers,
                      ),
                    ),
                  );
                  break;
                case 'buses':
                  // Navigate to SchoolDashboard with buses view
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const school_management.SchoolDashboard(
                        initialView: school_management.ContentView.detailBuses,
                      ),
                    ),
                  );
                  break;
                case 'revenue':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const revenue.RevenueDashboard(),
                    ),
                  );
                  break;
                case 'licenses':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const school_management.SchoolDashboard(),
                    ),
                  );
                  break;
              }
            }
          },
        );
      },
    );
      },
    );
  }
}

class StatCard extends StatefulWidget {
  final String label;
  final String number;
  final String icon;
  final Color color;
  final String description;
  final VoidCallback onTap;

  const StatCard({
    super.key,
    required this.label,
    required this.number,
    required this.icon,
    required this.color,
    required this.description,
    required this.onTap,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    final List<BoxShadow> boxShadows = _isHovering
        ? [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.35),
              offset: const Offset(0, 8),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ]
        : [
            const BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.1),
              offset: Offset(0, 2),
              blurRadius: 10,
              spreadRadius: 0,
            ),
          ];

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(15),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          margin: EdgeInsets.zero,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: _isHovering ? widget.color : const Color(0xFFe9ecef),
              width: _isHovering ? 2 : 1,
            ),
            boxShadow: boxShadows,
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.icon,
                style: TextStyle(fontSize: 32, color: widget.color),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.number,
                  style: GoogleFonts.inter(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF333333),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                widget.label,
                style: const TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                widget.description,
                style: const TextStyle(color: Color(0xFF888888), fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Licensed Schools Section ---

class LicensedSchoolsSection extends StatefulWidget {
  final VoidCallback onViewAll;
  final List<School> schools;

  const LicensedSchoolsSection({super.key, required this.onViewAll, required this.schools});

  @override
  State<LicensedSchoolsSection> createState() => _LicensedSchoolsSectionState();
}

class _LicensedSchoolsSectionState extends State<LicensedSchoolsSection> {
  String _selectedStatus = 'All';

  void _showSchoolDetails(BuildContext context, School school) {
    // Convert main.dart School model to admin-schools.dart School model
    final targetSchool = schools.School(
      id: school.id,
      name: school.name,
      location: school.location,
      students: school.students,
      teachers: school.teachers,
      buses: 0, // Not available in dashboard summary
      status: school.status,
      licenseExpiry: school.licenseExpiry,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => school_details.SchoolDetailsScreen(school: targetSchool),
      ),
    );
  }

  List<School> get _filteredSchools {
    List<School> schools = widget.schools.take(5).toList();

    if (_selectedStatus == 'All') {
      return schools;
    }

    return schools
        .where((s) => s.status.toLowerCase() == _selectedStatus.toLowerCase())
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final schoolsToShow = _filteredSchools;

    return SectionCard(
      title: '🏫 Licensed Schools',
      actions: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          
          if (isMobile) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const add_school.AddSchoolScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add School'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF28a745),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFf8f9fa),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFe9ecef)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedStatus,
                      isExpanded: true,
                      items: const ['All', 'Active', 'Pending', 'Expired']
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(
                                status,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            _selectedStatus = newValue;
                          });
                        }
                      },
                      icon: const Icon(
                        Icons.filter_list,
                        size: 16,
                        color: Color(0xFF007bff),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: widget.onViewAll,
                  icon: const Text('View All'),
                  label: const Icon(Icons.arrow_forward, size: 16),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007bff),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            );
          } else {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const add_school.AddSchoolScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add School'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF28a745),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
                const SizedBox(width: 15),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFf8f9fa),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFe9ecef)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedStatus,
                      items: const ['All', 'Active', 'Pending', 'Expired']
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(
                                status,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          setState(() {
                            _selectedStatus = newValue;
                          });
                        }
                      },
                      icon: const Icon(
                        Icons.filter_list,
                        size: 16,
                        color: Color(0xFF007bff),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                ElevatedButton.icon(
                  onPressed: widget.onViewAll,
                  icon: const Text('View All'),
                  label: const Icon(Icons.arrow_forward, size: 16),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF007bff),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            );
          }
        },
      ),
      child: Column(
        children: [
          if (schoolsToShow.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20.0),
              child: Center(
                child: Text(
                  'No schools match this status on the overview.',
                  style: TextStyle(color: Color(0xFF6c757d)),
                ),
              ),
            ),
          ...schoolsToShow.map(
            (school) => SchoolItem(
              school: school,
              onTap: () => _showSchoolDetails(context, school),
            ),
          ),
        ],
      ),
    );
  }
}

class SchoolsListView extends StatefulWidget {
  final VoidCallback onBack;
  final List<School> schools;

  const SchoolsListView({super.key, required this.onBack, required this.schools});

  @override
  State<SchoolsListView> createState() => _SchoolsListViewState();
}

class _SchoolsListViewState extends State<SchoolsListView> {
  String _searchQuery = '';
  String? _selectedStatus;
  final double _mobileBreakpoint = 600;

  List<School> get _filteredSchools {
    List<School> list = widget.schools;

    if (_searchQuery.isNotEmpty) {
      list = list
          .where(
            (school) =>
                school.name.toLowerCase().contains(_searchQuery.toLowerCase()),
          )
          .toList();
    }

    if (_selectedStatus != null && _selectedStatus != 'All') {
      list = list
          .where((school) => school.status == _selectedStatus!.toLowerCase())
          .toList();
    }

    return list;
  }

  void _showSchoolDetails(BuildContext context, School school) {
    // Convert main.dart School model to admin-schools.dart School model
    final targetSchool = schools.School(
      id: school.id,
      name: school.name,
      location: school.location,
      students: school.students,
      teachers: school.teachers,
      buses: 0, // Not available in dashboard summary
      status: school.status,
      licenseExpiry: school.licenseExpiry,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => school_details.SchoolDetailsScreen(school: targetSchool),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search schools by name...',
        prefixIcon: const Icon(Icons.search, color: Color(0xFF007bff)),
        contentPadding: const EdgeInsets.all(15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFe9ecef)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF007bff), width: 2),
        ),
      ),
    );
  }

  Widget _buildFilterDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFf8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFe9ecef)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatus ?? 'All',
          items: ['All', 'Active', 'Pending', 'Expired']
              .map(
                (status) =>
                    DropdownMenuItem(value: status, child: Text(status)),
              )
              .toList(),
          onChanged: (String? newValue) {
            setState(() {
              _selectedStatus = newValue;
            });
          },
          style: const TextStyle(fontSize: 14, color: Color(0xFF333333)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < _mobileBreakpoint;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!context.isLargeScreen) const SizedBox(height: 20),
        SectionCard(
          title: '🏫 All Licensed Schools (${_filteredSchools.length})',
          actions: ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const add_school.AddSchoolScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add School'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF28a745),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSearchField(),
                        const SizedBox(height: 15),
                        _buildFilterDropdown(),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: _buildSearchField()),
                        const SizedBox(width: 20),
                        _buildFilterDropdown(),
                      ],
                    ),
              const SizedBox(height: 20),
              ..._filteredSchools.map(
                (school) => SchoolItem(
                  school: school,
                  onTap: () => _showSchoolDetails(context, school),
                ),
              ),
              if (_filteredSchools.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Center(
                    child: Text(
                      'No schools match your search criteria.',
                      style: TextStyle(color: Color(0xFF6c757d)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class SchoolItem extends StatefulWidget {
  final School school;
  final VoidCallback onTap;

  const SchoolItem({super.key, required this.school, required this.onTap});

  @override
  State<SchoolItem> createState() => _SchoolItemState();
}

class _SchoolItemState extends State<SchoolItem> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    final statusColors = getStatusColor(widget.school.status);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: _isHovering
                  ? const Color(0xFFe9ecef)
                  : const Color(0xFFf8f9fa),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _isHovering
                    ? const Color(0xFFced4da)
                    : const Color(0xFFe9ecef),
                width: 1,
              ),
              boxShadow: _isHovering
                  ? [
                      BoxShadow(
                        color: const Color(0xFF007bff).withValues(alpha: 0.1),
                        offset: const Offset(0, 4),
                        blurRadius: 10,
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF007bff), Color(0xFF0056b3)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.school.photo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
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
                        widget.school.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${widget.school.location} • ${widget.school.students.toString()} students',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xCC333333),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  margin: const EdgeInsets.only(right: 15),
                  decoration: BoxDecoration(
                    color: statusColors['background'],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.school.status.substring(0, 1).toUpperCase() +
                        widget.school.status.substring(1),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: statusColors['text'],
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: Color(0xFF6c757d),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}



class SectionCard extends StatelessWidget {
  final String title;
  final Widget actions;
  final Widget child;

  const SectionCard({
    super.key,
    required this.title,
    required this.actions,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            offset: Offset(0, 2),
            blurRadius: 10,
          ),
        ],
        border: Border.all(color: const Color(0xFFe9ecef)),
      ),
      padding: const EdgeInsets.all(25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
              actions,
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

extension on BuildContext {
  bool get isLargeScreen {
    return MediaQuery.of(this).size.width > 768;
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
