import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/validation_errors.dart';
import 'package:intl/intl.dart';

class EditStaffDialog extends StatefulWidget {
  final Map<String, dynamic> user;
  final VoidCallback onSuccess;

  const EditStaffDialog({
    Key? key,
    required this.user,
    required this.onSuccess,
  }) : super(key: key);

  @override
  State<EditStaffDialog> createState() => _EditStaffDialogState();
}

class _EditStaffDialogState extends State<EditStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _mobileController;
  late final TextEditingController _addressController;
  late final TextEditingController _dobController;
  String? _gender;
  bool _isLoading = false;
  Map<String, String> _fieldErrors = {};
  String? _formErrorSummary;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.user['username'] ?? '');
    _emailController = TextEditingController(text: widget.user['email'] ?? '');
    _firstNameController = TextEditingController(text: widget.user['first_name'] ?? '');
    _lastNameController = TextEditingController(text: widget.user['last_name'] ?? '');
    final rawMobile = (widget.user['mobile'] ?? widget.user['phone'] ?? '').toString().trim();
    final digits = rawMobile.replaceAll(RegExp(r'\D'), '');
    final onlyDigits = digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
    _mobileController = TextEditingController(text: onlyDigits);
    _addressController = TextEditingController(text: widget.user['address'] ?? '');
    _dobController = TextEditingController(text: widget.user['date_of_birth'] ?? '');
    _gender = widget.user['gender'];
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _fieldErrors = {};
      _formErrorSummary = null;
    });

    try {
      final apiService = ApiService();
      final userId = widget.user['user_id'];
      
      if (userId == null) {
        throw Exception('User ID not found');
      }

      final mobileDigits = _mobileController.text.trim().replaceAll(RegExp(r'\D'), '');
      final phone = mobileDigits.length == 10 ? '+91$mobileDigits' : _mobileController.text.trim();

      final data = {
        'username': _usernameController.text.trim(),
        'email': _emailController.text.trim(),
        'full_name': '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        'phone': phone,
        'address': _addressController.text.trim(),
        'date_of_birth': _dobController.text.trim(),
        'gender': _gender,
      };

      final response = await apiService.patch(
        '${Endpoints.financialUsers}$userId/',
        body: data,
      );

      if (response.success) {
        if (mounted) {
          setState(() => _isLoading = false);
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Success'),
              content: const Text('Staff member updated successfully'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onSuccess();
                    Navigator.pop(context);
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      } else {
        if (mounted) {
          final parsed = parseValidationErrors(
            data: response.data,
            errorMessage: response.error,
          );
          setState(() {
            _fieldErrors = parsed.fieldErrors;
            _formErrorSummary = parsed.generalMessage;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Error'),
            content: Text('Error: $e'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Financial Staff'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_formErrorSummary != null && _formErrorSummary!.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      border: Border.all(color: Colors.red.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _formErrorSummary!,
                            style: TextStyle(color: Colors.red.shade800, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                TextFormField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: 'Username *',
                    errorText: _fieldErrors['username'],
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  onChanged: (_) => setState(() => _fieldErrors.remove('username')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: 'Email *',
                    errorText: _fieldErrors['email'],
                    prefixIcon: const Icon(Icons.email_outlined),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                  onChanged: (_) => setState(() => _fieldErrors.remove('email')),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _firstNameController,
                        decoration: InputDecoration(
                          labelText: 'First Name *',
                          errorText: _fieldErrors['full_name'],
                        ),
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                        onChanged: (_) => setState(() => _fieldErrors.remove('full_name')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lastNameController,
                        decoration: InputDecoration(
                          labelText: 'Last Name *',
                          errorText: _fieldErrors['full_name'],
                        ),
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                        onChanged: (_) => setState(() => _fieldErrors.remove('full_name')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _mobileController,
                  decoration: InputDecoration(
                    labelText: 'Mobile Number *',
                    errorText: _fieldErrors['phone'],
                    prefixIcon: const Icon(Icons.phone_outlined),
                    prefixText: '+91 ',
                  ),
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  validator: (v) {
                    final digits = v?.trim() ?? '';
                    if (digits.isEmpty) return 'Required';
                    if (digits.length != 10) return 'Enter 10-digit mobile number';
                    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits)) {
                      return 'Must start with 6, 7, 8 or 9 (India)';
                    }
                    return null;
                  },
                  onChanged: (_) => setState(() => _fieldErrors.remove('phone')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  decoration: InputDecoration(
                    labelText: 'Address *',
                    errorText: _fieldErrors['address'],
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                  maxLines: 2,
                  validator: (v) => v?.isEmpty == true ? 'Required' : null,
                  onChanged: (_) => setState(() => _fieldErrors.remove('address')),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _dobController,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Date of Birth *',
                          errorText: _fieldErrors['date_of_birth'],
                          prefixIcon: const Icon(Icons.calendar_today_outlined),
                        ),
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now().subtract(const Duration(days: 365 * 20)),
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (date != null) {
                            _dobController.text = DateFormat('yyyy-MM-dd').format(date);
                          }
                        },
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
                        onChanged: (_) => setState(() => _fieldErrors.remove('date_of_birth')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _gender,
                        decoration: InputDecoration(
                          labelText: 'Gender *',
                          errorText: _fieldErrors['gender'],
                          prefixIcon: const Icon(Icons.person_outline),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Male', child: Text('Male')),
                          DropdownMenuItem(value: 'Female', child: Text('Female')),
                          DropdownMenuItem(value: 'Other', child: Text('Other')),
                        ],
                        onChanged: (v) => setState(() {
                          _gender = v;
                          _fieldErrors.remove('gender');
                        }),
                        validator: (v) => v == null ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF667EEA),
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Update'),
        ),
      ],
    );
  }
}
