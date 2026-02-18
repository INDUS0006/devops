import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'main.dart' as main_dashboard;
import 'admin-schools.dart' as schools;
import 'admin-revenue.dart' as revenue;
import 'admin-billing.dart' as billing;
import 'admin-add-school.dart' as add_school;
import 'admin-schools.dart' show School;
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'admin-school-management.dart' as school_management;
import 'widgets/sidebar.dart' as sidebar_widget;

void main() {
  runApp(const SchoolManagementApp());
}

class SchoolManagementApp extends StatelessWidget {
  const SchoolManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'School Management System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF8F9FA), // Light gray bg
        fontFamily: 'Segoe UI',
        useMaterial3: true,
      ),
      home: const SchoolDetailsScreen(),
    );
  }
}

// --- 1. MAIN SCREEN ---
class SchoolDetailsScreen extends StatefulWidget {
  final School? school;
  const SchoolDetailsScreen({super.key, this.school});

  @override
  State<SchoolDetailsScreen> createState() => _SchoolDetailsScreenState();
}

class _SchoolDetailsScreenState extends State<SchoolDetailsScreen> {
  School? _school;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _school = widget.school;
    if (_school != null) {
      _fetchLatestDetails();
    }
  }

  Future<void> _fetchLatestDetails() async {
    setState(() => _isLoading = true);
    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.get(
        Endpoints.adminSchoolDetails.replaceAll('{id}', _school!.id),
      );
      if (response.success && response.data != null) {
        setState(() {
          _school = School.fromJson(response.data);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_school == null) {
      return const Scaffold(body: Center(child: Text("No school selected")));
    }
    final school = _school!;

    // Responsive Layout Builder
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 1000;

        return Scaffold(
          appBar: !isDesktop
              ? AppBar(
                  title: Text(school.name),
                  backgroundColor: Colors.white,
                  elevation: 1,
                  iconTheme: const IconThemeData(color: Colors.black),
                  titleTextStyle: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                )
              : null,
          drawer: !isDesktop ? const Drawer(child: sidebar_widget.Sidebar(initialActiveSection: 'schools')) : null,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sidebar (Visible on Desktop)
              if (isDesktop)
                const sidebar_widget.Sidebar(initialActiveSection: 'schools'),
              // Main Scrollable Content
              Expanded(
                child: _isLoading && _school == null
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(30),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Top Header (Navigation & User Profile)
                            TopHeader(schoolName: school.name),
                            const SizedBox(height: 30),

                            // 2. School Identity Card (Top Banner)
                            SchoolIdentityCard(school: school),
                            const SizedBox(height: 30),

                            if (_isLoading)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 20),
                                child: LinearProgressIndicator(),
                              ),

                      // 3. Content Grid

                      // Responsive layout based on screen width
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isMobile = constraints.maxWidth < 800;
                          
                          if (isMobile) {
                            // Stack all sections vertically on mobile
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildNotificationsSection(context),
                                const SizedBox(height: 20),
                                _buildAdmissionsSection(context),
                                const SizedBox(height: 20),
                                _buildDepartmentsSection(context),
                                const SizedBox(height: 20),
                                _buildExtracurricularsSection(context),
                                const SizedBox(height: 20),
                                _buildFeeStructureSection(context),
                                const SizedBox(height: 20),
                                _buildBusRoutesSection(context),
                                const SizedBox(height: 20),
                                _buildPhotoGallerySection(context),
                                const SizedBox(height: 20),
                                _buildAwardsSection(context),
                                const SizedBox(height: 20),
                                _buildEventsAndCalendarSection(context),
                                const SizedBox(height: 20),
                                _buildCampusLifeSection(context),
                                const SizedBox(height: 20),
                                _buildRTIActSection(context),
                              ],
                            );
                          } else {
                            // Desktop layout with rows
                            return Column(
                              children: [
                                // ROW A: Notifications & Admissions
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _buildNotificationsSection(context)),
                                    const SizedBox(width: 30),
                                    Expanded(child: _buildAdmissionsSection(context)),
                                  ],
                                ),
                                const SizedBox(height: 30),

                                // ROW B: Academics (Departments) & Activities
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 2, child: _buildDepartmentsSection(context)),
                                    const SizedBox(width: 30),
                                    Expanded(
                                      flex: 1,
                                      child: _buildExtracurricularsSection(context),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 30),

                                // ROW C: Logistics (Fees & Bus Routes)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _buildFeeStructureSection(context)),
                                    const SizedBox(width: 30),
                                    Expanded(child: _buildBusRoutesSection(context)),
                                  ],
                                ),
                                const SizedBox(height: 30),

                                // ROW D: Media (Gallery & Awards)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 2, child: _buildPhotoGallerySection(context)),
                                    const SizedBox(width: 30),
                                    Expanded(flex: 1, child: _buildAwardsSection(context)),
                                  ],
                                ),
                                const SizedBox(height: 30),

                                // ROW E: Events & Calendar
                                _buildEventsAndCalendarSection(context),
                                const SizedBox(height: 30),

                                // ROW F: Footer Info (Campus Life & RTI)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _buildCampusLifeSection(context)),
                                    const SizedBox(width: 30),
                                    Expanded(child: _buildRTIActSection(context)),
                                  ],
                                ),
                              ],
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 50), // Bottom padding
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

  // --- SECTION WIDGET BUILDERS (Updated Font Sizes) ---

  Widget _buildNotificationsSection(BuildContext context) {
    final summary = _school?.dashboardSummary;
    final notices = summary?['notifications'] as List? ?? [];
    final displayedNotices = notices.take(3).toList(); // Show only first 3

    return ContentCard(
      title: "Notifications",
      icon: Icons.notifications_active,
      onViewAll: notices.length > 3 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Notifications",
            icon: Icons.notifications_active,
            items: notices.map((notice) {
              return _buildNotificationItem(
                notice['title'] ?? 'Notice',
                notice['description'] ?? '',
                notice['date'] ?? '',
                isAlert: notice['priority'] == 'high',
              );
            }).toList(),
          ),
        );
      } : null,
      child: notices.isEmpty
          ? const Center(child: Padding(
              padding: EdgeInsets.all(20.0),
              child: Text("No new notifications", style: TextStyle(color: Colors.grey)),
            ))
          : Column(
              children: displayedNotices.map((notice) {
                return _buildNotificationItem(
                  notice['title'] ?? 'Notice',
                  notice['description'] ?? '',
                  notice['date'] ?? '',
                  isAlert: notice['priority'] == 'high',
                );
              }).toList(),
            ),
    );
  }

  Widget _buildAdmissionsSection(BuildContext context) {
    final summary = _school?.dashboardSummary?['admissions'] as Map<String, dynamic>?;
    final hasStatus = summary?['status'] != null;
    final hasYear = summary?['academic_year'] != null;
    final hasDeadline = summary?['application_deadline'] != null;
    final hasExam = summary?['entrance_exam'] != null;
    
    return ContentCard(
      title: "Admissions",
      icon: Icons.assignment_ind,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasStatus || hasYear)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F2FD), // Light Blue
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF90CAF9)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasStatus)
                    Text(
                      "Status: ${summary!['status']}",
                      style: const TextStyle(
                        color: Color(0xFF0D47A1),
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  if (hasStatus && hasYear) const SizedBox(height: 8),
                  if (hasYear)
                    Text(
                      "Academic Year ${summary!['academic_year']}",
                      style: const TextStyle(fontSize: 16),
                    ),
                ],
              ),
            ),
          if (hasStatus || hasYear) const SizedBox(height: 20),
          _buildDetailRow("Total Applications", "${summary?['total_applications'] ?? 0}"),
          _buildDetailRow("Pending Review", "${summary?['pending'] ?? 0}"),
          if (hasDeadline)
            _buildDetailRow("Application Deadline", summary!['application_deadline']),
          if (hasExam)
            _buildDetailRow("Entrance Exam", summary!['entrance_exam']),
        ],
      ),
    );
  }

  Widget _buildDepartmentsSection(BuildContext context) {
    final summary = _school?.dashboardSummary;
    final departments = summary?['departments'] as List? ?? [];
    final totalCount = summary?['total_departments'] ?? departments.length;
    final displayedDepartments = departments.take(4).toList(); // Show only first 4

    return ContentCard(
      title: "Departments ($totalCount)",
      icon: Icons.category,
      onViewAll: departments.length > 4 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Departments ($totalCount)",
            icon: Icons.category,
            items: departments.map((dept) {
              return _buildChip(
                dept['name'] ?? 'Department',
                Icons.business,
              );
            }).toList(),
          ),
        );
      } : null,
      child: departments.isEmpty
          ? const Center(child: Text("No departments assigned", style: TextStyle(color: Colors.grey)))
          : Wrap(
              spacing: 12,
              runSpacing: 12,
              children: displayedDepartments.map((dept) {
                return _buildChip(
                  dept['name'] ?? 'Department',
                  Icons.business, // Default icon for departments
                );
              }).toList(),
            ),
    );
  }

  Widget _buildExtracurricularsSection(BuildContext context) {
    final activities = _school?.dashboardSummary?['extracurriculars'] as List? ?? [];
    final displayedActivities = activities.take(4).toList(); // Show only first 4

    return ContentCard(
      title: "Extracurriculars",
      icon: Icons.sports_handball,
      onViewAll: activities.length > 4 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Extracurricular Activities",
            icon: Icons.sports_handball,
            items: activities.map((activity) => _buildBulletItem(activity)).toList(),
          ),
        );
      } : null,
      child: activities.isEmpty
          ? const Center(child: Text("No activities registered", style: TextStyle(color: Colors.grey)))
          : Column(
              children: displayedActivities.map((activity) => _buildBulletItem(activity)).toList(),
            ),
    );
  }

  Widget _buildFeeStructureSection(BuildContext context) {
    final summary = _school?.dashboardSummary;
    final fees = summary?['fee_structure'] as List? ?? [];
    final displayedFees = fees.take(3).toList(); // Show only first 3

    return ContentCard(
      title: "Fee Structure",
      icon: Icons.attach_money,
      onViewAll: fees.length > 3 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "Complete Fee Structure",
            icon: Icons.attach_money,
            items: [
              Table(
                border: TableBorder.all(color: const Color(0xFFE9ECEF)),
                columnWidths: const {0: FlexColumnWidth(1), 1: FlexColumnWidth(1)},
                children: [
                  const TableRow(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(15),
                        child: Text(
                          "Grade",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(15),
                        child: Text(
                          "Annual Fee",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                  ...fees.map((fee) {
                    return TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(15),
                          child: Text(fee['grade'] ?? 'N/A', style: const TextStyle(fontSize: 15)),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(15),
                          child: Text(fee['amount'] ?? 'N/A', style: const TextStyle(fontSize: 15)),
                        ),
                      ],
                    );
                  }).toList(),
                ],
              ),
            ],
          ),
        );
      } : null,
      child: fees.isEmpty
          ? const Center(child: Text("No fee data available", style: TextStyle(color: Colors.grey)))
          : Table(
              border: TableBorder.all(color: const Color(0xFFE9ECEF)),
              columnWidths: const {0: FlexColumnWidth(1), 1: FlexColumnWidth(1)},
              children: [
                const TableRow(
                  children: [
                    Padding(
                      padding: EdgeInsets.all(15),
                      child: Text(
                        "Grade",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(15),
                      child: Text(
                        "Annual Fee",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                ...displayedFees.map((fee) {
                  return TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Text(fee['grade'] ?? 'N/A', style: const TextStyle(fontSize: 15)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Text(fee['amount'] ?? 'N/A', style: const TextStyle(fontSize: 15)),
                      ),
                    ],
                  );
                }).toList(),
              ],
            ),
    );
  }

  Widget _buildBusRoutesSection(BuildContext context) {
    final routes = _school?.dashboardSummary?['bus_routes'] as List? ?? [];
    final displayedRoutes = routes.take(3).toList(); // Show only first 3

    return ContentCard(
      title: "Bus Routes",
      icon: Icons.directions_bus,
      onViewAll: routes.length > 3 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Bus Routes",
            icon: Icons.directions_bus,
            items: routes.map((r) {
              return _buildBusRouteItem(
                context, 
                r['route'] ?? 'Route', 
                r['details'] ?? '',
                r['start_location'] ?? 'School',
                r['end_location'] ?? 'To Be Decided'
              );
            }).toList(),
          ),
        );
      } : null,
      child: routes.isEmpty
          ? const Center(child: Text("No bus routes assigned", style: TextStyle(color: Colors.grey)))
          : Column(
              children: displayedRoutes.map((r) {
                return _buildBusRouteItem(
                  context, 
                  r['route'] ?? 'Route', 
                  r['details'] ?? '',
                  r['start_location'] ?? 'School',
                  r['end_location'] ?? 'To Be Decided'
                );
              }).toList(),
            ),
    );
  }

  Widget _buildPhotoGallerySection(BuildContext context) {
    final gallery = _school?.dashboardSummary?['photo_gallery'] as List? ?? [];

    return ContentCard(
      title: "Photo Gallery",
      icon: Icons.photo_library,
      child: gallery.isEmpty
          ? const Center(child: Text("No photos available", style: TextStyle(color: Colors.grey)))
          : SizedBox(
              height: 140,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: gallery.length,
                separatorBuilder: (ctx, i) => const SizedBox(width: 15),
                itemBuilder: (ctx, i) {
                  final item = gallery[i];
                  return Container(
                    width: 200,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                      image: item['image_url'] != null
                          ? DecorationImage(
                              image: NetworkImage(item['image_url']),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: item['image_url'] == null
                        ? const Center(
                            child: Icon(Icons.image, color: Colors.white54, size: 50),
                          )
                        : null,
                  );
                },
              ),
            ),
    );
  }

  Widget _buildAwardsSection(BuildContext context) {
    final summary = _school?.dashboardSummary;
    final awards = summary?['awards'] as List? ?? [];
    final displayedAwards = awards.take(3).toList(); // Show only first 3

    return ContentCard(
      title: "Awards",
      icon: Icons.emoji_events,
      onViewAll: awards.length > 3 ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Awards",
            icon: Icons.emoji_events,
            items: awards.map((award) {
              return _buildAwardItem(
                award['title'] ?? 'Award',
                "${award['organization'] ?? 'National Board'}, ${award['year'] ?? ''}",
              );
            }).toList(),
          ),
        );
      } : null,
      child: awards.isEmpty
          ? const Center(child: Text("No awards recorded", style: TextStyle(color: Colors.grey)))
          : Column(
              children: displayedAwards.map((award) {
                return _buildAwardItem(
                  award['title'] ?? 'Award',
                  "${award['organization'] ?? 'National Board'}, ${award['year'] ?? ''}",
                );
              }).toList(),
            ),
    );
  }

  Widget _buildEventsAndCalendarSection(BuildContext context) {
    final summary = _school?.dashboardSummary;
    final events = summary?['upcoming_events'] as List? ?? [];
    final exams = summary?['upcoming_exams'] as List? ?? [];
    final displayedEvents = events.take(3).toList(); // Show only first 3
    final displayedExams = exams.take(3).toList(); // Show only first 3
    
    return ContentCard(
      title: "Events & Calendar",
      icon: Icons.calendar_month,
      onViewAll: (events.length > 3 || exams.length > 3) ? () {
        showDialog(
          context: context,
          builder: (context) => ViewAllDialog(
            title: "All Events & Exams",
            icon: Icons.calendar_month,
            items: [
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  "Upcoming Events",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              if (events.isEmpty)
                const Text("No upcoming events", style: TextStyle(color: Colors.grey))
              else
                ...events.map((e) {
                  return _buildCalendarItem(
                    e['date'] ?? 'TBD',
                    e['title'] ?? 'Event',
                    e['location'] ?? 'Main Hall',
                    e['description'] ?? 'No description available.',
                  );
                }).toList(),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  "Upcoming Exams",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
              if (exams.isEmpty)
                const Text("No upcoming exams", style: TextStyle(color: Colors.grey))
              else
                ...exams.map((e) {
                  return _buildCalendarItem(
                    e['date'] ?? 'TBD',
                    e['title'] ?? 'Exam',
                    e['subject'] ?? 'General',
                    'Subject: ${e['subject'] ?? 'General'}',
                  );
                }).toList(),
            ],
          ),
        );
      } : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 15),
                  child: Text(
                    "Upcoming Events",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
                if (events.isEmpty)
                  const Text("No upcoming events", style: TextStyle(color: Colors.grey))
                else
                  ...displayedEvents.map((e) {
                    return _buildCalendarItem(
                      e['date'] ?? 'TBD',
                      e['title'] ?? 'Event',
                      e['location'] ?? 'Main Hall',
                      e['description'] ?? 'No description available.',
                    );
                  }).toList(),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 150,
            color: Colors.grey.shade300,
            margin: const EdgeInsets.symmetric(horizontal: 20),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 15),
                  child: Text(
                    "Upcoming Exams",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
                if (exams.isEmpty)
                  const Text("No upcoming exams", style: TextStyle(color: Colors.grey))
                else
                  ...displayedExams.map((e) {
                    return _buildCalendarItem(
                      e['date'] ?? 'TBD',
                      e['title'] ?? 'Exam',
                      e['subject'] ?? 'General',
                      'Subject: ${e['subject'] ?? 'General'}',
                    );
                  }).toList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampusLifeSection(BuildContext context) {
    final summary = _school?.dashboardSummary?['campus_life'];
    
    return ContentCard(
      title: "Campus Life",
      icon: Icons.deck,
      child: Text(
        summary?['description'] ?? "Our system provides a holistic environment combining academic rigor with student well-being.",
        style: const TextStyle(
          height: 1.6,
          color: Color(0xFF555555),
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildRTIActSection(BuildContext context) {
    final rti = _school?.dashboardSummary?['rti_compliance'] as Map<String, dynamic>?;
    final docs = rti?['documents'] as List? ?? [];
    
    return ContentCard(
      title: "RTI Act Compliance",
      icon: Icons.gavel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "This institution falls under the Right to Information Act. Below are the compliance details.",
            style: TextStyle(fontSize: 15, color: Colors.grey),
          ),
          const SizedBox(height: 15),
          _buildDetailRow("Public Info Officer", rti?['officer'] ?? "N/A"),
          _buildDetailRow("Contact", rti?['contact'] ?? "N/A"),
          _buildDetailRow(
            "Appellate Authority",
            rti?['authority'] ?? "N/A",
          ),
          if (docs.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              "Compliance Documents",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            ...docs.map((doc) => _buildBulletItem("${doc['category'] ?? 'Document'}: ${doc['title'] ?? ''}")),
          ],
        ],
      ),
    );
  }

  // --- HELPER ITEM BUILDERS (With Larger Fonts) ---

  Widget _buildNotificationItem(
    String title,
    String desc,
    String time, {
    bool isAlert = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              Icons.circle,
              size: 12,
              color: isAlert ? Colors.red : Colors.orange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ), // Increased
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF555555),
                  ),
                ), // Increased
              ],
            ),
          ),
          // Detail View Action
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                time,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ), // Increased
              const SizedBox(height: 6),
              InkWell(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (context) => Dialog(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Container(
                        width: 500,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.notifications_active,
                                  color: isAlert ? Colors.red : Colors.orange,
                                  size: 28,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    title,
                                    style: GoogleFonts.poppins(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              time,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                            const Divider(height: 24),
                            Text(
                              desc,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Align(
                              alignment: Alignment.centerRight,
                              child: ElevatedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF007BFF),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                ),
                                child: const Text('Close'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                child: const Text(
                  "View",
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF007BFF),
                    fontWeight: FontWeight.bold,
                  ),
                ), // Increased
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF666666), fontSize: 15),
          ), // Increased
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
              fontSize: 16,
            ),
          ), // Increased
        ],
      ),
    );
  }

  Widget _buildChip(String label, IconData icon) {
    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 500,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: const Color(0xFF007BFF), size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  const Text(
                    "Department Information",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "This department offers comprehensive programs and courses designed to provide students with quality education and practical skills.",
                    style: TextStyle(fontSize: 16, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF007BFF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      child: Chip(
        avatar: Icon(icon, size: 18, color: const Color(0xFF007BFF)),
        label: Text(label, style: const TextStyle(fontSize: 14)),
        backgroundColor: const Color(0xFFF0F8FF),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
    );
  }

  Widget _buildBulletItem(dynamic activityData) {
    final String text = activityData is Map ? (activityData['name'] ?? 'Activity') : activityData.toString();
    final String description = activityData is Map ? (activityData['description'] ?? 'No description available.') : 'This extracurricular activity provides students with opportunities to develop skills, build teamwork, and explore their interests outside the classroom.';
    final String schedule = activityData is Map ? (activityData['schedule'] ?? 'Schedule TBD') : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.sports_handball, color: Color(0xFF007BFF), size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            text,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const Divider(height: 32),
                    const Text(
                      "Activity Details",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                    if (schedule.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        "Schedule: $schedule",
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF007BFF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.check, size: 20, color: Colors.green),
                const SizedBox(width: 10),
                Text(text, style: const TextStyle(fontSize: 15)),
              ],
            ),
            const Icon(Icons.info_outline, size: 20, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildBusRouteItem(BuildContext context, String route, String path, String startLocation, String endLocation) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.directions_bus,
                            color: Colors.orange,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            route,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      path,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                    const Divider(height: 32),
                    const Text(
                      "Route Information",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "Start: $startLocation\nEnd: $endLocation\n\nThis bus route provides safe and reliable transportation for students.",
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Opening map for $route')),
                            );
                          },
                          icon: const Icon(Icons.map),
                          label: const Text('View on Map'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF007BFF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Icon(
                Icons.directions_bus,
                color: Colors.orange,
                size: 22,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    route,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    path,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildAwardItem(String title, String issuer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emoji_events,
                          color: Colors.amber,
                          size: 32,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      issuer,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                    const Divider(height: 32),
                    const Text(
                      "This award recognizes outstanding achievement and excellence.",
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF007BFF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Row(
          children: [
            const Icon(Icons.emoji_events, color: Colors.amber, size: 28),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ), // Increased
                  Text(
                    issuer,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ), // Increased
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarItem(String date, String event, String location, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF007BFF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            date,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            event,
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 20, color: Colors.grey),
                        const SizedBox(width: 8),
                        Text(
                          location,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 32),
                    const Text(
                      "Event Details",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF007BFF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF007BFF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                date,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    location,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF007BFF), size: 20),
          ],
        ),
      ),
    );
  }
}

