import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:management_org/models/curriculum_model.dart';

class TeacherCurriculumDetailPage extends StatefulWidget {
  final Curriculum? curriculum;
  final bool viewOnly;

  const TeacherCurriculumDetailPage({super.key, this.curriculum, this.viewOnly = false});

  @override
  State<TeacherCurriculumDetailPage> createState() => _TeacherCurriculumDetailPageState();
}

class _TeacherCurriculumDetailPageState extends State<TeacherCurriculumDetailPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _dateController;
  late TextEditingController _subjectController;
  late TextEditingController _topicController;
  late TextEditingController _homeworkController;
  late TextEditingController _remarksController;
  DateTime? _selectedDate;
  String? _selectedClass;
  String? _selectedSection;
  
  bool _isLoading = false;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    final c = widget.curriculum;
    _selectedDate = c?.date;
    _dateController = TextEditingController(
      text: _selectedDate != null ? DateFormat('dd-MMM-yyyy').format(_selectedDate!) : ''
    );
    _subjectController = TextEditingController(text: c?.subject ?? '');
    _topicController = TextEditingController(text: c?.topicCovered ?? '');
    
    // Split class and section if existing
    String classText = c?.classSection ?? '';
    String? sectionText;
    if (classText.contains(' - ')) {
      final parts = classText.split(' - ');
      classText = parts[0];
      if (parts.length > 1) sectionText = parts[1];
    }
    
    _selectedClass = classText.isNotEmpty ? classText : null;
    _selectedSection = sectionText;
    _homeworkController = TextEditingController(text: c?.homeworkAssigned ?? '');
    _remarksController = TextEditingController(text: c?.remarks ?? '');
  }

  @override
  void dispose() {
    _dateController.dispose();
    _subjectController.dispose();
    _topicController.dispose();
    _homeworkController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _saveCurriculum() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    String combinedClassSection = _selectedClass ?? '';
    if (_selectedSection != null && _selectedSection!.isNotEmpty) {
      combinedClassSection = "$combinedClassSection - $_selectedSection";
    }

    final data = {
      'date': _selectedDate != null ? DateFormat('yyyy-MM-dd').format(_selectedDate!) : null,
      'subject': _subjectController.text,
      'topic_covered': _topicController.text,
      'class_section': combinedClassSection,
      'homework_assigned': _homeworkController.text, 
      'remarks': _remarksController.text,
    };

    try {
      if (widget.curriculum == null) {
        // Create
        // Note: Using Endpoints.curriculum. Ideally should be teacher specific endpoint if permissions differ
        final response = await _apiService.post(Endpoints.curriculum, body: data); 
        if (mounted) {
          if (response.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Curriculum created successfully!')),
            );
            Navigator.pop(context, true);
          } else {
             ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to create: ${response.error}')),
            );
          }
        }
      } else {
        // Update
        final url = '${Endpoints.curriculum}${widget.curriculum!.id}/';
        final response = await _apiService.put(url, body: data); 
        if (mounted) {
          if (response.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Curriculum updated successfully!')),
            );
            Navigator.pop(context, true);
          } else {
             ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to update: ${response.error}')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _importExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null) {
        setState(() => _isLoading = true);
        final file = result.files.first;
        
        final response = await _apiService.uploadFile(
          "${Endpoints.curriculum}import-excel/",
          fileBytes: file.bytes!,
          fileName: file.name,
        );

        if (mounted) {
          setState(() => _isLoading = false);
          if (response.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(response.data['message'] ?? 'Import successful'),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pop(context, true); // Go back and indicate success
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(response.error ?? 'Import failed'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking/uploading file: $e')),
        );
      }
    }
  }

  Future<void> _downloadTemplate() async {
    final url = Uri.parse(Endpoints.buildUrl("${Endpoints.curriculum}download-template/"));
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not launch template download URL.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error downloading template: $e')),
        );
      }
    }
  }

  Future<void> _deleteCurriculum() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Curriculum Log'),
        content: Text('Are you sure you want to delete the log for "${widget.curriculum!.subject}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        final url = '${Endpoints.curriculum}${widget.curriculum!.id}/';
        final response = await _apiService.delete(url);
        if (mounted) {
          if (response.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Curriculum deleted successfully')),
            );
            Navigator.pop(context, true); // Go back and indicate success
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to delete: ${response.error}')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting curriculum: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat('dd-MMM-yyyy').format(picked);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = widget.curriculum != null;
    final bool isViewOnly = widget.viewOnly;
    final String title = isViewOnly 
        ? 'Curriculum Details' 
        : (isEditing ? 'Edit Curriculum' : 'Add Curriculum');

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: Text(title, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        // actions: [
        //   if (isViewOnly)
        //      IconButton(
        //        icon: const Icon(Icons.edit, color: Color(0xFF667EEA)),
        //        onPressed: () { ... },
        //      ),
        // ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 800),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isViewOnly ? 'View Details' : (isEditing ? 'Lesson Log Details' : 'New Lesson Log'),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                      if (!isViewOnly)
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _downloadTemplate,
                              icon: const Icon(Icons.file_download, size: 18),
                              label: const Text("Download Template"),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF667EEA),
                                side: const BorderSide(color: Color(0xFF667EEA)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: _importExcel,
                              icon: const Icon(Icons.file_upload, size: 18),
                              label: const Text("Import Excel"),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF764BA2),
                                side: const BorderSide(color: Color(0xFF764BA2)),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  
                  // Row 1: Date & Subject
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isViewOnly)
                              _buildViewField('Date', _dateController.text)
                            else ...[
                            const Text('Date', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: _selectDate,
                              child: IgnorePointer(
                                child: TextFormField(
                                  controller: _dateController,
                                  decoration: InputDecoration(
                                    hintText: 'Select Date',
                                    prefixIcon: const Icon(Icons.calendar_today),
                                    filled: true,
                                    fillColor: Colors.grey[50],
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  validator: (val) => val == null || val.isEmpty ? 'Date is required' : null,
                                ),
                              ),
                            ),
                            ]
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(child: _buildTextField('Subject', 'e.g. Mathematics', _subjectController, enabled: !isViewOnly, inputFormatters: [FirstLetterUpperCaseFormatter()])),
                    ],
                  ),
                  const SizedBox(height: 24),
 
                  // Row 2: Topic & Class & Section
                  Row(
                    children: [
                      Expanded(
                        flex: 2, 
                        child: _buildTextField('Topic Covered', 'e.g. Fractions', _topicController, validator: (v) => v!.isEmpty ? 'Topic is required' : null, enabled: !isViewOnly)
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2, 
                        child: _buildClassDropdown()
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
 
                  // Homework
                  _buildTextField('Homework Assigned', 'e.g. Exercise 1.2', _homeworkController, maxLines: 2, validator: (v) => null, enabled: !isViewOnly), 
                  const SizedBox(height: 24),

                  // Remarks
                  _buildTextField('Remarks/Notes', 'e.g. Needs extra practice', _remarksController, maxLines: 3, enabled: !isViewOnly),

                  const SizedBox(height: 40),

                  // Action Buttons
                  if (!isViewOnly)
                    Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isEditing) ...[
                        OutlinedButton.icon(
                          onPressed: _isLoading ? null : _deleteCurriculum,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Delete'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                          side: const BorderSide(color: Colors.grey),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _saveCurriculum,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF667EEA), // Theme Blue
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          elevation: 2,
                        ),
                        child: _isLoading 
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Text('Save Changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildTextField(String label, String hint, TextEditingController controller, {int maxLines = 1, bool isNumber = false, String? Function(String?)? validator, bool enabled = true, List<TextInputFormatter>? inputFormatters}) {
    if (!enabled) {
      return _buildViewField(label, controller.text);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          enabled: enabled,
          inputFormatters: inputFormatters,
          textCapitalization: isNumber ? TextCapitalization.none : (maxLines > 1 ? TextCapitalization.sentences : TextCapitalization.words),
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          validator: validator ?? (value) => value == null || value.isEmpty ? '$label is required' : null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey[400]),
            filled: true,
            fillColor: Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF667EEA), width: 2),
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }

  Widget _buildViewField(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey, fontSize: 12, letterSpacing: 0.5)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.black12, width: 1)),
          ),
          child: Text(
            value.isNotEmpty ? value : '-',
            style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildClassDropdown() {
    if (widget.viewOnly) {
       return Row(
         children: [
            Expanded(
              child: _buildViewField('Class', _selectedClass ?? 'N/A'),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildViewField('Section', _selectedSection ?? 'N/A'),
            ),
         ],
       );
    }
    
    final standardClasses = [
      'Nursery', 'LKG', 'UKG',
      'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
      'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
      'Class 11', 'Class 12'
    ];

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Class', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedClass,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.grey[50],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF667EEA), width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                items: standardClasses.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _selectedClass = v),
                validator: (v) => v == null ? 'Class is required' : null,
                hint: const Text('Select'),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Section', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: _selectedSection,
                textCapitalization: TextCapitalization.none,
                inputFormatters: [FirstLetterUpperCaseFormatter()],
                decoration: InputDecoration(
                  hintText: 'Optional (e.g. A, B)',
                  filled: true,
                  fillColor: Colors.grey[50],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Color(0xFF667EEA), width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onChanged: (v) => setState(() => _selectedSection = v.trim().isEmpty ? null : v.trim()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
