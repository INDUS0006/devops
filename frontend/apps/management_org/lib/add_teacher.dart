import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'package:intl/intl.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/validation_errors.dart';
import 'dashboard.dart';
import 'fees.dart';

// Blood group options
const List<String> bloodGroupOptions = [
  'A+',
  'A-',
  'B+',
  'B-',
  'AB+',
  'AB-',
  'O+',
  'O-',
];

class AddTeacherPage extends StatefulWidget {
  const AddTeacherPage({super.key});

  @override
  State<AddTeacherPage> createState() => _AddTeacherPageState();
}

class _AddTeacherPageState extends State<AddTeacherPage> {
  final _formKey = GlobalKey<FormState>();

  final _employeeNoController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _departmentController = TextEditingController();
  final _mobileNoController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _subjectSpecializationController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  final _experienceController = TextEditingController();

  List<Map<String, dynamic>> _departments = [];
  bool _isLoadingDepartments = false;
  String? _gender;
  String? _bloodGroup;
  bool _isClassTeacher = false;
  String? _classTeacherClass;
  // String? _classTeacherGrade; // Removed in favor of controller
  late final TextEditingController _classTeacherSectionController = TextEditingController();
  
  // Default department names (from old designation dropdown)
  static const List<String> _defaultDepartmentNames = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'English',
    'History',
    'Geography',
    'Computer Science',
    'Art',
    'Music',
    'Principal',
    'Vice Principal',
    'Coordinator',
  ];
  DateTime? _dob;
  DateTime? _joiningDate;
  Uint8List? _photoBytes;

  bool _isSubmitting = false;
  bool _showSuccess = false;
  bool _showError = false;
  String _errorMessage = '';
  Map<String, String> _formFieldErrors = {};
  String? _formErrorSummary;

  TeacherPreviewData get _previewData => TeacherPreviewData(
        employeeNo: _employeeNoController.text,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        qualification: _qualificationController.text,
        department: _departmentController.text,
        mobileNo: _mobileNoController.text,
        email: _emailController.text,
        address: _addressController.text,
        subjectSpecialization: _subjectSpecializationController.text,
      );

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    setState(() => _isLoadingDepartments = true);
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
        
        if (mounted) {
          setState(() {
            _departments = data.map((d) => d as Map<String, dynamic>).toList();
            // If no departments from API, add default ones as fallback
            if (_departments.isEmpty) {
              _departments = _defaultDepartmentNames.map((name) => <String, dynamic>{
                'id': name,
                'name': name,
              }).toList();
            }
            _isLoadingDepartments = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            // If API fails, use default departments as fallback
            _departments = _defaultDepartmentNames.map((name) => <String, dynamic>{
              'id': name,
              'name': name,
            }).toList();
            _isLoadingDepartments = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingDepartments = false);
      }
    }
  }

  @override
  void dispose() {
    _departmentController.dispose();
    _employeeNoController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _qualificationController.dispose();
    _mobileNoController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _subjectSpecializationController.dispose();
    _emergencyContactController.dispose();
    _experienceController.dispose();
    _classTeacherSectionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    
    // Check file size (limit to 2MB)
    if (bytes.lengthInBytes > 2 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Image size must be less than 2MB'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _photoBytes = bytes;
    });
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _showSuccess = false;
      _showError = false;
    });

    if (_dob == null) {
      setState(() {
        _isSubmitting = false;
        _showError = true;
        _errorMessage = 'Date of birth is required';
      });
      return;
    }

    if (_bloodGroup == null) {
       setState(() {
        _isSubmitting = false;
        _showError = true;
        _errorMessage = 'Blood group is required';
      });
      return;
    }

    try {
      // Prepare teacher data for API
      // Helper function to convert empty strings to null
      String? nullIfEmpty(String? value) {
        if (value == null || value.trim().isEmpty) return null;
        return value.trim();
      }
      
      final teacherData = <String, dynamic>{
        'employee_no': _employeeNoController.text.trim().isNotEmpty 
            ? _employeeNoController.text.trim() 
            : 'EMP-${DateTime.now().millisecondsSinceEpoch}',
        'first_name': _firstNameController.text.trim().isNotEmpty 
            ? _firstNameController.text.trim() 
            : '',
        'last_name': nullIfEmpty(_lastNameController.text),
        'qualification': nullIfEmpty(_qualificationController.text),
        'joining_date': _joiningDate != null 
            ? DateFormat('yyyy-MM-dd').format(_joiningDate!) 
            : null,
        'dob': _dob != null 
            ? DateFormat('yyyy-MM-dd').format(_dob!) 
            : null,
        'gender': _gender,
        'is_active': true,
        'is_class_teacher': _isClassTeacher,
        'experience': nullIfEmpty(_experienceController.text),
      };
      
      // Add department - try to find matching ID by name from loaded departments
      final departmentName = _departmentController.text.trim();
      if (departmentName.isNotEmpty) {
        // Try to find a matching department ID
        final matchingDept = _departments.firstWhere(
          (d) => d['name']?.toString().toLowerCase() == departmentName.toLowerCase(),
          orElse: () => <String, dynamic>{},
        );
        
        if (matchingDept.isNotEmpty && matchingDept['id'] != null) {
          final matchingId = int.tryParse(matchingDept['id'].toString());
          if (matchingId != null) {
            teacherData['department'] = matchingId;
          } else {
             // If ID is not an int (e.g. from defaults), send the name
            teacherData['department'] = departmentName;
          }
        } else {
          // No matching department found, send the name string
          // Note: Backend must handle string name if no ID is provided, 
          // or create a new department.
          teacherData['department'] = departmentName;
        }
      }
      
      // Add optional fields only if they have values
      // Format mobile number with +91 prefix
      final mobileNo = _mobileNoController.text.trim();
      final cleanPhone = mobileNo.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
      teacherData['mobile_no'] = '+91$cleanPhone';
      
      teacherData['email'] = _emailController.text.trim();
      teacherData['address'] = _addressController.text.trim();
      teacherData['blood_group'] = _bloodGroup;
      
      final subjectSpecialization = nullIfEmpty(_subjectSpecializationController.text);
      if (subjectSpecialization != null) teacherData['subject_specialization'] = subjectSpecialization;
      
      // Format emergency contact with +91 prefix
      final emergencyContact = _emergencyContactController.text.trim();
      final cleanEmergency = emergencyContact.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
      teacherData['emergency_contact'] = '+91$cleanEmergency';

      if (_isClassTeacher) {
        if (_classTeacherClass != null && _classTeacherClass!.isNotEmpty) {
          teacherData['class_teacher_class'] = _classTeacherClass;
        }
        if (_classTeacherSectionController.text.trim().isNotEmpty) {
          final s = _classTeacherSectionController.text.trim();
          teacherData['class_teacher_section'] = s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
        }
      }

      // Note: Profile photo will be sent as multipart/form-data with the request
      // The backend handles file upload directly

      // Call API to create teacher using multipart/form-data for file upload
      final apiService = ApiService();
      await apiService.initialize();
      
      // If photo is available, use multipart upload, otherwise use JSON
      // Convert Map<String, dynamic> to Map<String, String> for uploadFile
      Map<String, String>? additionalFieldsString;
      if (_photoBytes != null && _photoBytes!.isNotEmpty) {
        additionalFieldsString = <String, String>{};
        teacherData.forEach((key, value) {
          if (value != null) {
            additionalFieldsString![key] = value.toString();
          }
        });
      }
      
      final response = _photoBytes != null && _photoBytes!.isNotEmpty
          ? await apiService.uploadFile(
              Endpoints.teachers,
              fileBytes: _photoBytes!,
              fileName: 'teacher_photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
              fieldName: 'profile_photo',
              additionalFields: additionalFieldsString,
            )
          : await apiService.post(Endpoints.teachers, body: teacherData);
      
      if (!response.success) {
        final parsed = parseValidationErrors(
          data: response.data,
          errorMessage: response.error,
        );
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _formFieldErrors = parsed.fieldErrors;
          _formErrorSummary = parsed.generalMessage;
          _showError = true;
          _errorMessage = parsed.generalMessage;
        });
        return;
      }
      
      final responseData = response.data as Map<String, dynamic>? ?? {};
      
      if (!mounted) return;
      
      setState(() {
        _isSubmitting = false;
        _showSuccess = true;
        _showError = false;
        _errorMessage = '';
        _formFieldErrors = {};
        _formErrorSummary = null;
      });
      
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/teachers');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _showSuccess = false;
        _showError = true;
        _errorMessage = e.toString();
        _formErrorSummary = e.toString();
      });
    }
  }

  Future<void> _previewTeacher() async {
    final data = _previewData;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '👨‍🏫 Teacher Preview',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (data.employeeNo != null && data.employeeNo!.isNotEmpty)
                      _PreviewRow(label: 'Employee No', value: data.employeeNo),
                    _PreviewRow(
                      label: 'Name',
                      value: '${data.firstName ?? ''} ${data.lastName ?? ''}'.trim(),
                    ),
                    _PreviewRow(label: 'Department', value: data.department),
                    _PreviewRow(label: 'Mobile No', value: data.mobileNo),
                    _PreviewRow(label: 'Email', value: data.email),
                    _PreviewRow(label: 'Address', value: data.address),
                    _PreviewRow(label: 'Qualification', value: data.qualification),
                    _PreviewRow(label: 'Subject Specialization', value: data.subjectSpecialization),
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF667EEA),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close Preview'),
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isCompact = size.width < 768;
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          Container(
            width: 280,
            decoration: BoxDecoration(
              gradient: gradient,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(2, 0),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'packages/management_org/assets/Vidyarambh.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 120,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.school,
                              size: 56,
                              color: Color(0xFF667EEA),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _NavItem(
                          icon: '📊',
                          title: 'Overview',
                          onTap: () => Navigator.pushReplacementNamed(
                              context, '/dashboard'),
                        ),
                        _NavItem(
                          icon: '👨‍🏫',
                          title: 'Teachers',
                          isActive: true,
                        ),
                        _NavItem(
                          icon: '👥',
                          title: 'Students',
                          onTap: () => Navigator.pushReplacementNamed(
                              context, '/students'),
                        ),
                        _NavItem(
                          icon: '🚌',
                          title: 'Buses',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/buses'),
                        ),
                        _NavItem(
                          icon: '🎯',
                          title: 'Activities',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/activities'),
                        ),
                        _NavItem(
                          icon: '📅',
                          title: 'Events',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/events'),
                        ),
                        _NavItem(
                          icon: '📆',
                          title: 'Calendar',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/calendar'),
                        ),
                        _NavItem(
                          icon: '🔔',
                          title: 'Notifications',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/notifications'),
                        ),
                        _NavItem(
                          icon: '🛣️',
                          title: 'Bus Routes',
                          onTap: () =>
                              Navigator.pushReplacementNamed(context, '/bus-routes'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Main Content
          Expanded(
            child: Container(
              color: const Color(0xFFF5F6FA),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 40,
                            offset: const Offset(0, 20),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ApiService().userRole == 'financial'
                                      ? FeesManagementPage()
                                      : DashboardPage(),
                                ),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.2),
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.arrow_back, size: 16),
                                  SizedBox(width: 6),
                                  Text('Back to Dashboard'),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(isCompact ? 20 : 40),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                children: [
                            if (_showSuccess)
                              const _MessageBanner.success(
                                message:
                                    '✅ Teacher added successfully! Redirecting to dashboard...',
                              ),
                            if (_showError)
                              _MessageBanner.error(
                                message: _formErrorSummary ?? (_errorMessage.isNotEmpty ? _errorMessage : '❌ Error adding teacher. Please try again.'),
                              ),
                            if (_isSubmitting)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 20),
                                child: _LoadingIndicator(),
                              ),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isTwoColumns = constraints.maxWidth > 600;
                                return Wrap(
                                  spacing: 30,
                                  runSpacing: 30,
                                  children: [
                                    // Profile Photo
                                    SizedBox(
                                      width: constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Profile Photo',
                                        child: _PhotoUploader(
                                          onTap: _pickPhoto,
                                          photoBytes: _photoBytes,
                                        ),
                                      ),
                                    ),
                                    // Employee No (required)
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Employee Number *',
                                        child: TextFormField(
                                          controller: _employeeNoController,
                                          textCapitalization: TextCapitalization.characters,
                                          inputFormatters: [UpperCaseTextFormatter()],
                                          decoration: _inputDecoration(
                                            hint: 'e.g., EMP-123456',
                                            errorText: _formFieldErrors['employee_no']?.isNotEmpty == true ? _formFieldErrors['employee_no'] : null,
                                          ),
                                          validator: _validateEmployeeNo,
                                        ),
                                      ),
                                    ),
                                    // First Name *
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'First Name *',
                                        child: TextFormField(
                                          controller: _firstNameController,
                                          textCapitalization: TextCapitalization.words,
                                          inputFormatters: [CapitalizeWordsInputFormatter()],
                                          decoration: _inputDecoration(
                                            hint: "Enter teacher's first name",
                                            errorText: _formFieldErrors['first_name']?.isNotEmpty == true ? _formFieldErrors['first_name'] : null,
                                          ),
                                          validator: _validateRequiredName,
                                        ),
                                      ),
                                    ),
                                    // Last Name *
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Last Name *',
                                        child: TextFormField(
                                          controller: _lastNameController,
                                          textCapitalization: TextCapitalization.words,
                                          inputFormatters: [CapitalizeWordsInputFormatter()],
                                          decoration: _inputDecoration(
                                            hint: "Enter teacher's last name",
                                            errorText: _formFieldErrors['last_name']?.isNotEmpty == true ? _formFieldErrors['last_name'] : null,
                                          ),
                                          validator: _validateRequiredName,
                                        ),
                                      ),
                                    ),
                                    // Date of Birth
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Date of Birth *',
                                        child: InkWell(
                                          onTap: () async {
                                            final date = await showDatePicker(
                                              context: context,
                                              initialDate: DateTime.now().subtract(const Duration(days: 365 * 30)),
                                              firstDate: DateTime(1950),
                                              lastDate: DateTime.now(),
                                            );
                                            if (date != null) {
                                              setState(() => _dob = date);
                                            }
                                          },
                                          child: InputDecorator(
                                            decoration: _inputDecoration(
                                              hint: 'Select date of birth',
                                            ),
                                            child: Text(
                                              _dob != null
                                                  ? DateFormat('yyyy-MM-dd').format(_dob!)
                                                  : 'Select date of birth',
                                              style: TextStyle(
                                                color: _dob != null ? Colors.black : Colors.grey,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Gender
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Gender *',
                                        child: DropdownButtonFormField<String>(
                                          initialValue: _gender,
                                          items: const [
                                            DropdownMenuItem(value: 'Male', child: Text('Male')),
                                            DropdownMenuItem(value: 'Female', child: Text('Female')),
                                            DropdownMenuItem(value: 'Other', child: Text('Other')),
                                          ],
                                          decoration: _inputDecoration(
                                            hint: 'Select gender',
                                          ),
                                          validator: (value) => value == null ? 'Please select gender' : null,
                                          onChanged: (value) => setState(() => _gender = value),
                                        ),
                                      ),
                                    ),
                                    // Qualification
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Qualification *',
                                        child: TextFormField(
                                          controller: _qualificationController,
                                          textCapitalization: TextCapitalization.words,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s.,]')),
                                            CapitalizeWordsInputFormatter(),
                                          ],
                                          decoration: _inputDecoration(
                                            hint: 'Enter qualification (e.g., B.Ed, M.Sc)',
                                          ),
                                          validator: (value) => _validateRequiredMinLength(value, 2, 'Qualification'),
                                        ),
                                      ),
                                    ),
                                    // Experience
                                    SizedBox(
                                      width: isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Experience (Years)',
                                        child: TextFormField(
                                          controller: _experienceController,
                                          decoration: _inputDecoration(hint: 'e.g. 5'),
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          validator: _validateExperience,
                                        ),
                                      ),
                                    ),

                                    // Joining Date
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Joining Date',
                                        child: InkWell(
                                          onTap: () async {
                                            final date = await showDatePicker(
                                              context: context,
                                              initialDate: DateTime.now(),
                                              firstDate: DateTime(2000),
                                              lastDate: DateTime(2030),
                                            );
                                            if (date != null) {
                                              setState(() => _joiningDate = date);
                                            }
                                          },
                                          child: InputDecorator(
                                            decoration: _inputDecoration(
                                              hint: 'Select joining date',
                                            ),
                                            child: Text(
                                              _joiningDate != null
                                                  ? DateFormat('yyyy-MM-dd').format(_joiningDate!)
                                                  : 'Select joining date',
                                              style: TextStyle(
                                                color: _joiningDate != null ? Colors.black : Colors.grey,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Department *
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Department *',
                                        child: TextFormField(
                                          controller: _departmentController,
                                          textCapitalization: TextCapitalization.words,
                                          inputFormatters: [CapitalizeWordsInputFormatter()],
                                          decoration: _inputDecoration(
                                            hint: 'Enter department',
                                          ),
                                          validator: (value) {
                                            if (value == null || value.trim().isEmpty) {
                                              return 'Please enter a department';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                    ),
                                    // Class Teacher Assignment
                                    SizedBox(
                                      width: constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Class Teacher Assignment',
                                        child: Column(
                                          children: [
                                            CheckboxListTile(
                                              title: const Text('Assign as Class Teacher'),
                                              value: _isClassTeacher,
                                              onChanged: (value) => setState(() => _isClassTeacher = value ?? false),
                                              contentPadding: EdgeInsets.zero,
                                              controlAffinity: ListTileControlAffinity.leading,
                                            ),
                                            if (_isClassTeacher)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 10),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: DropdownButtonFormField<String>(
                                                        value: _classTeacherClass,
                                                        decoration: _inputDecoration(hint: 'Select Class'),
                                                        items: [
                                                          'Nursery',
                                                          'LKG',
                                                          'UKG',
                                                          ...List.generate(12, (index) => 'Class ${index + 1}'),
                                                        ]
                                                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                                            .toList(),
                                                        onChanged: (v) => setState(() => _classTeacherClass = v),
                                                        validator: (value) {
                                                          if (_isClassTeacher && (value == null || value.isEmpty)) {
                                                            return 'Please select a class';
                                                          }
                                                          return null;
                                                        },
                                                      ),
                                                    ),
                                                    const SizedBox(width: 20),
                                                    Expanded(
                                                      child: TextFormField(
                                                        controller: _classTeacherSectionController,
                                                        textCapitalization: TextCapitalization.characters,
                                                        inputFormatters: [CapitalizeFirstLetterFormatter()],
                                                        decoration: _inputDecoration(
                                                          hint: 'Section (optional, e.g. A)',
                                                          errorText: _formFieldErrors['class_teacher_section']?.isNotEmpty == true ? _formFieldErrors['class_teacher_section'] : null,
                                                        ),
                                                        validator: (_) => null,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // Mobile No
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Mobile Number *',
                                        child: TextFormField(
                                          controller: _mobileNoController,
                                          keyboardType: TextInputType.phone,
                                          decoration: _inputDecoration(
                                            hint: 'Enter 10-digit mobile number',
                                            prefixText: '+91 ',
                                            errorText: _formFieldErrors['mobile_no']?.isNotEmpty == true ? _formFieldErrors['mobile_no'] : null,
                                          ),
                                          validator: _validatePhone,
                                        ),
                                      ),
                                    ),
                                    // Email
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Email Address *',
                                        child: TextFormField(
                                          controller: _emailController,
                                          keyboardType: TextInputType.emailAddress,
                                          decoration: _inputDecoration(
                                            hint: 'Enter email address',
                                            helperText: 'e.g., name@example.com',
                                            errorText: _formFieldErrors['email']?.isNotEmpty == true ? _formFieldErrors['email'] : null,
                                          ),
                                          validator: _validateEmail,
                                        ),
                                      ),
                                    ),
                                    // Address
                                    SizedBox(
                                      width: constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Address *',
                                        child: TextFormField(
                                          controller: _addressController,
                                          textCapitalization: TextCapitalization.sentences,
                                          inputFormatters: [CapitalizeFirstLetterFormatter()],
                                          maxLines: 3,
                                          decoration: _inputDecoration(
                                            hint: 'Enter complete address',
                                          ),
                                          validator: (value) => _validateRequiredMinLength(value, 10, 'Address'),
                                        ),
                                      ),
                                    ),
                                    // Blood Group
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Blood Group *',
                                        child: DropdownButtonFormField<String>(
                                          initialValue: _bloodGroup,
                                          items: [
                                            const DropdownMenuItem<String>(
                                              value: null,
                                              child: Text('Select Blood Group'),
                                            ),
                                            ...bloodGroupOptions.map(
                                              (bg) => DropdownMenuItem<String>(
                                                value: bg,
                                                child: Text(bg),
                                              ),
                                            ),
                                          ],
                                          decoration: _inputDecoration(
                                            hint: 'Select blood group',
                                          ),
                                          validator: (value) => value == null ? 'Please select blood group' : null,
                                          onChanged: (value) => setState(() => _bloodGroup = value),
                                        ),
                                      ),
                                    ),
                                    // Subject Specialization
                                    SizedBox(
                                      width: constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Subject Specialization',
                                        child: TextFormField(
                                          controller: _subjectSpecializationController,
                                          textCapitalization: TextCapitalization.sentences,
                                          inputFormatters: [CapitalizeFirstLetterFormatter()],
                                          maxLines: 3,
                                          decoration: _inputDecoration(
                                            hint: 'Enter subject specialization details',
                                          ),
                                          validator: (value) => _validateMinLength(value, 5),
                                        ),
                                      ),
                                    ),
                                    // Emergency Contact
                                    SizedBox(
                                      width:
                                          isTwoColumns ? (constraints.maxWidth - 30) / 2 : constraints.maxWidth,
                                      child: _LabeledField(
                                        label: 'Emergency Contact *',
                                        child: TextFormField(
                                          controller: _emergencyContactController,
                                          keyboardType: TextInputType.phone,
                                          decoration: _inputDecoration(
                                            hint: 'Enter 10-digit emergency contact',
                                            prefixText: '+91 ',
                                          ),
                                          validator: _validatePhone,
                                        ),
                                      ),
                                    ),

                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 30),
                            Wrap(
                              spacing: 15,
                              runSpacing: 15,
                              alignment: WrapAlignment.center,
                              children: [
                                _GradientButton(
                                  label: '💾 Save Teacher',
                                  colors: const [
                                    Color(0xFF667EEA),
                                    Color(0xFF764BA2),
                                  ],
                                  onTap: _isSubmitting ? null : _submitForm,
                                ),
                                _GradientButton(
                                  label: '👁️ Preview',
                                  colors: const [
                                    Color(0xFF6C757D),
                                    Color(0xFF495057),
                                  ],
                                  onTap: _previewTeacher,
                                ),
                                _GradientButton(
                                  label: '❌ Cancel',
                                  colors: const [
                                    Color(0xFFFF6B6B),
                                    Color(0xFFEE5A52),
                                  ],
                                  onTap: () => Navigator.pushReplacementNamed(context, '/teachers'),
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
        ),
      ),
    ),
    ],
     ),
    );
}
}
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
        ),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Text(
            '👨‍🏫 Add New Teacher',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Fill in the details below to add a new teacher to the system',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }
    return null;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Optional field
    }
    // Only allow alphabets and spaces
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
      return 'Name must contain only alphabets and spaces';
    }
    return null;
  }

  String? _validateRequiredName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }
    // Only allow alphabets and spaces
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
      return 'Name must contain only alphabets and spaces';
    }
    return null;
  }

  String? _validatePhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    // Remove any spaces, hyphens, or +91 prefix
    final phone = value.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
    
    // Must be exactly 10 digits
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      return 'Phone number must be 10 digits';
    }
    
    // Must start with 6, 7, 8, or 9
    if (!RegExp(r'^[6-9]').hasMatch(phone)) {
      return 'Phone number must start with 6, 7, 8, or 9';
    }
    
    return null;
  }

  String? _validateOptionalPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Optional field
    }
    // Remove any spaces, hyphens, or +91 prefix
    final phone = value.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
    
    // Must be exactly 10 digits
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      return 'Phone number must be 10 digits';
    }
    
    // Must start with 6, 7, 8, or 9
    if (!RegExp(r'^[6-9]').hasMatch(phone)) {
      return 'Phone number must start with 6, 7, 8, or 9';
    }
    
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    // Basic email validation
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  String? _validateExperience(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Optional field
    }
    // Must be a number (allow decimals)
    final exp = double.tryParse(value.trim());
    if (exp == null) {
      return 'Experience must be a valid number';
    }
    // Reasonable range: 0-50 years
    if (exp < 0 || exp > 50) {
      return 'Experience must be between 0 and 50 years';
    }
    return null;
  }

  String? _validateEmployeeNo(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Employee number is required';
    }
    // Allow alphanumeric, hyphen, and underscore only
    if (!RegExp(r'^[a-zA-Z0-9\-_]+$').hasMatch(value.trim())) {
      return 'Employee number can only contain letters, numbers, hyphens, and underscores';
    }
    return null;
  }

  String? _validateRequiredMinLength(String? value, int minLength, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    if (value.trim().length < minLength) {
      return '$fieldName must be at least $minLength characters';
    }
    return null;
  }

  String? _validateMinLength(String? value, int minLength) {
    if (value == null || value.trim().isEmpty) {
      return null; // Optional field
    }
    if (value.trim().length < minLength) {
      return 'Must be at least $minLength characters';
    }
    return null;
  }

  InputDecoration _inputDecoration({required String hint, String? prefixText, String? helperText, String? errorText}) {
    return InputDecoration(
      hintText: hint,
      prefixText: prefixText,
      helperText: helperText,
      errorText: errorText,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE1E5E9), width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE1E5E9), width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF667EEA), width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }


