import 'package:flutter/services.dart';

/// Capitalizes the first letter of every word.
/// Useful for Names, Titles, Places.
/// Example: "john doe" -> "John Doe"
class CapitalizeWordsInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    String text = newValue.text;
    StringBuffer buffer = StringBuffer();

    for (int i = 0; i < text.length; i++) {
      String char = text[i];
      // Capitalize first char or char after space, hyphen, or dot followed by space (initials)
      if (i == 0 || 
          text[i - 1] == ' ' || 
          text[i - 1] == '-' || 
          (i > 1 && text[i - 1] == ' ' && text[i - 2] == '.')) { // supporting initials like "P. K. Sharma"
        buffer.write(char.toUpperCase());
      } else {
        buffer.write(char);
      }
    }

    return newValue.copyWith(text: buffer.toString());
  }
}

/// Capitalizes the first letter of sentences.
/// Useful for Descriptions, Remarks, Notes.
/// Example: "hello world. this is a test." -> "Hello world. This is a test."
class CapitalizeFirstLetterFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    
    String text = newValue.text;
    StringBuffer buffer = StringBuffer();
    
    for (int i = 0; i < text.length; i++) {
        String char = text[i];
        // Capitalize first char
        // Also capitalize after ". " or "! " or "? " or newline
        if (i == 0) {
            buffer.write(char.toUpperCase());
        } else if (i >= 2 && text[i-1] == ' ' && (text[i-2] == '.' || text[i-2] == '!' || text[i-2] == '?')) {
             buffer.write(char.toUpperCase());
        } else if (text[i-1] == '\n') {
             buffer.write(char.toUpperCase());
        } else {
            buffer.write(char);
        }
    }
    return newValue.copyWith(text: buffer.toString());
  }
}

/// Capitalizes only the first letter; rest unchanged.
/// Useful for Section (e.g. "A", "All", "B").
/// Example: "all" -> "All", "ALL" -> "ALL"
class CapitalizeFirstLetterOnlyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final text = newValue.text;
    final capped = text.length == 1
        ? text.toUpperCase()
        : text[0].toUpperCase() + text.substring(1);
    return newValue.copyWith(text: capped);
  }
}

/// First letter uppercase, rest lowercase. Ensures correct capitalization even when caps lock is on.
/// Useful for Subject, Section, and similar single-field labels.
/// Example: "mathematics" -> "Mathematics", "MATHEMATICS" -> "Mathematics"
class FirstLetterUpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final t = newValue.text;
    final out = t.length == 1
        ? t.toUpperCase()
        : t[0].toUpperCase() + t.substring(1).toLowerCase();
    return newValue.copyWith(text: out);
  }
}

/// Capitalizes every character.
/// Useful for Codes, IDs, Sections.
/// Example: "abc" -> "ABC"
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

/// Validates that the first character of [value] is a capital letter (if it is a letter).
/// Use for name, title, description fields — not for IDs (student-id, teacher-id, etc.).
/// Returns error message for real-time and submit validation; returns null if valid or empty.
String? validateFirstLetterCapital(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final first = trimmed[0];
  if (RegExp(r'[a-zA-Z]').hasMatch(first) && first == first.toLowerCase()) {
    return 'First letter must be capital';
  }
  return null;
}