// --- 2. TOP HEADER WIDGET ---
class TopHeader extends StatelessWidget {
  final String schoolName;
  const TopHeader({super.key, required this.schoolName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9ECEF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            schoolName,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Color(0xFF333333),
            ),
          ),
          Row(
            children: [
              // User Profile
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE9ECEF)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(0xFF007BFF),
                      child: Text(
                        "A",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ), // Increased
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          "Admin User",
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ), // Increased
                        Text(
                          "Administrator",
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ), // Increased
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              // Buttons
              _headerButton(context, "Back to Schools", true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerButton(BuildContext context, String text, bool dark) {
    return ElevatedButton.icon(
      onPressed: () {
        // Navigate back to schools list
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          // Fallback if no history
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
               // Navigate to main dashboard which has the schools list
              builder: (context) => const main_dashboard.AdminDashboardApp(),
            ),
          );
        }
      },
      icon: const Icon(Icons.arrow_back, size: 18),
      label: Text(text, style: const TextStyle(fontSize: 15)), // Increased
      style: ElevatedButton.styleFrom(
        backgroundColor: dark
            ? const Color(0xFF555555)
            : const Color(0xFFF8F9FA),
        foregroundColor: dark ? Colors.white : const Color(0xFF555555),
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ), // Larger
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }
}

// --- 3. SCHOOL IDENTITY CARD ---
class SchoolIdentityCard extends StatelessWidget {
  final School school;
  const SchoolIdentityCard({super.key, required this.school});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30), // Increased padding
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9ECEF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 80, // Larger Logo
            height: 80,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF007BFF), Color(0xFF0056B3)],
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              school.name.isNotEmpty ? school.name.substring(0, 1).toUpperCase() : "?",
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 28,
              ),
            ),
          ),
          const SizedBox(width: 25),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  school.name,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "${school.location} • ${school.principal ?? 'No Principal'}",
                  style: const TextStyle(color: Color(0xFF6C757D), fontSize: 16),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            decoration: BoxDecoration(
              color: (school.status.toLowerCase() == 'active' ? Colors.green : Colors.orange).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              school.status.toUpperCase(),
              style: TextStyle(
                color: school.status.toLowerCase() == 'active' ? Colors.green : Colors.orange,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- 4. GENERIC CONTENT CARD WRAPPER ---
class ContentCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onViewAll;

  const ContentCard({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(25), // Increased Padding
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE9ECEF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: const Color(0xFF007BFF),
                size: 24,
              ), // Larger Icon
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ), // Increased
              const Spacer(),
              // Clickable Detail View Action
              if (onViewAll != null)
                InkWell(
                  onTap: onViewAll,
                  child: const Row(
                    children: [
                      Text(
                        "View All",
                        style: TextStyle(
                          color: Color(0xFF007BFF),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ), // Increased
                      Icon(
                        Icons.arrow_forward,
                        size: 14,
                        color: Color(0xFF007BFF),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(height: 40, color: Color(0xFFE9ECEF)),
          child,
        ],
      ),
    );
  }
}

// --- VIEW ALL DIALOG ---
class ViewAllDialog extends StatelessWidget {
  final String title;
  final List<Widget> items;
  final IconData? icon;

  const ViewAllDialog({
    super.key,
    required this.title,
    required this.items,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 700,
        height: 600,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Color(0xFF2C3E50),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 28),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        'No items to display',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 16,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(24),
                      itemCount: items.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) => items[index],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
