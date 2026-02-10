/// Utilities to parse API validation errors and display them in the UI
/// (e.g. next to the field where validation failed).

/// Result of parsing an API error response.
class ValidationErrorResult {
  /// Field name (API key) -> single error message to show under that field.
  final Map<String, String> fieldErrors;

  /// General message (e.g. "Please fix the errors below" or server message).
  final String generalMessage;

  const ValidationErrorResult({
    this.fieldErrors = const {},
    this.generalMessage = 'Please fix the errors below.',
  });

  bool get hasErrors => fieldErrors.isNotEmpty || generalMessage.isNotEmpty;
}

/// Parses [ApiResponse.data] and [ApiResponse.error] into field-level errors
/// and a general message so the UI can show validation at the right place.
///
/// Handles common API shapes:
/// - Django REST: { "field_name": ["error1", "error2"], "non_field_errors": ["..."] }
/// - Generic: { "errors": { "field": ["msg"] } }, { "message": "..." }, { "detail": "..." }
/// - Flat: { "field_name": "single string error" }
ValidationErrorResult parseValidationErrors({
  dynamic data,
  String? errorMessage,
}) {
  final Map<String, String> fieldErrors = {};
  String generalMessage = errorMessage?.trim() ?? 'Request failed. Please check the form and try again.';

  if (data is Map<String, dynamic>) {
    final map = data;

    // Non-field / general errors (DRF)
    final nonField = _extractMessages(map['non_field_errors']);
    if (nonField.isNotEmpty) {
      generalMessage = nonField.join(' ');
    }

    // detail (DRF / common)
    final detail = map['detail'];
    if (detail != null && detail.toString().trim().isNotEmpty) {
      generalMessage = detail is List
          ? (detail).map((e) => e.toString()).join(' ')
          : detail.toString();
    }

    // message (common)
    final message = map['message'];
    if (message != null && message.toString().trim().isNotEmpty) {
      generalMessage = message is List
          ? (message).map((e) => e.toString()).join(' ')
          : message.toString();
    }

    // Nested "errors" object
    final errorsObj = map['errors'];
    if (errorsObj is Map) {
      for (final entry in (errorsObj).entries) {
        final key = entry.key.toString();
        if (key == 'non_field_errors' || key == 'detail') continue;
        final msg = _extractMessages(entry.value).join(' ');
        if (msg.isNotEmpty) fieldErrors[key] = msg;
      }
    }

    // Top-level field keys (DRF style)
    for (final entry in map.entries) {
      final key = entry.key;
      if (key == 'detail' || key == 'message' || key == 'error' || key == 'errors') continue;
      if (key == 'non_field_errors') continue;
      final msg = _extractMessages(entry.value).join(' ');
      if (msg.isNotEmpty) fieldErrors[key] = msg;
    }
  }

  // When we have field-level errors but only a generic message, append which fields failed
  if (fieldErrors.isNotEmpty) {
    final generic = generalMessage.toLowerCase();
    if (generic.contains('validation error') ||
        generic == 'request failed. please check the form and try again.') {
      final fieldList = fieldErrors.keys.map(_toReadableFieldName).join(', ');
      generalMessage = '$generalMessage Affected fields: $fieldList.';
    }
  }

  return ValidationErrorResult(
    fieldErrors: fieldErrors,
    generalMessage: generalMessage,
  );
}

/// Convert API field name to readable label (e.g. student_name -> Student name).
String _toReadableFieldName(String key) {
  const labels = {
    'student_id': 'Student ID',
    'admission_number': 'Admission Number',
    'student_name': 'Student Name',
    'father_name': 'Father Name',
    'mother_name': 'Mother Name',
    'guardian_name': 'Guardian Name',
    'father_phone': 'Father Phone',
    'mother_phone': 'Mother Phone',
    'date_of_birth': 'Date of Birth',
    'gender': 'Gender',
    'applying_class': 'Applying Class',
    'section': 'Section',
    'email': 'Email',
    'address': 'Address',
    'username': 'Username',
    'full_name': 'Full Name',
    'phone': 'Mobile Number',
    'password': 'Password',
    'password2': 'Confirm Password',
    'emergency_contact': 'Emergency Contact',
    'medical_information': 'Medical Information',
    'blood_group': 'Blood Group',
    'category': 'Category',
    'previous_school': 'Previous School',
    'remarks': 'Remarks',
    'profile_photo': 'Profile Photo',
  };
  if (labels.containsKey(key)) return labels[key]!;
  return key
      .split(RegExp(r'[_ ]'))
      .map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}')
      .join(' ');
}

List<String> _extractMessages(dynamic value) {
  if (value == null) return [];
  if (value is List) {
    return value.map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
  }
  final s = value.toString().trim();
  return s.isEmpty ? [] : [s];
}
