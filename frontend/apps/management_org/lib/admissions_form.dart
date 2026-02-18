import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:management_org/admissions.dart'; // For Admission model
import 'package:core/utils/capitalization_formatters.dart';

// -- AdmissionForm Widget --
// A self-contained widget that manages its own controllers and state.
// This prevents "TextEditingController used after disposed" errors when
// switching between pages or closing dialogs.

class AdmissionForm extends StatefulWidget {
  final Admission? initialData;
  final Function(Map<String, dynamic> data, Uint8List? photoBytes) onSubmit;
  final bool isSubmitting;
  final String submitLabel;
  /// Validation errors from API (field key -> message). Shown under each field.
  final Map<String, String>? fieldErrors;
  /// General error message shown at top of form when validation fails.
  final String? formErrorSummary;

  const AdmissionForm({
    super.key,
    this.initialData,
    required this.onSubmit,
    this.isSubmitting = false,
    this.submitLabel = 'Submit',
    this.fieldErrors,
    this.formErrorSummary,
  });

  @override
  State<AdmissionForm> createState() => _AdmissionFormState();
}

class _AdmissionFormState extends State<AdmissionForm> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  late TextEditingController _studentIdController;
  late TextEditingController _admissionNoController;
  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _fatherNameController;
  late TextEditingController _motherNameController;
  late TextEditingController _guardianNameController;
  late TextEditingController _fatherPhoneController;
  late TextEditingController _motherPhoneController;
  late TextEditingController _addressController;
  late TextEditingController _emailController;
  late TextEditingController _prevSchoolController;
  late TextEditingController _emergencyContactController;
  late TextEditingController _medicalInfoController;
  late TextEditingController _remarksController;

  // State Variables
  String? _selectedGender;
  String? _selectedClass;
  String? _selectedSection;
  String? _selectedBloodGroup;
  String? _selectedCategory;
  DateTime? _selectedDob;
  Uint8List? _photoBytes;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    
    _studentIdController = TextEditingController(text: data?.studentId);
    _admissionNoController = TextEditingController(text: data?.admissionNumber);
    final nameParts = (data?.studentName ?? '').split(' ');
    _firstNameController = TextEditingController(text: nameParts.isNotEmpty ? nameParts.first : '');
    _lastNameController = TextEditingController(text: nameParts.length > 1 
        ? nameParts.sublist(1).join(' ') 
        : '');
    _fatherNameController = TextEditingController(text: data?.fatherName);
    _motherNameController = TextEditingController(text: data?.motherName);
    _guardianNameController = TextEditingController(text: data?.guardianName);
    _fatherPhoneController = TextEditingController(text: data?.fatherPhone?.replaceFirst('+91', ''));
    _motherPhoneController = TextEditingController(text: data?.motherPhone?.replaceFirst('+91', ''));
    _addressController = TextEditingController(text: data?.address);
    _emailController = TextEditingController(text: data?.email);
    _prevSchoolController = TextEditingController(text: data?.previousSchool);
    _emergencyContactController = TextEditingController(text: data?.emergencyContact?.replaceFirst('+91', ''));
    _medicalInfoController = TextEditingController(text: data?.medicalInformation);
    _remarksController = TextEditingController(text: data?.remarks);

    _selectedGender = data?.gender;
    // Normalize class format (e.g., "8" -> "Class 8") to match dropdown items
    String? rawClass = data?.applyingClass;
    if (rawClass != null && RegExp(r'^\d+$').hasMatch(rawClass)) {
      _selectedClass = 'Class $rawClass';
    } else {
      _selectedClass = rawClass;
    }
    _selectedSection = data?.section;
    _selectedBloodGroup = data?.bloodGroup;
    _selectedCategory = data?.category;
    _selectedDob = data?.dateOfBirth;
    
    // Photo handling - we don't load bytes from URL here, just UI placeholder logic
    // The parent widget handles passing initial photo URL if needed, but here we just
    // manage the NEW photo bytes picked by user.
  }

  @override
  void dispose() {
    _studentIdController.dispose();
    _admissionNoController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _fatherNameController.dispose();
    _motherNameController.dispose();
    _guardianNameController.dispose();
    _fatherPhoneController.dispose();
    _motherPhoneController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _prevSchoolController.dispose();
    _emergencyContactController.dispose();
    _medicalInfoController.dispose();
    _remarksController.dispose();
    super.dispose();
  }
  
  Future<void> _pickPhoto() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      final bytes = await image.readAsBytes();
      if (mounted) {
        setState(() {
          _photoBytes = bytes;
        });
      }
    }
  }

  Future<void> _pickDate(bool isDob) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isDob) _selectedDob = picked;
      });
    }
  }

  void _handleSubmit() {
    if (_formKey.currentState!.validate()) {
      
       // Helper to format phone
       String formatPhone(String phone) {
           phone = phone.trim();
           if (phone.isEmpty) return '';
           if (phone.startsWith('+')) return phone;
           return '+91$phone';
       }

      final data = {
        'student_id': _studentIdController.text.trim(),
        'admission_number': _admissionNoController.text.trim(),
        'student_name': '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'.trim(),
        'father_name': _fatherNameController.text.trim(),
        'mother_name': _motherNameController.text.trim(),
        'guardian_name': _guardianNameController.text.trim(),
        'father_phone': formatPhone(_fatherPhoneController.text),
        'mother_phone': formatPhone(_motherPhoneController.text),
        'address': _addressController.text.trim(),
        'email': _emailController.text.trim(),
        'previous_school': _prevSchoolController.text.trim(),
        'emergency_contact': formatPhone(_emergencyContactController.text),
        'medical_information': _medicalInfoController.text.trim(),
        'remarks': _remarksController.text.trim(),
        'gender': _selectedGender,
        'applying_class': _selectedClass,
        'section': _selectedSection,
        'blood_group': _selectedBloodGroup,
        'category': _selectedCategory,
        'date_of_birth': _selectedDob != null ? DateFormat('yyyy-MM-dd').format(_selectedDob!) : null,
        // Helper to format phone if needed happens in parent or here?
        // Let's keep raw values here and parent formats them for API if needed, 
        // OR format them here. Parent had logic for +91. Let's do it here.
      };
      
      widget.onSubmit(data, _photoBytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 600;
            const rowGap = 12.0;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            if (widget.formErrorSummary != null && widget.formErrorSummary!.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.formErrorSummary!,
                        style: TextStyle(color: Colors.red.shade800, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // Photo Upload
             Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.grey[200],
                    child: _photoBytes != null
                        ? ClipOval(
                            child: Image.memory(
                              _photoBytes!,
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                            ),
                          )
                        : (widget.initialData?.profilePhotoUrl != null && widget.initialData!.profilePhotoUrl!.isNotEmpty
                            ? ClipOval(
                                child: Image.network(
                                  widget.initialData!.profilePhotoUrl!,
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                  errorBuilder: (ctx, err, stack) => const Icon(Icons.person, size: 50, color: Colors.grey),
                                ),
                              )
                            : const Icon(Icons.person, size: 50, color: Colors.grey)),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: InkWell(
                      onTap: _pickPhoto,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFF667EEA),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.edit, size: 20, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            // Fields - Reused structure from original file
            if (isNarrow) ...[
              TextFormField(
                controller: _studentIdController,
                decoration: InputDecoration(
                  labelText: 'Student ID *',
                  hintText: 'e.g., STUD-123456',
                  errorText: widget.fieldErrors?['student_id'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [UpperCaseTextFormatter()],
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
              const SizedBox(height: rowGap),
              TextFormField(
                controller: _admissionNoController,
                decoration: InputDecoration(
                  labelText: 'Admission Number *',
                  hintText: 'e.g., ADM-2026-001',
                  errorText: widget.fieldErrors?['admission_number'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [UpperCaseTextFormatter()],
                validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _studentIdController,
                      decoration: InputDecoration(
                        labelText: 'Student ID *',
                        hintText: 'e.g., STUD-123456',
                        errorText: widget.fieldErrors?['student_id'],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [UpperCaseTextFormatter()],
                      validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: TextFormField(
                      controller: _admissionNoController,
                      decoration: InputDecoration(
                        labelText: 'Admission Number *',
                        hintText: 'e.g., ADM-2026-001',
                        errorText: widget.fieldErrors?['admission_number'],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [UpperCaseTextFormatter()],
                      validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 15),
            if (isNarrow) ...[
              TextFormField(
                controller: _firstNameController,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [CapitalizeWordsInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'First Name *',
                  errorText: widget.fieldErrors?['student_name'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                validator: (v) {
                  if (v?.isEmpty ?? true) return 'Required';
                  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                  final fc = validateFirstLetterCapital(v);
                  if (fc != null) return fc;
                  return null;
                },
              ),
              const SizedBox(height: rowGap),
              TextFormField(
                controller: _lastNameController,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [CapitalizeWordsInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Last Name *',
                  errorText: widget.fieldErrors?['student_name'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                validator: (v) {
                  if (v?.isEmpty ?? true) return 'Required';
                  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                  final fc = validateFirstLetterCapital(v);
                  if (fc != null) return fc;
                  return null;
                },
              ),
            ] else
              Row(
                children: [
                  Expanded(child: TextFormField(
                    controller: _firstNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'First Name *',
                      errorText: widget.fieldErrors?['student_name'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Required';
                      if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  )),
                  const SizedBox(width: 15),
                  Expanded(child: TextFormField(
                    controller: _lastNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Last Name *',
                      errorText: widget.fieldErrors?['student_name'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Required';
                      if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  )),
                ],
              ),
            const SizedBox(height: 15),
            if (isNarrow) ...[
              TextFormField(
                controller: _fatherNameController,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [CapitalizeWordsInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Father Name *',
                  errorText: widget.fieldErrors?['father_name'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                validator: (v) {
                  if (v?.isEmpty ?? true) return 'Required';
                  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                  return null;
                },
              ),
              const SizedBox(height: rowGap),
              TextFormField(
                controller: _motherNameController,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [CapitalizeWordsInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'Mother Name *',
                  errorText: widget.fieldErrors?['mother_name'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                validator: (v) {
                  if (v?.isEmpty ?? true) return 'Required';
                  if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                  final fc = validateFirstLetterCapital(v);
                  if (fc != null) return fc;
                  return null;
                },
              ),
            ] else
              Row(
                children: [
                  Expanded(child: TextFormField(
                    controller: _fatherNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Father Name *',
                      errorText: widget.fieldErrors?['father_name'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Required';
                      if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  )),
                  const SizedBox(width: 15),
                  Expanded(child: TextFormField(
                    controller: _motherNameController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Mother Name *',
                      errorText: widget.fieldErrors?['mother_name'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Required';
                      if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(v!)) return 'Alphabets only';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  )),
                ],
              ),
            const SizedBox(height: 15),
            if (isNarrow) ...[
              TextFormField(
                controller: _fatherPhoneController,
                decoration: InputDecoration(
                  labelText: 'Father Phone *',
                  prefixText: '+91 ',
                  errorText: widget.fieldErrors?['father_phone'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                validator: (v) => (v == null || v.isEmpty) ? 'This field is required' : (v.length != 10 ? 'Phone number must be exactly 10 digits.' : null),
              ),
              const SizedBox(height: rowGap),
              TextFormField(
                controller: _motherPhoneController,
                decoration: InputDecoration(
                  labelText: 'Mother Phone *',
                  prefixText: '+91 ',
                  errorText: widget.fieldErrors?['mother_phone'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                validator: (v) => (v == null || v.isEmpty) ? 'This field is required' : (v.length != 10 ? 'Phone number must be exactly 10 digits.' : null),
              ),
            ] else
              Row(
                children: [
                  Expanded(child: TextFormField(
                    controller: _fatherPhoneController,
                    decoration: InputDecoration(
                      labelText: 'Father Phone *',
                      prefixText: '+91 ',
                      errorText: widget.fieldErrors?['father_phone'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                    validator: (v) => (v == null || v.isEmpty) ? 'This field is required' : (v.length != 10 ? 'Phone number must be exactly 10 digits.' : null),
                  )),
                  const SizedBox(width: 15),
                  Expanded(child: TextFormField(
                    controller: _motherPhoneController,
                    decoration: InputDecoration(
                      labelText: 'Mother Phone *',
                      prefixText: '+91 ',
                      errorText: widget.fieldErrors?['mother_phone'],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                    validator: (v) => (v == null || v.isEmpty) ? 'This field is required' : (v.length != 10 ? 'Phone number must be exactly 10 digits.' : null),
                  )),
                ],
              ),
            const SizedBox(height: 15),
             TextFormField(
                  controller: _guardianNameController,
                  decoration: InputDecoration(
                    labelText: 'Guardian Name (optional)',
                    hintText: 'Any letters, numbers or symbols',
                    errorText: widget.fieldErrors?['guardian_name'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
            ),
            const SizedBox(height: 15),
            if (isNarrow) ...[
              InkWell(
                onTap: () => _pickDate(true),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Date of Birth *',
                    errorText: widget.fieldErrors?['date_of_birth'],
                    suffixIcon: const Icon(Icons.calendar_today),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  child: Text(
                    _selectedDob != null ? DateFormat('yyyy-MM-dd').format(_selectedDob!) : 'yyyy-mm-dd',
                    style: TextStyle(color: _selectedDob != null ? Colors.black : Colors.grey),
                  ),
                ),
              ),
              const SizedBox(height: rowGap),
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: 'Gender *',
                  errorText: widget.fieldErrors?['gender'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                value: _selectedGender,
                items: ['Male', 'Female', 'Other'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                onChanged: (v) => setState(() => _selectedGender = v),
                validator: (v) => v == null ? 'Required' : null,
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(true),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Date of Birth *',
                          errorText: widget.fieldErrors?['date_of_birth'],
                          suffixIcon: const Icon(Icons.calendar_today),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          filled: true,
                          fillColor: Colors.grey[50],
                        ),
                        child: Text(
                          _selectedDob != null ? DateFormat('yyyy-MM-dd').format(_selectedDob!) : 'yyyy-mm-dd',
                          style: TextStyle(color: _selectedDob != null ? Colors.black : Colors.grey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'Gender *',
                        errorText: widget.fieldErrors?['gender'],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                      value: _selectedGender,
                      items: ['Male', 'Female', 'Other'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                      onChanged: (v) => setState(() => _selectedGender = v),
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 15),
            if (isNarrow) ...[
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: 'Applying for Class *',
                  errorText: widget.fieldErrors?['applying_class'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                value: _selectedClass,
                items: ['Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _selectedClass = v),
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: rowGap),
              TextFormField(
                initialValue: _selectedSection,
                decoration: InputDecoration(
                  labelText: 'Section *',
                  errorText: widget.fieldErrors?['section'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [UpperCaseTextFormatter()],
                onChanged: (v) => _selectedSection = v.trim().toUpperCase(),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'Applying for Class *',
                        errorText: widget.fieldErrors?['applying_class'],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                      value: _selectedClass,
                      items: ['Nursery', 'LKG', 'UKG', 'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) => setState(() => _selectedClass = v),
                      validator: (v) => v == null ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: TextFormField(
                      initialValue: _selectedSection,
                      decoration: InputDecoration(
                        labelText: 'Section *',
                        errorText: widget.fieldErrors?['section'],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [UpperCaseTextFormatter()],
                      onChanged: (v) => _selectedSection = v.trim().toUpperCase(),
                      validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 15),
             TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: 'Email *',
                    errorText: widget.fieldErrors?['email'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  validator: (v) => (v == null || !v.contains('@')) ? 'Valid Email Required' : null,
            ),
            const SizedBox(height: 15),
             DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: 'Blood Group *',
                  errorText: widget.fieldErrors?['blood_group'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                value: _selectedBloodGroup,
                items: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'].map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
                onChanged: (v) => setState(() => _selectedBloodGroup = v),
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 15),
              TextFormField(
                  controller: _addressController,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [CapitalizeFirstLetterFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Address *',
                    errorText: widget.fieldErrors?['address'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  validator: (v) {
                    if ((v?.length ?? 0) < 10) return 'Min 10 chars';
                    if (v != null && v.isNotEmpty) {
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                    }
                    return null;
                  },
              ),
              const SizedBox(height: 15),
               TextFormField(
                  controller: _emergencyContactController,
                  decoration: InputDecoration(
                    labelText: 'Emergency Contact *',
                    prefixText: '+91 ',
                    errorText: widget.fieldErrors?['emergency_contact'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                   keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  validator: (v) => (v == null || v.isEmpty) ? 'This field is required' : (v.length != 10 ? 'Phone number must be exactly 10 digits.' : null),
              ),
               const SizedBox(height: 15),
               TextFormField(
                  controller: _medicalInfoController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Medical Information',
                    errorText: widget.fieldErrors?['medical_information'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  maxLines: 3,
                  inputFormatters: [CapitalizeFirstLetterFormatter()],
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    final fc = validateFirstLetterCapital(v);
                    if (fc != null) return fc;
                    return null;
                  },
              ),
              const SizedBox(height: 15),
               DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: 'Category',
                  errorText: widget.fieldErrors?['category'],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                value: _selectedCategory,
                items: ['General', 'OBC', 'SC', 'ST', 'EWS', 'Other'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _selectedCategory = v),
              ),
               const SizedBox(height: 15),
               TextFormField(
                  controller: _prevSchoolController,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [CapitalizeWordsInputFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Previous School',
                    errorText: widget.fieldErrors?['previous_school'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    final fc = validateFirstLetterCapital(v);
                    if (fc != null) return fc;
                    return null;
                  },
              ),
               const SizedBox(height: 15),
               TextFormField(
                  controller: _remarksController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  inputFormatters: [CapitalizeFirstLetterFormatter()],
                  decoration: InputDecoration(
                    labelText: 'Remarks',
                    errorText: widget.fieldErrors?['remarks'],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    final fc = validateFirstLetterCapital(v);
                    if (fc != null) return fc;
                    return null;
                  },
              ),
               const SizedBox(height: 20),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: widget.isSubmitting ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF667EEA),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: widget.isSubmitting
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              widget.submitLabel.toLowerCase().contains('update') ? 'Updating...' : 'Submitting...',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ],
                        )
                      : Text(widget.submitLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),

                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
