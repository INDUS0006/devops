import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'package:core/utils/validation_errors.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';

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

class EditTeacherPage extends StatefulWidget {
  final String? employeeNo;

  const EditTeacherPage({super.key, this.employeeNo});

  @override
  State<EditTeacherPage> createState() => _EditTeacherPageState();
}

class _EditTeacherPageState extends State<EditTeacherPage> {
  final _formKey = GlobalKey<FormState>();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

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
  bool _isLoadingDepartments = false;
  String? _gender;
  String? _bloodGroup;
  bool _isClassTeacher = false;
  String? _classTeacherClass;
  // String? _classTeacherGrade;
  late final TextEditingController _classTeacherSectionController = TextEditingController();
  
  DateTime? _dob;
  DateTime? _joiningDate;
  Uint8List? _photoBytes;
  String? _profilePhotoUrl;

  bool _isSubmitting = false;
  bool _showSuccess = false;
  bool _showError = false;
  String _errorMessage = '';
  Map<String, String> _formFieldErrors = {};
  String? _formErrorSummary;



  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  Future<void> _loadTeacherData() async {
    if (widget.employeeNo == null || widget.employeeNo!.isEmpty) return;
    try {
      // Use core ApiService for authenticated requests
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.get('${Endpoints.teachers}${widget.employeeNo}/');
      
      if (!response.success || response.data == null) {
        throw Exception(response.error ?? 'Failed to load teacher');
      }
      
      final data = response.data as Map<String, dynamic>;
      
      _employeeNoController.text = data['employee_no'] as String? ?? '';
      _firstNameController.text = data['first_name'] as String? ?? '';
      _lastNameController.text = data['last_name'] as String? ?? '';
      _qualificationController.text = data['qualification'] as String? ?? '';
      // Set department - prioritize department_name if available, else try department object/string
      if (data['department_name'] != null && data['department_name'].toString().isNotEmpty) {
        _departmentController.text = data['department_name'].toString();
      } else if (data['department'] != null) {
        if (data['department'] is Map) {
          _departmentController.text = data['department']['name']?.toString() ?? '';
        } else {
          _departmentController.text = data['department'].toString();
        }
      }
      _gender = data['gender'] as String?;
      String mobile = data['mobile_no'] as String? ?? '';
      if (mobile.startsWith('+91')) mobile = mobile.replaceFirst('+91', '');
      if (mobile.startsWith('91') && mobile.length > 10) mobile = mobile.substring(2);
      _mobileNoController.text = mobile.trim();

      _emailController.text = data['email'] as String? ?? '';
      _addressController.text = data['address'] as String? ?? '';
      _bloodGroup = data['blood_group'] as String?;
      _subjectSpecializationController.text = data['subject_specialization'] as String? ?? '';

      String emergency = data['emergency_contact'] as String? ?? '';
      if (emergency.startsWith('+91')) emergency = emergency.replaceFirst('+91', '');
      if (emergency.startsWith('91') && emergency.length > 10) emergency = emergency.substring(2);
      _emergencyContactController.text = emergency.trim();
      _isClassTeacher = data['is_class_teacher'] as bool? ?? false;
      _classTeacherClass = data['class_teacher_class'] as String?;
      if (_classTeacherClass != null && RegExp(r'^\d+$').hasMatch(_classTeacherClass!)) {
        _classTeacherClass = 'Class $_classTeacherClass';
      }
      final sectionRaw = data['class_teacher_section'] as String? ?? '';
      _classTeacherSectionController.text = sectionRaw.isEmpty ? '' : sectionRaw[0].toUpperCase() + sectionRaw.substring(1);
      
      if (data['dob'] != null) {
        _dob = DateTime.tryParse(data['dob']);
      }
      if (data['joining_date'] != null) {
        _joiningDate = DateTime.tryParse(data['joining_date']);
      }
      _experienceController.text = data['experience']?.toString() ?? '';
      _profilePhotoUrl = data['profile_photo_url']?.toString();
      if (_profilePhotoUrl != null && _profilePhotoUrl!.trim().isEmpty) _profilePhotoUrl = null;

      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load teacher: $e')),
      );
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

    setState(() {
      _isSubmitting = true;
      _showSuccess = false;
      _showError = false;
      _errorMessage = '';
    });

    try {
      // Note: Profile photo will be sent as multipart/form-data with the request
      // The backend handles file upload directly

      // Helper function to convert empty strings to null
      String? nullIfEmpty(String? value) {
        if (value == null || value.trim().isEmpty) return null;
        return value.trim();
      }

      final payload = <String, dynamic>{
        'employee_no': _employeeNoController.text.trim(),
        'first_name': _firstNameController.text.trim(),
        'last_name': _lastNameController.text.trim(),
        'qualification': _qualificationController.text.trim(),
        'department_name': _departmentController.text.trim(),
        'joining_date': _joiningDate != null 
            ? DateFormat('yyyy-MM-dd').format(_joiningDate!) 
            : null,
        'dob': _dob != null 
            ? DateFormat('yyyy-MM-dd').format(_dob!) 
            : null,
        'gender': _gender,
        'department': _departmentController.text.trim(),
        'address': _addressController.text.trim(),
        'blood_group': _bloodGroup,
        'is_class_teacher': _isClassTeacher,
        if (_isClassTeacher && _classTeacherClass != null && _classTeacherClass!.isNotEmpty) 
          'class_teacher_class': _classTeacherClass,
        if (_isClassTeacher && _classTeacherSectionController.text.isNotEmpty) 
          'class_teacher_section': _capitalizeFirst(_classTeacherSectionController.text.trim()),
        'subject_specialization': nullIfEmpty(_subjectSpecializationController.text),
        'experience': nullIfEmpty(_experienceController.text),
      };

      // Format mobile number with +91 prefix
      final mobileNo = nullIfEmpty(_mobileNoController.text);
      if (mobileNo != null) {
        final cleanPhone = mobileNo.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
        payload['mobile_no'] = '+91$cleanPhone';
      }

      final email = nullIfEmpty(_emailController.text);
      if (email != null) payload['email'] = email;
      
      // Format emergency contact with +91 prefix
      final emergencyContact = _emergencyContactController.text.trim();
      final cleanEmergency = emergencyContact.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
      payload['emergency_contact'] = '+91$cleanEmergency';

      if (widget.employeeNo != null && widget.employeeNo!.isNotEmpty) {
        // Use core ApiService for authenticated requests
        final apiService = ApiService();
        await apiService.initialize();
        
        // If photo is available, use multipart upload, otherwise use JSON
        // Convert Map<String, dynamic> to Map<String, String> for uploadFile
        Map<String, String>? additionalFieldsString;
        if (_photoBytes != null && _photoBytes!.isNotEmpty) {
          additionalFieldsString = <String, String>{};
          payload.forEach((key, value) {
            if (value != null) {
              additionalFieldsString![key] = value.toString();
            }
          });
        }
        
        final response = _photoBytes != null && _photoBytes!.isNotEmpty
            ? await apiService.uploadFile(
                '${Endpoints.teachers}${widget.employeeNo}/',
                fileBytes: _photoBytes!,
                fileName: 'teacher_photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
                fieldName: 'profile_photo',
                method: 'PUT',
                additionalFields: additionalFieldsString,
              )
            : await apiService.put('${Endpoints.teachers}${widget.employeeNo}/', body: payload);
        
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
          await _showResultDialog(context, success: false, message: parsed.generalMessage);
          return;
        }
      }

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formFieldErrors = {};
        _formErrorSummary = null;
        _showSuccess = true;
        _showError = false;
      });
      await _showResultDialog(context, success: true, message: 'Teacher updated successfully.');
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/teachers');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _formFieldErrors = {};
        _formErrorSummary = null;
        _showError = true;
        _errorMessage = 'Error updating teacher: $e';
      });
      await _showResultDialog(context, success: false, message: _errorMessage);
    }
  }

  Future<void> _showResultDialog(BuildContext context, {required bool success, required String message}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(success ? 'Success' : 'Error'),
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

  static String _capitalizeFirst(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  void _previewTeacher() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('👨‍🏫 Teacher Preview'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PreviewItem('Employee No', _employeeNoController.text),
              _PreviewItem('Name', '${_firstNameController.text} ${_lastNameController.text}'.trim()),
              _PreviewItem('Department', _departmentController.text),
              _PreviewItem('Gender', _gender ?? 'Not provided'),
              _PreviewItem('Mobile No', _mobileNoController.text),
              _PreviewItem('Email', _emailController.text),
              _PreviewItem('Address', _addressController.text),
              _PreviewItem('Blood Group', _bloodGroup ?? 'Not provided'),
              _PreviewItem('Qualification', _qualificationController.text),
              _PreviewItem('Subject Specialization', _subjectSpecializationController.text),
              _PreviewItem('Emergency Contact', _emergencyContactController.text),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF667EEA),
              foregroundColor: Colors.white,
            ),
            child: const Text('Close Preview'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showSidebar = MediaQuery.sizeOf(context).width >= 1100;
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final mainContent = Container(
      color: const Color(0xFFF5F6FA),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              if (!showSidebar) _buildMobileBar(context),
              _Header(gradient: gradient),
              _FormCard(
                        formKey: _formKey,
                        gradient: gradient,
                        employeeNoController: _employeeNoController,
                        firstNameController: _firstNameController,
                        lastNameController: _lastNameController,
                        qualificationController: _qualificationController,
                        departmentController: _departmentController,

                        gender: _gender,
                        onGenderChanged: (value) {
                          setState(() {
                            _gender = value;
                          });
                        },
                        dob: _dob,
                        onDobChanged: (value) {
                          setState(() {
                            _dob = value;
                          });
                        },
                        joiningDate: _joiningDate,
                        onJoiningDateChanged: (value) {
                          setState(() {
                            _joiningDate = value;
                          });
                        },
                        mobileNoController: _mobileNoController,
                        emailController: _emailController,
                        addressController: _addressController,
                        bloodGroup: _bloodGroup,
                        onBloodGroupChanged: (value) => setState(() => _bloodGroup = value),
                        isClassTeacher: _isClassTeacher,
                        onIsClassTeacherChanged: (value) {
                          setState(() {
                            _isClassTeacher = value;
                            if (!value) {
                              _classTeacherClass = null;
                              _classTeacherSectionController.clear();
                            }
                          });
                        },
                        classTeacherClass: _classTeacherClass,
                        onClassTeacherClassChanged: (value) {
                          setState(() {
                            _classTeacherClass = value;
                          });
                        },
                        classTeacherSectionController: _classTeacherSectionController,
                        subjectSpecializationController: _subjectSpecializationController,
                        emergencyContactController: _emergencyContactController,
                        experienceController: _experienceController,
                        photoBytes: _photoBytes,
                        profilePhotoUrl: _profilePhotoUrl,
                        onPickPhoto: _pickPhoto,
                        isSubmitting: _isSubmitting,
                        showSuccess: _showSuccess,
                        showError: _showError,
                        errorMessage: _errorMessage,
                        fieldErrors: _formFieldErrors,
                        formErrorSummary: _formErrorSummary,
                        onSubmit: _submitForm,
                        onPreview: _previewTeacher,
                      ),
                    ],
                  ),
                ),
              ),
    );
    return showSidebar
        ? Scaffold(
            body: Row(
              children: [
                ManagementSidebar(gradient: gradient, activeRoute: '/teachers'),
                Expanded(child: mainContent),
              ],
            ),
          )
        : Scaffold(
            key: _scaffoldKey,
            drawer: Drawer(
              child: SizedBox(
                width: 280,
                child: ManagementSidebar(gradient: gradient, activeRoute: '/teachers'),
              ),
            ),
            body: SizedBox.expand(child: mainContent),
          );
  }

  Widget _buildMobileBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            tooltip: 'Menu',
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Edit Teacher',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}



