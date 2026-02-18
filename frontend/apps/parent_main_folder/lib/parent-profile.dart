import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'services/download_service.dart';
import 'package:core/api/auth_service.dart';
import 'package:main_login/main.dart' as main_login;
import 'services/api_service.dart' as api;
import 'package:url_launcher/url_launcher.dart';
import 'package:core/api/auth_service.dart';

// --- UTILITY FUNCTION TO CREATE CUSTOM MATERIAL COLOR ---
MaterialColor createMaterialColor(Color color) {
  List strengths = <double>[.05, .1, .2, .3, .4, .5, .6, .7, .8, .9];
  Map<int, Color> swatch = {};
  final int r = color.red, g = color.green, b = color.blue;

  for (int i = 0; i < 10; i++) {
    int strengthKey = (strengths[i] * 1000).round();
    if (strengthKey < 100) strengthKey = 50;
    swatch[strengthKey] = Color.fromRGBO(r, g, b, strengths[i]);
  }
  return MaterialColor(color.value, swatch);
}

// -------------------------------------------------------------------------
// 1. VOID MAIN (THE ENTRY POINT)
// -------------------------------------------------------------------------

void main() {
  runApp(const SchoolManagementSystemApp());
}

// -------------------------------------------------------------------------
// 2. THEME AND APP CONTAINER
// -------------------------------------------------------------------------

class SchoolManagementSystemApp extends StatelessWidget {
  const SchoolManagementSystemApp({super.key});

  // Define the custom colors based on the image
  static const Color primaryPurple = Color(0xFF667eea);
  static const Color accentAmber = Color(0xFFFFC107);
  static const Color lightBackground = Color(0xFFF8F9FA);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Academic Calendar - School Management App',
      theme: ThemeData(
        primarySwatch: createMaterialColor(primaryPurple),
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryPurple,
          primary: primaryPurple,
          secondary: accentAmber,
          background: lightBackground,
          onPrimary: Colors.white,
        ),
        fontFamily: 'Segoe UI',
        useMaterial3: true,
        scaffoldBackgroundColor: lightBackground,
      ),
      home: const StudentProfilePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// -------------------------------------------------------------------------
// 3. DATA MODELS
// -------------------------------------------------------------------------

class StudentData {
  final String name;
  final int? dbId;
  final String studentId;
  final String grade;
  final String section;
  final String bloodGroup;
  final String fatherName;
  final String motherName;
  final String guardianName;
  final String fatherPhone;
  final String motherPhone;
  final String email;
  final String admissionNumber;
  final String address;
  final String admissionDate;
  final String busRoute;
  final String emergencyContact;
  final String medicalInfo;
  
  // Fees Details
  final double totalFeeAmount;
  final double paidFeeAmount;
  final double dueFeeAmount;
  final String feeStatus;

  final List<Map<String, dynamic>> awards;
  final List<Map<String, String>> achievementsList;
  final String? profilePhotoUrl;

  StudentData.fromJson(Map<String, dynamic> studentJson, Map<String, dynamic> detailedJson)
      : name = _getFullName(studentJson),
        dbId = _safeInt(studentJson['id']),
        studentId = _safeString(studentJson['student_id']),
        grade = _safeString(studentJson['class_name'] ?? detailedJson['applying_class']),
        section = _safeString(studentJson['section']),
        bloodGroup = _safeString(studentJson['blood_group'] ?? detailedJson['blood_group']),
        fatherName = _safeString(detailedJson['father_name'] ?? studentJson['parent_name']),
        motherName = _safeString(detailedJson['mother_name']),
        guardianName = _safeString(detailedJson['guardian_name']),
        fatherPhone = _safeString(detailedJson['father_phone'] ?? studentJson['parent_phone']),
        motherPhone = _safeString(detailedJson['mother_phone']),
        email = _getEmail(studentJson),
        admissionNumber = _safeString(studentJson['admission_number'] ?? detailedJson['admission_number']),
        address = _safeString(studentJson['address']),
        admissionDate = _formatDate(_safeString(studentJson['admission_date'] ?? detailedJson['admission_date'])),
        busRoute = _safeString(studentJson['bus_route'] ?? detailedJson['bus_route']),
        emergencyContact = _safeString(studentJson['emergency_contact'] ?? detailedJson['emergency_contact']),
        medicalInfo = _safeString(detailedJson['medical_information'] ?? studentJson['medical_information']),
        
