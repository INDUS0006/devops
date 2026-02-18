import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/validation_errors.dart';
import 'package:intl/intl.dart';

class AddStaffDialog extends StatefulWidget {
  final VoidCallback onSuccess;

  const AddStaffDialog({Key? key, required this.onSuccess}) : super(key: key);

  @override
  State<AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<AddStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _addressController = TextEditingController();
  final _dobController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String? _gender;
  bool _isLoading = false;
  bool _obscurePassword = true;
  Map<String, String> _fieldErrors = {};
  String? _formErrorSummary;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _dobController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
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
      final mobileDigits = _mobileController.text.trim().replaceAll(RegExp(r'\D'), '');
      final phone = mobileDigits.length == 10 ? '+91$mobileDigits' : _mobileController.text.trim();

      final data = {
        'username': _usernameController.text.trim(),
        'email': _emailController.text.trim(),
        'full_name': '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        'phone': phone,
        'address': _addressController.text.trim(),
        'date_of_birth': _dobController.text.trim().isEmpty ? '' : _dobController.text.trim(),
        'gender': _gender ?? '',
        'password': _passwordController.text.trim(),
        'password2': _confirmPasswordController.text.trim(),
        'role': 'financial',
      };

      final response = await apiService.post(
        Endpoints.financialUsers,
        body: data,
      );

      bool dialogClosed = false;
      if (response.success) {
        if (mounted) {
          setState(() => _isLoading = false);
          dialogClosed = true;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Success'),
              content: const Text('Financial staff added successfully'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context, rootNavigator: true).pop(true);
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

      if (!dialogClosed && mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Financial Staff'),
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
                        Expanded(child: Text(_formErrorSummary!, style: TextStyle(color: Colors.red.shade800, fontSize: 13))),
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
                    prefixIcon: const Icon(Icons.phone_outlined),
                    prefixText: '+91 ',
                    errorText: _fieldErrors['phone'],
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
                            setState(() => _fieldErrors.remove('date_of_birth'));
                          }
                        },
                        validator: (v) => v?.isEmpty == true ? 'Required' : null,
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password *',
                    errorText: _fieldErrors['password'],
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    helperText: 'Min 8 characters',
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v.length < 8) return 'Min 8 characters';
                    if (!v.contains(RegExp(r'[A-Z]'))) return 'Must contain uppercase';
                    if (!v.contains(RegExp(r'[a-z]'))) return 'Must contain lowercase';
                    if (!v.contains(RegExp(r'[0-9]'))) return 'Must contain number';
                    if (!v.contains(RegExp(r'[!@#\$&*~]'))) return 'Must contain special char';
                    return null;
                  },
                  onChanged: (_) => setState(() => _fieldErrors.remove('password')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password *',
                    errorText: _fieldErrors['password2'],
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                  validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
                  onChanged: (_) => setState(() => _fieldErrors.remove('password2')),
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
              : const Text('Add Staff'),
        ),
      ],
    );
  }
}