class _Header extends StatelessWidget {
  final LinearGradient gradient;

  const _Header({required this.gradient});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Edit Teacher',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          Row(
            children: [
              SchoolProfileHeader(apiService: ApiService()),
              const SizedBox(width: 15),
              ElevatedButton.icon(
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pushReplacementNamed(context, '/teachers');
                  }
                },
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Teachers'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[700],
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final LinearGradient gradient;
  final TextEditingController employeeNoController;
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController qualificationController;
  final TextEditingController departmentController;
  final String? gender;
  final ValueChanged<String?> onGenderChanged;
  final DateTime? dob;
  final ValueChanged<DateTime?> onDobChanged;
  final DateTime? joiningDate;
  final ValueChanged<DateTime?> onJoiningDateChanged;
  final TextEditingController mobileNoController;
  final TextEditingController emailController;
  final TextEditingController addressController;
  final String? bloodGroup;
  final ValueChanged<String?> onBloodGroupChanged;
  final bool isClassTeacher;
  final ValueChanged<bool> onIsClassTeacherChanged;
  final String? classTeacherClass;
  final ValueChanged<String?> onClassTeacherClassChanged;
  final TextEditingController classTeacherSectionController;
  final TextEditingController subjectSpecializationController;
  final TextEditingController emergencyContactController;
  final TextEditingController experienceController;
  final Uint8List? photoBytes;
  final String? profilePhotoUrl;
  final Future<void> Function() onPickPhoto;
  final bool isSubmitting;
  final bool showSuccess;
  final bool showError;
  final String errorMessage;
  final Map<String, String> fieldErrors;
  final String? formErrorSummary;
  final Future<void> Function() onSubmit;
  final VoidCallback onPreview;