        // Fees
        totalFeeAmount = (detailedJson['total_fee_amount'] as num?)?.toDouble() ?? 0.0,
        paidFeeAmount = (detailedJson['paid_fee_amount'] as num?)?.toDouble() ?? 0.0,
        dueFeeAmount = (detailedJson['due_fee_amount'] as num?)?.toDouble() ?? 0.0,
        feeStatus = _calculateFeeStatus(detailedJson),

        awards = List<Map<String, dynamic>>.from(studentJson['awards'] ?? detailedJson['awards'] ?? []),
        achievementsList = _parseAwardsToAchievements(studentJson['awards'] ?? detailedJson['awards']),
        profilePhotoUrl = _safeString(studentJson['profile_photo_url']).isNotEmpty 
            ? _safeString(studentJson['profile_photo_url']) 
            : (_safeString(studentJson['profile_photo']).isNotEmpty ? _safeString(studentJson['profile_photo']) : null);


  static List<Map<String, String>> _parseAwardsToAchievements(dynamic awardsJson) {
    if (awardsJson == null || awardsJson is! List) return [];
    return awardsJson.map((award) {
      return {
        'title': _safeString(award['title']),
        'date': _safeString(award['date']),
        'description': '${_safeString(award['category'])} - ${_safeString(award['level'])}\n${_safeString(award['description'])}',
      };
    }).toList().cast<Map<String, String>>();
  }


  static String _calculateFeeStatus(Map<String, dynamic> json) {
    if (json.isEmpty) return 'Unknown';
    final total = (json['total_fee_amount'] as num?)?.toDouble() ?? 0.0;
    final due = (json['due_fee_amount'] as num?)?.toDouble() ?? 0.0;
    
    if (due > 0) return 'Due: ₹${due.toStringAsFixed(0)}';
    if (total > 0) return 'Paid';
    return 'No Fees';
  }

  static String _safeString(dynamic value) {
    if (value == null) return '';
    if (value is String) return value;
    return value.toString();
  }

  /// Parse id to int?; API may return int, numeric string, or non-numeric (e.g. email) - avoid type error.
  static int? _safeInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) {
      final n = int.tryParse(value);
      return n;
    }
    if (value is num) return value.toInt();
    return null;
  }

  static String _getFullName(Map<String, dynamic> studentJson) {
    // ... existing implementation ...
    try {
      final user = studentJson['user'];
      if (user != null && user is Map) {
        final userMap = user as Map<String, dynamic>;
        final first = _safeString(userMap['first_name']);
        final last = _safeString(userMap['last_name']);
        final fullName = ('$first $last').trim();
        if (fullName.isNotEmpty) {
          return fullName;
        }
      }
      // Fallback for detailed json which might have student_name directly
      if (studentJson['student_name'] != null) {
        return _safeString(studentJson['student_name']);
      }
      final studentId = _safeString(studentJson['student_id']);
      return studentId.isNotEmpty ? studentId : 'Student';
    } catch (e) {
      return 'Student';
    }
  }

  static String _getEmail(Map<String, dynamic> studentJson) {
    // ... existing implementation ...
    try {
      final user = studentJson['user'];
      if (user != null && user is Map) {
        final userMap = user as Map<String, dynamic>;
        return _safeString(userMap['email']);
      }
      return _safeString(studentJson['email']);
    } catch (e) {
      return '';
    }
  }

  static String _formatDate(String? dateStr) {
     if (dateStr == null || dateStr.isEmpty) return '';
    try {
      // Handle "YYYY-MM-DD"
      final date = DateTime.parse(dateStr);
      final months = ['January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December'];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateStr;
    }
  }

  static String _calculateAge(String? dateStr) {
     if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      int age = now.year - date.year;
      if (now.month < date.month || (now.month == date.month && now.day < date.day)) {
        age--;
      }
      return '$age years';
    } catch (e) {
      return '';
    }
  }
}

// -------------------------------------------------------------------------
// 5. GENERIC HELPER METHODS (Static/External)
// -------------------------------------------------------------------------
// ... unchanged ...