class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;

  const _LabeledField({
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _PhotoUploader extends StatelessWidget {
  final VoidCallback onTap;
  final Uint8List? photoBytes;

  const _PhotoUploader({
    required this.onTap,
    required this.photoBytes,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFF667EEA),
            width: 2,
            style: BorderStyle.solid,
          ),
          color: const Color(0x1A667EEA),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_camera, size: 48, color: Color(0xFF667EEA)),
            const SizedBox(height: 10),
            const Text(
              'Click to upload photo or drag and drop',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF666666)),
            ),
            if (photoBytes != null) ...[
              const SizedBox(height: 16),
              CircleAvatar(
                radius: 50,
                backgroundImage: MemoryImage(photoBytes!),
              ),
            ],
          ],
        ),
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(colors: colors),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            label,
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

class _MessageBanner extends StatelessWidget {
  final String message;
  final List<Color> colors;

  const _MessageBanner._({
    required this.message,
    required this.colors,
  });

  const _MessageBanner.success({required String message})
      : this._(
          message: message,
          colors: const [Color(0xFF51CF66), Color(0xFF40C057)],
        );

  const _MessageBanner.error({required String message})
      : this._(
          message: message,
          colors: const [Color(0xFFFF6B6B), Color(0xFFEE5A52)],
        );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(colors: colors),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        SizedBox(
          width: 32,
          height: 32,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation(Color(0xFF667EEA)),
          ),
        ),
        SizedBox(height: 12),
        Text(
          'Saving teacher information...',
          style: TextStyle(color: Color(0xFF666666)),
        ),
      ],
    );
  }
}

class _PreviewRow extends StatelessWidget {
  final String label;
  final String? value;

  const _PreviewRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RichText(
        text: TextSpan(
          text: '$label: ',
          style: const TextStyle(
            color: Color(0xFF333333),
            fontWeight: FontWeight.w600,
          ),
          children: [
            TextSpan(
              text: (value?.isEmpty ?? true) ? 'Not provided' : value,
              style: const TextStyle(
                color: Color(0xFF555555),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TeacherPreviewData {
  final String? employeeNo;
  final String? firstName;
  final String? lastName;
  final String? department;
  final String? mobileNo;
  final String? email;
  final String? address;
  final String? qualification;
  final String? subjectSpecialization;

  const TeacherPreviewData({
    required this.employeeNo,
    required this.firstName,
    required this.lastName,
    required this.department,
    required this.mobileNo,
    required this.email,
    required this.address,
    required this.qualification,
    required this.subjectSpecialization,
  });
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