  _FormCard({
    required this.formKey,
    required this.gradient,
    required this.employeeNoController,
    required this.firstNameController,
    required this.lastNameController,
    required this.qualificationController,
    required this.departmentController,
    required this.gender,
    required this.onGenderChanged,
    required this.dob,
    required this.onDobChanged,
    required this.joiningDate,
    required this.onJoiningDateChanged,
    required this.mobileNoController,
    required this.emailController,
    required this.addressController,
    required this.bloodGroup,
    required this.onBloodGroupChanged,
    required this.isClassTeacher,
    required this.onIsClassTeacherChanged,
    required this.classTeacherClass,
    required this.onClassTeacherClassChanged,
    required this.classTeacherSectionController,
    required this.subjectSpecializationController,
    required this.emergencyContactController,
    required this.experienceController,
    required this.photoBytes,
    this.profilePhotoUrl,
    required this.onPickPhoto,
    required this.isSubmitting,
    required this.showSuccess,
    required this.showError,
    required this.errorMessage,
    this.fieldErrors = const {},
    this.formErrorSummary,
    required this.onSubmit,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      constraints: const BoxConstraints(maxWidth: 800),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Column(
                children: [
                  Text(
                    '👨‍🏫 Edit Teacher Information',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            if (showSuccess)
              _MessageBanner(
                gradientColors: const [Color(0xFF51CF66), Color(0xFF40C057)],
                icon: Icons.check_circle,
                text: '✅ Teacher information updated successfully!',
              ),
            if (showError)
              _MessageBanner(
                gradientColors: const [Color(0xFFFF6B6B), Color(0xFFEE5A52)],
                icon: Icons.error,
                text: '❌ $errorMessage',
              ),
            if (formErrorSummary != null && formErrorSummary!.isNotEmpty)
              _MessageBanner(
                gradientColors: const [Color(0xFFFF6B6B), Color(0xFFEE5A52)],
                icon: Icons.warning_amber,
                text: formErrorSummary!,
              ),
            _PhotoUpload(
              gradient: gradient,
              photoBytes: photoBytes,
              profilePhotoUrl: profilePhotoUrl,
              onPickPhoto: onPickPhoto,
            ),
            const SizedBox(height: 20),
            // Employee Number
            TextFormField(
              controller: employeeNoController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Employee Number *',
                hintText: 'e.g., EMP-123456',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.work),
                errorText: fieldErrors['employee_no']?.isNotEmpty == true ? fieldErrors['employee_no'] : null,
              ),
              validator: _validateEmployeeNo,
            ),
            const SizedBox(height: 20),
            // First Name and Last Name
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: firstNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'First Name *',
                      hintText: 'Enter first name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.person),
                      errorText: fieldErrors['first_name']?.isNotEmpty == true ? fieldErrors['first_name'] : null,
                    ),
                    validator: _validateRequiredName,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: TextFormField(
                    controller: lastNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Last Name *',
                      hintText: 'Enter last name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.person_outline),
                      errorText: fieldErrors['last_name']?.isNotEmpty == true ? fieldErrors['last_name'] : null,
                    ),
                    validator: _validateRequiredName,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Date of Birth and Gender
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: dob ?? DateTime.now().subtract(const Duration(days: 365 * 30)),
                        firstDate: DateTime(1950),
                        lastDate: DateTime.now(),
                      );
                      if (date != null) {
                        onDobChanged(date);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Date of Birth *',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.calendar_today),
                      ),
                      child: Text(
                        dob != null
                            ? DateFormat('yyyy-MM-dd').format(dob!)
                            : 'Select date of birth',
                        style: TextStyle(
                          color: dob != null ? Colors.black : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                      labelText: 'Gender',
                      hintText: 'Select Gender',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.people),
                    ),
                    value: gender,
                    items: const [
                      DropdownMenuItem(value: 'Male', child: Text('Male')),
                      DropdownMenuItem(value: 'Female', child: Text('Female')),
                      DropdownMenuItem(value: 'Other', child: Text('Other')),
                    ],
                    onChanged: onGenderChanged,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please select gender';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Qualification and Joining Date
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: qualificationController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Qualification *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.school),
                    ),
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    validator: (value) {
                      final err = _validateRequiredMinLength(value, 2, 'Qualification');
                      if (err != null) return err;
                      final fc = validateFirstLetterCapital(value);
                      if (fc != null) return fc;
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: joiningDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2030),
                      );
                      if (date != null) {
                        onJoiningDateChanged(date);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Joining Date',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.event),
                      ),
                      child: Text(
                        joiningDate != null
                            ? DateFormat('yyyy-MM-dd').format(joiningDate!)
                            : 'Select joining date',
                        style: TextStyle(
                          color: joiningDate != null ? Colors.black : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: TextFormField(
                    controller: experienceController,
                    decoration: InputDecoration(
                      labelText: 'Experience (Years)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.history),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: _validateExperience,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Department
            // Department
            TextFormField(
              controller: departmentController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Department *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.business),
              ),
              inputFormatters: [CapitalizeWordsInputFormatter()],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a department';
                }
                final fc = validateFirstLetterCapital(value);
                if (fc != null) return fc;
                return null;
              },
            ),
            const SizedBox(height: 20),
            // Mobile No and Email
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: mobileNoController,
                    decoration: InputDecoration(
                      labelText: 'Mobile Number',
                      prefixText: '+91 ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.phone),
                      errorText: fieldErrors['mobile_no']?.isNotEmpty == true ? fieldErrors['mobile_no'] : null,
                    ),
                    keyboardType: TextInputType.phone,
                    validator: _validatePhone,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: TextFormField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.email),
                      errorText: fieldErrors['email']?.isNotEmpty == true ? fieldErrors['email'] : null,
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: _validateEmail,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Address *
            TextFormField(
              controller: addressController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Address *',
                hintText: 'Enter complete address',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.location_on),
              ),
              maxLines: 3,
              inputFormatters: [CapitalizeFirstLetterFormatter()],
              validator: (value) {
                final err = _validateRequiredMinLength(value, 10, 'Address');
                if (err != null) return err;
                final fc = validateFirstLetterCapital(value);
                if (fc != null) return fc;
                return null;
              },
            ),
            const SizedBox(height: 20),
            // Blood Group *
            SizedBox(
              width: double.infinity,
              child: DropdownButtonFormField<String>(
                value: bloodGroup,
                items: bloodGroupOptions.map(
                  (bg) => DropdownMenuItem<String>(
                    value: bg,
                    child: Text(bg),
                  ),
                ).toList(),
                decoration: InputDecoration(
                  labelText: 'Blood Group *',
                  hintText: 'Select Blood Group',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.bloodtype),
                ),
                onChanged: onBloodGroupChanged,
                validator: (value) => value == null ? 'Please select blood group' : null,
              ),
            ),
            const SizedBox(height: 20),
            // Class Teacher Assignment Section
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('Is Class Teacher'),
                    value: isClassTeacher,
                    onChanged: (value) {
                      onIsClassTeacherChanged(value ?? false);
                    },
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            if (isClassTeacher) ...[
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'Class *',
                        hintText: 'Select Class',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.school),
                      ),
                      value: classTeacherClass,
                      items: [
                        ...['Nursery', 'LKG', 'UKG'].map((c) => DropdownMenuItem(value: c, child: Text(c))),
                        ...List.generate(12, (index) => 'Class ${index + 1}')
                            .map((c) => DropdownMenuItem(value: c, child: Text(c))),
                      ],
                      onChanged: onClassTeacherClassChanged,
                      validator: (value) {
                        if (isClassTeacher && (value == null || value.isEmpty)) {
                          return 'Please select a class';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: TextFormField(
                      controller: classTeacherSectionController,
                      decoration: InputDecoration(
                        labelText: 'Section (optional)',
                        hintText: 'e.g. A',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.star),
                        errorText: fieldErrors['class_teacher_section']?.isNotEmpty == true ? fieldErrors['class_teacher_section'] : null,
                      ),
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                        _CapitalizeFirstFormatter(),
                      ],
                      validator: (_) => null,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            // Subject Specialization
            TextFormField(
              controller: subjectSpecializationController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Subject Specialization',
                hintText: 'Enter subject specialization details',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
                prefixIcon: const Icon(Icons.star),
              ),
              maxLines: 3,
              inputFormatters: [CapitalizeFirstLetterFormatter()],
              validator: (value) {
                final err = _validateMinLength(value, 5);
                if (err != null) return err;
                final fc = validateFirstLetterCapital(value);
                if (fc != null) return fc;
                return null;
              },
            ),
            const SizedBox(height: 20),
            // Emergency Contact *
            TextFormField(
              controller: emergencyContactController,
                decoration: InputDecoration(
                  labelText: 'Emergency Contact *',
                  prefixText: '+91 ',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.emergency),
                  errorText: fieldErrors['emergency_contact']?.isNotEmpty == true ? fieldErrors['emergency_contact'] : null,
                ),
              keyboardType: TextInputType.phone,
              validator: _validatePhone,
            ),
            const SizedBox(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: isSubmitting ? null : onSubmit,
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.save),
                  label: Text(isSubmitting ? 'Updating...' : 'Update Teacher'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF667EEA),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                ),
                const SizedBox(width: 15),
                ElevatedButton.icon(
                  onPressed: onPreview,
                  icon: const Icon(Icons.preview),
                  label: const Text('Preview'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD93D),
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                ),
                const SizedBox(width: 15),
                ElevatedButton.icon(
                  onPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    } else {
                      Navigator.pushReplacementNamed(context, '/teachers');
                    }
                  },
                  icon: const Icon(Icons.cancel),
                  label: const Text('Cancel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B6B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          ],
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

class _MessageBanner extends StatelessWidget {
  final List<Color> gradientColors;
  final IconData icon;
  final String text;

  const _MessageBanner({
    required this.gradientColors,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradientColors),
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingBanner extends StatelessWidget {
  final String text;

  const _LoadingBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 4,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667EEA)),
            ),
          ),
          const SizedBox(height: 15),
          Text(text),
        ],
      ),
    );
  }
}

