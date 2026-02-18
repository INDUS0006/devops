import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'services/api_service.dart' as api;
import 'package:core/api/api_service.dart' as core_api;
import 'package:core/api/auth_service.dart';
import 'package:main_login/main.dart' as main_login;

void main() {
  runApp(const TeacherProfileApp());
}

class TeacherProfileApp extends StatelessWidget {
  const TeacherProfileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Teacher Profile',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF0F2F5),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1), // Indigo
          secondary: const Color(0xFFEC4899), // Pink
        ),
        textTheme: const TextTheme(
          displaySmall: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black),
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black, letterSpacing: -0.5),
          titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.black87),
          bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
          bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        ),
      ),
      home: const TeacherProfilePage(),
    );
  }
}

// ============================================================================
// MAIN PAGE
// ============================================================================
class TeacherProfilePage extends StatefulWidget {
  const TeacherProfilePage({super.key});

  @override
  State<TeacherProfilePage> createState() => _TeacherProfilePageState();
}

class _TeacherProfilePageState extends State<TeacherProfilePage>
    {
  // Navigation state removed as sidebar is gone

  // ====================== METADATA VARIABLES ==========================
  // NOTE: These are made mutable for demonstration, but should typically remain read-only in a production environment.
  late String teacherId;
  late String schoolId;
  late String userId;
  late String createdBy;
  late String createdAt;
  late String updatedAt;

  // Personal Info
  late String employeeNo;
  late String firstName;
  late String middleName;
  late String lastName;
  late String profileName;
  late String email;
  late String mobile;
  late String dateOfBirth;
  late String gender;
  late String religion;
  late String subCaste;
  late String bloodGroup;
  late String addressFull;
  late String addressCity;
  late String addressState;
  late String addressCountry;
  late String postalCode;
  late String profilePhotoId;
  String? profilePhotoUrl; // Added for remote image
  File? _profileImage;

  // Professional
  late String qualification;
  late String department;
  late String subjectSpecialist;
  late String departmentId;
  late String designation;
  late String joiningDate;
  late String experience;
  late String employmentStatus;
  late bool isClassTeacher;
  late String classTeacherClass;
  late String classTeacherSection;

  // Emergency
  late String emergencyContactName;
  late String emergencyContactPhone;

  // Other
  late String notes;
  late bool isActive;

  // Notifications
  late bool assignmentsEnabled;
  late bool examsEnabled;
  late bool parentMessagesEnabled;
  late bool attendanceAlertsEnabled;
  late bool gradeUpdatesEnabled;
  
  // Password Change State
  String _currentPassword = '';
  String _newPassword = '';
  String _confirmPassword = '';
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  final TextEditingController _subjectController = TextEditingController();
  // image_picker plugin removed in demo; simulate pick behavior instead

  bool _isLoading = true;
  String? _error;

  Future<void> _loadTeacherData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final teacherData = await api.ApiService.fetchTeacherProfile();
      if (teacherData != null) {
        _populateDataFromApi(teacherData);
        setState(() {
          _isLoading = false;
        });
        return;
      }
      
      setState(() {
        _error = 'No teacher data found';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load teacher data: $e';
        _isLoading = false;
      });
      // Fallback to default data if API fails
      _initializeData();
    }
  }

  void _populateDataFromApi(Map<String, dynamic> data) {
    employeeNo = data['employee_no']?.toString() ?? 'N/A';
    teacherId = employeeNo;
    firstName = data['first_name'] ?? '';
    lastName = data['last_name'] ?? '';
    profileName = '$firstName $lastName'.trim();
    email = data['email'] ?? '';
    mobile = data['mobile_no'] ?? '';
    dateOfBirth = data['dob'] ?? '';
    gender = data['gender'] ?? '';
    bloodGroup = data['blood_group'] ?? '';
    addressFull = data['address'] ?? '';
    qualification = data['qualification'] ?? '';
    designation = 'Teacher'; // Designation not in backend model, default to Teacher
    joiningDate = data['joining_date'] ?? '';
    experience = (data['experience'] ?? '0').toString();
    department = data['department_name'] ?? '';
    subjectSpecialist = data['specialization'] ?? 'General';
    departmentId = data['department']?.toString() ?? '';
    classTeacherClass = data['class_teacher_class'] ?? '';
    classTeacherSection = data['class_teacher_section'] ?? '';
    emergencyContactName = '';
    emergencyContactPhone = data['emergency_contact'] ?? '';
    isActive = data['is_active'] ?? true;

    // Parse profile photo URL
    profilePhotoUrl = data['profile_photo_url'] ?? data['profile_photo'];
    
    // Set defaults for missing fields in backend model
    middleName = '';
    religion = '';
    subCaste = '';
    addressCity = '';
    addressState = '';
    addressCountry = '';
    postalCode = '';
    profilePhotoId = '';
    schoolId = data['school_id']?.toString() ?? '';
    userId = data['user']?['user_id']?.toString() ?? '';
    createdBy = '';
    createdAt = data['created_at'] ?? '';
    updatedAt = data['updated_at'] ?? '';
    employmentStatus = isActive ? 'active' : 'inactive';
    isClassTeacher = data['is_class_teacher'] ?? false;
    notes = '';
  }

  void _initializeData() {
    teacherId = 'TID-0001';
    schoolId = 'SCH-01';
    userId = 'UID-100';
    createdBy = 'ADM-001';
    createdAt = '2024-01-01T12:00:00Z';
    updatedAt = '2024-06-10T15:30:00Z';

    employeeNo = 'TCH001';
    firstName = 'John';
    middleName = 'A.';
    lastName = 'Smith';
    profileName = 'John A. Smith';
    email = 'john.smith@school.edu';
    mobile = '+1 (555) 123-4567';
    dateOfBirth = '1985-03-15';
    gender = 'Male';
    religion = 'None';
    subCaste = '';
    bloodGroup = 'O+';
    addressFull = '123 Education Street, Learning City';
    addressCity = 'Learning City';
    addressState = 'LC State';
    addressCountry = 'United States';
    postalCode = '12345';
    profilePhotoId = 'PPH-5555';
    profilePhotoUrl = null;

    qualification = 'M.Ed Mathematics';
    department = 'Mathematics';
    subjectSpecialist = 'Mathematics';
    departmentId = 'DEPT-MATH';
    experience = '5';
    designation = 'Teacher';
    joiningDate = '2016-06-01';
    employmentStatus = 'active';
    isClassTeacher = false;
    classTeacherClass = 'Class 10';
    classTeacherSection = 'A';
    emergencyContactName = 'Jane Smith';
    emergencyContactPhone = '+1 (555) 987-6543';

    notes = '';
    isActive = true;
  }

  @override
  void initState() {
    super.initState();
    _initializeData(); // Set defaults first
    _loadTeacherData(); // Then load from API
  }

  @override
  void dispose() {
    // _subjectController.dispose(); // Removed as we don't have subject specialist UI
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null || !mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(height: 16),
                Text('Loading...'),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final bytes = await picked.readAsBytes();
      final filename = picked.name.isNotEmpty ? picked.name : 'profile_photo.jpg';
      final updated = await api.ApiService.updateTeacherProfilePhoto(bytes, filename);
      if (!mounted) return;
      nav.pop();
      if (updated != null) {
        _profileImage = null;
        profilePhotoUrl = updated['profile_photo_url'] ?? updated['profile_photo'];
        setState(() {});
        _show('Profile updated successfully');
      } else {
        _show('Failed to update photo.');
      }
    } catch (e) {
      if (!mounted) return;
      nav.pop();
      _show('Failed to update photo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 60,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8B47E6), Color(0xFFC764A9)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          title: const Text(
            'Teacher Profile',
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 60,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8B47E6), Color(0xFFC764A9)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          title: const Text(
            'Teacher Profile',
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_error ?? 'Error loading profile'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadTeacherData,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 60,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF8B47E6), Color(0xFFC764A9)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Teacher Profile',
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: Container(
          color: const Color(0xFFF0F2F5),
          child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  // -------------------- COLORFUL HERO HEADER --------------------
                  _buildColorfulHeroHeader(),
                  
                  const SizedBox(height: 32),
  
                  // -------------------- UNIFIED CONTENT SECTION --------------------
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.08),
                            blurRadius: 30,
                            offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Column(
                          children: [
                            _buildSectionWrapper(
                              icon: Icons.person_rounded,
                              title: 'Personal Information',
                              color: const Color(0xFF6366F1),
                              child: _buildPersonalSection(isMobile),
                            ),
                            const SizedBox(height: 24),
                            _buildSectionWrapper(
                              icon: Icons.school_rounded,
                              title: 'Professional Details',
                              color: const Color(0xFF8B5CF6),
                              child: _buildProfessionalSection(isMobile),
                            ),
                            const SizedBox(height: 24),
                            _buildSectionWrapper(
                              icon: Icons.security_rounded,
                              title: 'Account Security',
                              color: const Color(0xFF10B981),
                              child: _buildSecuritySection(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  // _buildNavItem removed as sidebar is gone

  // Sections are now built directly within the scroll view

  // ============================================================================
  // PERSONAL TAB — ALL FIELDS EDITABLE
  // ============================================================================
  Widget _buildPersonalSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _row(isMobile, [
          _detailItem(Icons.badge_outlined, 'First Name', firstName),
          _detailItem(Icons.badge_outlined, 'Last Name', lastName),
          _detailItem(Icons.numbers_rounded, 'Employee Number', employeeNo),
        ]),
        _row(isMobile, [
          _detailItem(Icons.cake_outlined, 'Date of Birth', dateOfBirth),
          _detailItem(Icons.wc_rounded, 'Gender', gender),
          _detailItem(Icons.bloodtype_outlined, 'Blood Group', bloodGroup),
        ]),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
        _row(isMobile, [
          _detailItem(Icons.email_outlined, 'Email Address', email),
          _detailItem(Icons.phone_android_rounded, 'Mobile Number', mobile),
          _detailItem(Icons.emergency_outlined, 'Emergency Phone', emergencyContactPhone),
        ]),
        _detailItem(Icons.home_outlined, 'Full Residential Address', addressFull),
      ],
    );
  }

  // ============================================================================
  // PROFESSIONAL TAB — ALL FIELDS EDITABLE
  // ============================================================================
  Widget _buildProfessionalSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _row(isMobile, [
          _detailItem(Icons.business_rounded, 'Department', department),
          _detailItem(Icons.auto_stories_rounded, 'Subject Specialist', subjectSpecialist),
          _detailItem(Icons.work_outline_rounded, 'Designation', designation),
          _detailItem(Icons.history_rounded, 'Experience', '$experience Years'),
          _detailItem(Icons.school_outlined, 'Qualification', qualification),
        ]),
        _row(isMobile, [
          _detailItem(Icons.calendar_today_rounded, 'Joining Date', joiningDate),
          _detailItem(Icons.verified_user_outlined, 'Employment Status', employmentStatus),
        ]),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, color: Color(0xFFF1F5F9)),
        ),
        _row(isMobile, [
          _detailItem(Icons.class_outlined, 'Assigned Class', classTeacherClass),
          _detailItem(Icons.group_work_outlined, 'Assigned Section', classTeacherSection),
          _detailItem(Icons.code_rounded, 'Department ID', departmentId),
        ]),
      ],
    );
  }

  Widget _buildSecuritySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Manage your account security and password.',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 20),
        _securityTile(
          'Change Password',
          Icons.lock_reset_rounded,
          () => _showChangePasswordDialog(),
        ),
      ],
    );
  }

  Widget _buildColorfulHeroHeader() {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFFA855F7), Color(0xFFEC4899)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.4),
                    blurRadius: 25,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: CircleAvatar(
                  radius: 60,
                  backgroundColor: const Color(0xFFF8FAFC),
                  backgroundImage: _profileImage != null
                      ? FileImage(_profileImage!)
                      : (profilePhotoUrl != null && profilePhotoUrl!.isNotEmpty
                          ? NetworkImage(profilePhotoUrl!)
                          : null),
                  child: _profileImage == null &&
                          (profilePhotoUrl == null || profilePhotoUrl!.isEmpty)
                      ? const Icon(Icons.person_outline_rounded, color: Color(0xFF6366F1), size: 50)
                      : null,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          profileName,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF1E293B), letterSpacing: -0.8),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _heroBadge(department, const Color(0xFFE0E7FF), const Color(0xFF4338CA)),
            const SizedBox(width: 8),
            _heroBadge(designation, const Color(0xFFFDF2F8), const Color(0xFFBE185D)),
          ],
        ),
      ],
    );
  }

  Widget _heroBadge(String text, Color bg, Color textCol) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: textCol.withOpacity(0.1))),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: textCol)),
    );
  }

  Widget _buildSectionWrapper({required IconData icon, required String title, required Color color, required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF1F5F9)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 16),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          Padding(
            padding: const EdgeInsets.all(24),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingAction() {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _show('Vibrant Profile Saved!'),
          borderRadius: BorderRadius.circular(20),
          child: const Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 12),
                Text(
                  'SAVE CHANGES',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // -------------------------- UI HELPERS --------------------------------------
  // ============================================================================

  Widget _buildSectionCard({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2D3142),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 24),
          ],
          ...children,
        ],
      ),
    );
  }

  Widget _row(bool mobile, List<Widget> items) {
    if (mobile) {
      return Column(
        children: items.map((e) => Padding(padding: const EdgeInsets.only(bottom: 16), child: e)).toList(),
      );
    }
    return Wrap(
      spacing: 20,
      runSpacing: 20,
      children: items.map((e) => SizedBox(width: 250, child: e)).toList(),
    );
  }

  Widget _detailItem(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF64748B)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value.isEmpty ? 'N/A' : value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _readonly(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Colors.black54,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _inputArea(String label, String value, Function(String) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.blueGrey),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: value,
            maxLines: 3,
            onChanged: (v) => setState(() => onChanged(v)),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ],
      ),
    );
  }





  Widget _passwordField(String label, Function(String) onChanged, bool obscure, VoidCallback onToggle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          // initialValue removed as it was undefined
          maxLines: 3,
          onChanged: (v) => setState(() => onChanged(v)),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black87,
            fontSize: 15,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF5F7FA),
            contentPadding: const EdgeInsets.all(16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF8B47E6), width: 1.5),
            ),
            suffixIcon: IconButton(
              icon: Icon(obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20),
              onPressed: onToggle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _notifyTile(String title, bool value, Function(bool) onChanged) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
       color: value ? const Color(0xFFF3E5F5) : const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(12),
        border: value ? Border.all(color: const Color(0xFF8B47E6).withOpacity(0.3)) : null,
      ),
      child: SwitchListTile(
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: value ? const Color(0xFF6A1B9A) : Colors.black87,
          ),
        ),
        value: value,
        activeColor: const Color(0xFF8B47E6),
        onChanged: onChanged,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _securityTile(String title, IconData i, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF8B47E6).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(i, color: const Color(0xFF8B47E6), size: 20),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: Color(0xFF2D3142),
      ), 
    ),
  );

  Widget _saveButton(VoidCallback f) {
    return Align(
      alignment: Alignment.centerRight,
      child: ElevatedButton.icon(
        onPressed: f,
        icon: const Icon(Icons.check_circle_outline, size: 20),
        label: const Text('Save Changes'),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF2D3142),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }



  void _show(String msg) {
    if (!mounted) return;
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        content: Text(msg),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: const Text('OK'),
          ),
        ],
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

  void _showChangePasswordDialog() {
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
                      // Validate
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

                      // Assuming AuthService is imported and available
                      // import 'package:your_app_name/services/auth_service.dart';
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
                              title: const Row(
                                children: [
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
                backgroundColor: const Color(0xFF8B47E6),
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