// Helper to show snackbar
void _showSnackbar(BuildContext context, String message) {
  if (!context.mounted) return;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

// In-app certificate viewer (similar to management portal for consistency)
void _showCertificateDialog(BuildContext context, Map<String, dynamic> award) {
  final docUrl = award['document_url'] ?? award['document'];
  if (docUrl == null || docUrl.toString().isEmpty) {
    _showSnackbar(context, "No certificate document available");
    return;
  }

  // Ensure full URL
  String fullUrl = docUrl.toString();
  if (!fullUrl.startsWith('http')) {
    // If it doesn't start with http, it's a relative path.
    // Try to determine if it needs the /media/ prefix.
    String path = fullUrl;
    if (!path.startsWith('/media/') && !path.startsWith('media/')) {
      path = '/media/${path.startsWith('/') ? path.substring(1) : path}';
    }
    fullUrl = 'http://localhost:8000${path.startsWith('/') ? '' : '/'}$path';
  }

  showDialog(
    context: context,
    builder: (BuildContext context) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Container(
          width: double.infinity,
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        "Certificate: ${award['title']}",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              // Image Viewer
              Expanded(
                child: Container(
                  color: Colors.grey[200],
                  child: InteractiveViewer(
                    panEnabled: true,
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Center(
                      child: Image.network(
                        fullUrl,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const Center(child: CircularProgressIndicator());
                        },
                        errorBuilder: (context, error, stackTrace) => Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.broken_image, size: 64, color: Colors.grey),
                            const SizedBox(height: 10),
                            const Text("Could not load certificate image"),
                            TextButton(
                              onPressed: () => launchUrl(Uri.parse(fullUrl)),
                              child: const Text("Open in Browser"),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Footer Actions
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new),
                      label: const Text("Open in Browser"),
                      onPressed: () => launchUrl(Uri.parse(fullUrl), mode: LaunchMode.externalApplication),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      child: const Text("Close"),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// -------------------------------------------------------------------------
// 4. STUDENT PROFILE PAGE
// -------------------------------------------------------------------------

class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key});

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  StudentData? _studentData;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStudentData();
  }

  @override
  void reassemble() {
    super.reassemble();
    _loadStudentData();
  }

  Future<void> _loadStudentData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // 1. Fetch current logged-in student's profile (basic info)
      final basicProfile = await api.ApiService.fetchStudentProfile();
      
      if (basicProfile != null) {
        Map<String, dynamic> detailedInfo = {};
        
        // 2. Try to fetch full details using the ID from basic profile
        if (basicProfile['id'] != null) {
          try {
            // Need to cast to int safely
            final int studentId = basicProfile['id'] is int 
                ? basicProfile['id'] 
                : int.parse(basicProfile['id'].toString());
                
            final fetchedDetails = await api.ApiService.fetchStudentById(studentId);
            if (fetchedDetails != null) {
              detailedInfo = fetchedDetails;
              print('Fetched detailed student info for ID $studentId');
            }
          } catch (e) {
            print('Error fetching detailed student info: $e');
            // Continue with basic info only
          }
        }

        setState(() {
          _studentData = StudentData.fromJson(basicProfile, detailedInfo);
          _isLoading = false;
        });
        return;
      }
      
      setState(() {
        _error = 'No student data found';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load student data: $e';
        _isLoading = false;
      });
    }
  }

  // Generic container for main content blocks (Personal Info, Contact, Achievements)
  Widget _buildInfoContainer(
    BuildContext context,
    Widget title,
    Widget content,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, content],
      ),
    );
  }

  Widget _buildProfileSummary(
    BuildContext context,
    StudentData data,
    Color primary,
    Color secondary,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: primary, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withOpacity(0.2),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: primary.withOpacity(0.1),
                  backgroundImage: data.profilePhotoUrl != null && data.profilePhotoUrl!.isNotEmpty
                      ? NetworkImage(data.profilePhotoUrl!)
                      : null,
                  child: data.profilePhotoUrl == null || data.profilePhotoUrl!.isEmpty
                      ? Text(
                          data.name.isNotEmpty ? data.name[0] : 'S',
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xff333333),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.section.isNotEmpty ? 'Section ${data.section}' : '',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xff666666),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ID: ${data.studentId}',
                      style: TextStyle(
                        fontSize: 14,
                        color: primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }




  Widget _buildAchievementsSection(BuildContext context, StudentData data) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('🏆', 'Achievements & Awards'),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: data.awards.length,
            itemBuilder: (context, index) {
              final award = data.awards[index];
              return _buildDetailedAwardCard(context, award);
            },
          ),
          if (data.awards.isEmpty && data.achievementsList.isNotEmpty)
             ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: data.achievementsList.length,
              itemBuilder: (context, index) {
                final achievement = data.achievementsList[index];
                return GestureDetector(
                  onTap: () => _showAchievementDetailsModal(
                    context,
                    achievement,
                  ), // Modal trigger
                  child: _buildAchievementCard(achievement),
                );
              },
            ),
          if (data.awards.isEmpty && data.achievementsList.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text("No records found", style: TextStyle(color: Colors.grey))),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailedAwardCard(BuildContext context, Map<String, dynamic> award) {
    bool hasDoc = award['document'] != null && award['document'].toString().isNotEmpty;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfff8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          left: BorderSide(color: Color(0xff28a745), width: 4),
        ), // Green border
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  award['title'] ?? 'Award',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  award['level'] ?? 'N/A',
                  style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          Text(
            '${award['date'] ?? 'N/A'} • ${award['category'] ?? 'General'}',
            style: const TextStyle(color: Color(0xff666666), fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            award['description'] ?? '',
            style: const TextStyle(color: Color(0xff666666), fontSize: 14),
          ),
          if (hasDoc) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 32,
              child: TextButton.icon(
                icon: const Icon(Icons.visibility, size: 16),
                label: const Text("View Certificate", style: TextStyle(fontSize: 12)),
                onPressed: () => _showCertificateDialog(context, award),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: Colors.blue.withOpacity(0.1),
                  foregroundColor: Colors.blue[700],
                ),
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildAchievementCard(Map<String, String> achievement) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfff8f9fa),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          left: BorderSide(color: Color(0xff28a745), width: 4),
        ), // Green border
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            achievement['title']!,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          Text(
            achievement['date']!,
            style: const TextStyle(color: Color(0xff666666), fontSize: 13),
          ),
          const SizedBox(height: 5),
          Text(
            achievement['description']!,
            style: const TextStyle(color: Color(0xff666666), fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    final secondaryColor = Theme.of(context).colorScheme.secondary;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Student Profile',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: primaryColor,
          elevation: 0,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_error != null || _studentData == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Student Profile',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: primaryColor,
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                _error ?? 'No student data available',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadStudentData,
                child: const Text('Retry'),
              ),
            ],
            ),
          ),
        ),
      );
    }

    final data = _studentData!;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Student Profile',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          // Action Menu Button (replaces direct Logout)
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () {
              showDialog(
                context: context,
                builder: (BuildContext dialogContext) {
                  return AlertDialog(
                    title: const Text('Logout'),
                    content: const Text('Are you sure you want to logout?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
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
                  );
                },
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Page Header (Now uses external helper)
            _buildPageHeader(context, primaryColor),
            const SizedBox(height: 20),

            // 2. Profile Summary (Photo + SLIDING Stats + Actions)
            _buildProfileSummary(context, data, primaryColor, secondaryColor),
            const SizedBox(height: 20),

            // 3. Personal Information
            _buildInfoContainer(
              context,
              _buildSectionTitle('👤', 'Personal Information'),
              Column(
                children: [
                  _buildInfoCard('Basic Details', [
                    {'label': 'Full Name', 'value': data.name},
                    {'label': 'Blood Group', 'value': data.bloodGroup},
                  ]),
                  _buildInfoCard('Academic Information', [
                    {'label': 'Section', 'value': data.section},
                    {'label': 'Admission No', 'value': data.admissionNumber},
                    {'label': 'Student ID', 'value': data.studentId},
                  ]),
                  if (data.medicalInfo.isNotEmpty)
                    _buildInfoCard('Medical Information', [
                      {'label': 'Medical Notes', 'value': data.medicalInfo},
                    ]),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. Contact Information
            _buildInfoContainer(
              context,
              _buildSectionTitle('📞', 'Contact Information'),
              Column(
                children: [
                  _buildInfoCard("Parent/Guardian Details", [
                    {'label': "Father's Name", 'value': data.fatherName.isNotEmpty ? data.fatherName : '-'},
                    {'label': "Mother's Name", 'value': data.motherName.isNotEmpty ? data.motherName : '-'},
                    {'label': "Guardian's Name", 'value': data.guardianName.isNotEmpty ? data.guardianName : '-'},
                    {'label': 'Father Phone', 'value': data.fatherPhone.isNotEmpty ? data.fatherPhone : '-'},
                    {'label': 'Mother Phone', 'value': data.motherPhone.isNotEmpty ? data.motherPhone : '-'},
                    {'label': 'Email', 'value': data.email},
                  ]),
                  _buildInfoCard("Emergency Contact", [
                    {'label': 'Contact', 'value': data.emergencyContact},
                  ]),
                  _buildInfoCard("Address", [
                    {'label': 'Address', 'value': data.address},
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 20),

            
            // Security Section
            _buildInfoContainer(
              context,
              _buildSectionTitle('🔒', 'Security'),
              Column(
                children: [
                  _buildSecurityTile(
                    'Change Password',
                    Icons.lock,
                    () => _showChangePasswordDialog(context),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  // --- Missing Helper Methods (Restored) ---

  Widget _buildSectionTitle(String emoji, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xff333333),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, List<Map<String, String>> items) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xff666666),
                ),
              ),
            ),
          ...items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      item['label']!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: Color(0xff444444),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item['value']!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xff222222),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildPageHeader(BuildContext context, Color primaryColor) {
     return Row(
      children: [
        const Text(
          'My Profile',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
      ],
    );
  }




  void _showAchievementDetailsModal(BuildContext context, Map<String, String> achievement) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(achievement['title'] ?? 'Achievement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Text('Date: ${achievement['date']}'),
             const SizedBox(height: 10),
             Text(achievement['description'] ?? ''),
          ],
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

  Widget _buildSecurityTile(String title, IconData icon, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Color(0xFF667eea).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF667eea)),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }

  String? _validatePasswordStrength(String password) {
    if (password.length < 8) {
      return 'Password must be at least 8 characters long';
    }
    if (!password.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter (A-Z)';
    }
    if (!password.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter (a-z)';
    }
    if (!password.contains(RegExp(r'[0-9]'))) {
      return 'Password must contain at least one number (0-9)';
    }
    if (!password.contains(RegExp(r'[@#$%&*!^()_+=\-\[\]{}|;:,.<>?/~`]'))) {
      return 'Password must contain at least one special character (@, #, \$, %, &, etc.)';
    }
    return null;
  }

  void _showChangePasswordDialog(BuildContext context) {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (sbContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Change Password',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter your current password and choose a new one',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: oldPasswordController,
                  obscureText: obscureOld,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(obscureOld ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureOld = !obscureOld),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPasswordController,
                  obscureText: obscureNew,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirm,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(sbContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      if (oldPasswordController.text.isEmpty) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('Please enter your current password'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      
                      // Password strength validation
                      final passwordError = _validatePasswordStrength(newPasswordController.text);
                      if (passwordError != null) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Weak Password'),
                            content: Text(passwordError),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      
                      if (newPasswordController.text != confirmPasswordController.text) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('Passwords do not match'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }

                      if (oldPasswordController.text == newPasswordController.text) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('New password must be different from current password.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isLoading = true);

                      final authService = AuthService();
                      final result = await authService.changePassword(
                        oldPassword: oldPasswordController.text,
                        newPassword: newPasswordController.text,
                      );

                      setDialogState(() => isLoading = false);

                      if (sbContext.mounted) {
                        Navigator.pop(sbContext);
                        if (result['success']) {
                          if (this.context.mounted) {
                            // Show success message using Dialog
                            showDialog(
                              context: this.context,
                              barrierDismissible: false,
                              builder: (successCtx) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle, color: Colors.green, size: 60),
                                    const SizedBox(height: 20),
                                    const Text(
                                      'Success',
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('Password changed successfully! Logging out...'),
                                  ],
                                ),
                              ),
                            );
                            
                            // Capture root navigator before delay (context invalid after async gap)
                            final rootNav = Navigator.of(this.context, rootNavigator: true);
                            Future.delayed(const Duration(seconds: 2), () async {
                              await AuthService().logout();
                              rootNav.pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const main_login.LoginScreen(),
                                ),
                                (_) => false,
                              );
                            });
                          }
                        } else {
                          if (!mounted) return;
                          showDialog(
                            context: this.context,
                            builder: (errCtx) => AlertDialog(
                              title: Row(
                                children: const [
                                  Icon(Icons.error, color: Colors.red, size: 28),
                                  SizedBox(width: 10),
                                  Text('Error'),
                                ],
                              ),
                              content: Text(result['message'] ?? 'Failed to change password'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(errCtx),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667eea),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(120, 45),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text('Change Password'),
            ),
          ],
        ),
      ),
    );
  }
}