class _PhotoUpload extends StatelessWidget {
  final LinearGradient gradient;
  final Uint8List? photoBytes;
  final String? profilePhotoUrl;
  final Future<void> Function() onPickPhoto;

  const _PhotoUpload({
    required this.gradient,
    required this.photoBytes,
    this.profilePhotoUrl,
    required this.onPickPhoto,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: onPickPhoto,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (photoBytes != null)
              ClipOval(
                child: Image.memory(
                  photoBytes!,
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              )
            else if (profilePhotoUrl != null && profilePhotoUrl!.trim().isNotEmpty)
              ClipOval(
                child: Image.network(
                  profilePhotoUrl!,
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      gradient: gradient,
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.photo_camera, color: Colors.white, size: 40),
                    ),
                  ),
                ),
              )
            else
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: gradient,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.photo_camera, color: Colors.white, size: 40),
                ),
              ),
            const SizedBox(height: 15),
            const Text(
              'Tap to upload new photo or drag and drop',
              style: TextStyle(
                color: Color(0xFF667EEA),
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewItem extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewItem(this.label, this.value);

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
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}

// Validation functions
String? _validateName(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null; // Optional field
  }
  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
    return 'Name must contain only alphabets and spaces';
  }
  return null;
}

String? _validateRequiredName(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'This field is required';
  }
  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) {
    return 'Name must contain only alphabets and spaces';
  }
  final fc = validateFirstLetterCapital(value);
  if (fc != null) return fc;
  return null;
}

