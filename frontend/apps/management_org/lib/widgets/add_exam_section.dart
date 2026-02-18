import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/utils/capitalization_formatters.dart';

String _capitalizeFirstOnly(String s) {
  if (s.isEmpty) return s;
  return s.length == 1 ? s.toUpperCase() : s[0].toUpperCase() + s.substring(1);
}

class AddExamSection extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController titleController;
  final String? typeValue;
  final ValueChanged<String?> onTypeChanged;
  final DateTime? dateValue;
  final Future<void> Function() onPickDate;
  final TimeOfDay? timeValue;
  final Future<void> Function() onPickTime;
  final String? classValue;
  final ValueChanged<String?> onClassChanged;
  final String? sectionValue;
  final ValueChanged<String?> onSectionChanged;
  final TextEditingController subjectController;
  final TextEditingController durationController;
  final TextEditingController marksController;
  final TextEditingController descriptionController;
  final TextEditingController locationController;
  final Future<void> Function() onSubmit;
  final bool isSubmitting;
  final String title;
  final String buttonLabel;

  // Class options hardcoded here as they were used in the original file
  // Should ideally be passed in or shared
  static final List<DropdownMenuItem<String>> _classOptions = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
    'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
    'Class 11', 'Class 12'
  ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList();

  const AddExamSection({
    super.key,
    required this.formKey,
    required this.titleController,
    required this.typeValue,
    required this.onTypeChanged,
    required this.dateValue,
    required this.onPickDate,
    required this.timeValue,
    required this.onPickTime,
    required this.classValue,
    required this.onClassChanged,
    required this.sectionValue,
    required this.onSectionChanged,
    required this.subjectController,
    required this.durationController,
    required this.marksController,
    required this.descriptionController,
    required this.locationController,
    required this.onSubmit,
    required this.isSubmitting,
    this.title = '➕ Add New Examination',
    this.buttonLabel = 'Add Examination',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 600;
            const gap = 16.0;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 20),
                  _buildTextField(
                    controller: titleController,
                    label: 'Exam Title *',
                    hint: 'Enter exam title',
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'This field is required';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  ),
                  if (isNarrow) ...[
                    SizedBox(height: gap),
                    _buildDropdown(
                      label: 'Exam Type *',
                      value: typeValue,
                      onChanged: onTypeChanged,
                      items: const [
                        DropdownMenuItem(value: 'unit-test', child: Text('Unit Test')),
                        DropdownMenuItem(value: 'mid-term', child: Text('Mid Term')),
                        DropdownMenuItem(value: 'final', child: Text('Final Exam')),
                        DropdownMenuItem(value: 'practical', child: Text('Practical')),
                        DropdownMenuItem(value: 'project', child: Text('Project')),
                      ],
                    ),
                    SizedBox(height: gap),
                    DatePickerField(
                      label: 'Exam Date *',
                      value: dateValue,
                      onTap: onPickDate,
                    ),
                    SizedBox(height: gap),
                    TimePickerField(
                      label: 'Exam Time *',
                      value: timeValue,
                      onTap: onPickTime,
                    ),
                    SizedBox(height: gap),
                    _buildDropdown(
                      label: 'Class *',
                      value: classValue,
                      onChanged: onClassChanged,
                      items: _classOptions,
                    ),
                    SizedBox(height: gap),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextFormField(
                        initialValue: sectionValue != null && sectionValue!.trim().isNotEmpty
                            ? _capitalizeFirstOnly(sectionValue!.trim())
                            : sectionValue,
                        decoration: InputDecoration(
                          labelText: 'Section *',
                          hintText: 'e.g. A, All',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
                          CapitalizeFirstLetterOnlyFormatter(),
                        ],
                        onChanged: (v) => onSectionChanged(_capitalizeFirstOnly(v.trim())),
                        validator: (val) => (val == null || val.isEmpty) ? 'Required' : null,
                      ),
                    ),
                    _buildTextField(
                      controller: subjectController,
                      label: 'Subject *',
                      hint: 'Enter subject',
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final fc = validateFirstLetterCapital(v);
                        if (fc != null) return fc;
                        return null;
                      },
                    ),
                    _buildTextField(
                      controller: durationController,
                      label: 'Duration (minutes) *',
                      hint: '90',
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final n = int.tryParse(v.trim());
                        if (n == null) return 'Enter a valid number';
                        if (n < 1 || n > 600) return 'Duration must be 1–600 minutes';
                        return null;
                      },
                    ),
                    _buildTextField(
                      controller: marksController,
                      label: 'Maximum Marks *',
                      hint: '100',
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final n = int.tryParse(v.trim());
                        if (n == null) return 'Enter a valid number';
                        if (n < 1 || n > 1000) return 'Marks must be 1–1000';
                        return null;
                      },
                    ),
                    _buildTextField(
                      controller: locationController,
                      label: 'Exam Location (optional)',
                      hint: 'Hall A / Room 101',
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                      validator: (v) => (v == null || v.isEmpty) ? null : validateFirstLetterCapital(v),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildDropdown(
                            label: 'Exam Type *',
                            value: typeValue,
                            onChanged: onTypeChanged,
                            items: const [
                              DropdownMenuItem(value: 'unit-test', child: Text('Unit Test')),
                              DropdownMenuItem(value: 'mid-term', child: Text('Mid Term')),
                              DropdownMenuItem(value: 'final', child: Text('Final Exam')),
                              DropdownMenuItem(value: 'practical', child: Text('Practical')),
                              DropdownMenuItem(value: 'project', child: Text('Project')),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: DatePickerField(
                            label: 'Exam Date *',
                            value: dateValue,
                            onTap: onPickDate,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TimePickerField(
                            label: 'Exam Time *',
                            value: timeValue,
                            onTap: onPickTime,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildDropdown(
                            label: 'Class *',
                            value: classValue,
                            onChanged: onClassChanged,
                            items: _classOptions,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: TextFormField(
                              initialValue: sectionValue != null && sectionValue!.trim().isNotEmpty
                                  ? _capitalizeFirstOnly(sectionValue!.trim())
                                  : sectionValue,
                              decoration: InputDecoration(
                                labelText: 'Section *',
                                hintText: 'e.g. A, All',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              textCapitalization: TextCapitalization.none,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
                                CapitalizeFirstLetterOnlyFormatter(),
                              ],
                              onChanged: (v) => onSectionChanged(_capitalizeFirstOnly(v.trim())),
                              validator: (val) => (val == null || val.isEmpty) ? 'Required' : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: subjectController,
                            label: 'Subject *',
                            hint: 'Enter subject',
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: [CapitalizeWordsInputFormatter()],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: durationController,
                            label: 'Duration (minutes) *',
                            hint: '90',
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null) return 'Enter a valid number';
                              if (n < 1 || n > 600) return 'Duration must be 1–600 minutes';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: marksController,
                            label: 'Maximum Marks *',
                            hint: '100',
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Required';
                              final n = int.tryParse(v.trim());
                              if (n == null) return 'Enter a valid number';
                              if (n < 1 || n > 1000) return 'Marks must be 1–1000';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildTextField(
                            controller: locationController,
                            label: 'Exam Location (optional)',
                            hint: 'Hall A / Room 101',
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: [CapitalizeWordsInputFormatter()],
                            validator: (v) => (v == null || v.isEmpty) ? null : validateFirstLetterCapital(v),
                          ),
                        ),
                      ],
                    ),
                  ],
                        _buildTextField(
                    controller: descriptionController,
                    label: 'Description (optional)',
                    hint: 'Enter exam description and instructions',
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [CapitalizeFirstLetterFormatter()],
                    validator: (v) => (v == null || v.isEmpty) ? null : validateFirstLetterCapital(v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : onSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF667EEA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(buttonLabel),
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        inputFormatters: inputFormatters,
        validator: validator ??
            (value) =>
                value == null || value.trim().isEmpty ? 'This field is required' : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required ValueChanged<String?> onChanged,
    required List<DropdownMenuItem<String>> items,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('Select')),
          ...items,
        ],
        validator: (val) => val == null ? 'Required' : null,
        onChanged: onChanged,
      ),
    );
  }
}

class DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final Future<void> Function() onTap;

  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = value == null
        ? 'Select date'
        : '${value!.day}/${value!.month}/${value!.year}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: value == null ? Colors.grey : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}

class TimePickerField extends StatelessWidget {
  final String label;
  final TimeOfDay? value;
  final Future<void> Function() onTap;

  const TimePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text =
        value == null ? 'Select time' : value!.format(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: const Icon(Icons.access_time),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: value == null ? Colors.grey : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