String? _validatePhone(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Phone number is required';
  }
  final phone = value.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
  if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
    return 'Phone number must be exactly 10 digits.';
  }
  if (!RegExp(r'^[6-9]').hasMatch(phone)) {
    return 'Phone number must start with 6, 7, 8, or 9';
  }
  return null;
}

String? _validateOptionalPhone(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null; // Optional field
  }
  final phone = value.replaceAll(RegExp(r'[\s\-+]'), '').replaceAll('91', '');
  if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
    return 'Phone number must be exactly 10 digits.';
  }
  if (!RegExp(r'^[6-9]').hasMatch(phone)) {
    return 'Phone number must start with 6, 7, 8, or 9';
  }
  return null;
}

String? _validateEmail(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Email is required';
  }
  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value.trim())) {
    return 'Please enter a valid email address';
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

String? _validateExperience(String? value) {
  if (value == null || value.trim().isEmpty) {
    return null; // Optional field
  }
  final exp = double.tryParse(value.trim());
  if (exp == null) {
    return 'Please enter a valid number';
  }
  if (exp < 0 || exp > 50) {
    return 'Experience must be between 0 and 50 years';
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

String? _validateEmployeeNo(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'Employee number is required';
  }
  if (!RegExp(r'^[a-zA-Z0-9\-_]+$').hasMatch(value.trim())) {
    return 'Alphanumeric, hyphen, and underscores only';
  }
  return null;
}

/// Ensures the first character of the section field is uppercase.
class _CapitalizeFirstFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final t = newValue.text;
    final capped = t[0].toUpperCase() + t.substring(1);
    if (capped == t) return newValue;
    return TextEditingValue(
      text: capped,
      selection: TextSelection.collapsed(offset: capped.length),
    );
  }
}
