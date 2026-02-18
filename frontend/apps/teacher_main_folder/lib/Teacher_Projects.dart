import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:core/utils/capitalization_formatters.dart';
import '../services/api_service.dart' as api;

class TeacherProjectsScreen extends StatefulWidget {
  @override
  _TeacherProjectsScreenState createState() => _TeacherProjectsScreenState();
}

// Class options for Create Project: Nursery to Class 12 (same as other teacher screens)
const List<String> _kCreateProjectClassOptions = [
  'Nursery', 'LKG', 'UKG',
  'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6',
  'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12',
];

/// Returns date-only string from ISO datetime (e.g. "2026-02-20T23:59:59Z" -> "2026-02-20").
String _dateOnly(String? iso) {
  if (iso == null || iso.isEmpty) return 'N/A';
  final parts = iso.split('T');
  return parts.isNotEmpty ? parts[0] : iso;
}

/// Returns class display value without "Class" prefix (label is separate). e.g. "Class 5 F" -> "Class 5 F" from name+section.
String _classDisplayValue(Map<String, dynamic>? classObj) {
  if (classObj == null) return '';
  final name = classObj['name']?.toString() ?? '';
  final section = classObj['section']?.toString() ?? '';
  return '$name $section'.trim();
}

class _TeacherProjectsScreenState extends State<TeacherProjectsScreen> {
  List<dynamic> projects = [];
  bool isLoading = true;
  String errorMessage = '';
  String? _createProjectSelectedClass;
  bool _createProjectLoading = false;

  @override
  void initState() {
    super.initState();
    fetchProjects();
  }

  Future<void> fetchProjects() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await api.ApiService.authenticatedRequest(
        'teacher/projects/',
        method: 'GET',
      );

      debugPrint('Projects response status: ${response.statusCode}');
      debugPrint('Projects response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          // Handle both paginated (with 'results' key) and non-paginated responses
          if (data is Map && data.containsKey('results')) {
            projects = data['results'] is List ? data['results'] : [];
          } else if (data is List) {
            projects = data;
          } else {
            projects = [];
          }
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Failed to load projects: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Exception loading projects: $e');
      setState(() {
        errorMessage = 'Error loading projects: $e';
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Projects'),
        backgroundColor: const Color(0xFF667eea),
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(errorMessage, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: fetchProjects,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : projects.isEmpty
                  ? const Center(
                      child: Text(
                        'No projects yet. Create one by clicking the + button!',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: fetchProjects,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: projects.length,
                        itemBuilder: (context, index) {
                          final project = projects[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                                          ),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.folder,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              project['title'] ?? 'Untitled Project',
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (project['description'] != null && project['description'].toString().isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(
                                        project['description'],
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                  if (project['subject'] != null && project['subject'].toString().isNotEmpty && project['subject'] != 'General')
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.bookmark_outline, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Subject: ${project['subject']}',
                                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Due: ${_dateOnly(project['due_date'])}',
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                      const Spacer(),
                                      if (project['class_obj'] != null && project['class_obj']['name'] != null)
                                        Chip(
                                          label: Text(
                                            _classDisplayValue(project['class_obj'] as Map<String, dynamic>?),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          backgroundColor: Colors.blue.shade50,
                                        )
                                      else if (project['subject'] != null && project['subject'] != 'General')
                                        Chip(
                                          label: Text(
                                            project['subject'].toString(),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          backgroundColor: Colors.blue.shade50,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          _viewProject(project);
                                        },
                                        icon: const Icon(Icons.visibility, size: 16),
                                        label: const Text('View'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF667eea),
                                          side: const BorderSide(color: Color(0xFF667eea)),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          _editProject(project);
                                        },
                                        icon: const Icon(Icons.edit, size: 16),
                                        label: const Text('Edit'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF667eea),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          _deleteProject(project['id']);
                                        },
                                        icon: const Icon(Icons.delete, size: 16),
                                        label: const Text('Delete'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateProjectDialog,
        backgroundColor: const Color(0xFF667eea),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _viewProject(Map<String, dynamic> project) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(project['title'] ?? 'Project Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Description', project['description'] ?? 'No description'),
              if (project['subject'] != null && project['subject'].toString() != 'General')
                _buildDetailRow('Subject', project['subject'].toString()),
              _buildDetailRow('Due Date', _dateOnly(project['due_date'])),
              if (project['class_obj'] != null && project['class_obj']['name'] != null)
                _buildDetailRow('Class', _classDisplayValue(project['class_obj'] as Map<String, dynamic>?)),
              _buildDetailRow('Created', _dateOnly(project['created_at'])),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteProject(int projectId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Project'),
        content: const Text('Are you sure you want to delete this project? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final response = await api.ApiService.authenticatedRequest(
          'teacher/projects/$projectId/',
          method: 'DELETE',
        );

        if (response.statusCode == 204) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Project deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
          fetchProjects();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting project: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _editProject(Map<String, dynamic> project) {
    final co = project['class_obj'] as Map<String, dynamic>?;
    final className = co?['name']?.toString() ?? '';
    final sectionStr = co?['section']?.toString() ?? '';
    final String? initialClass = _kCreateProjectClassOptions.contains(className)
        ? className
        : (className.isNotEmpty ? className : null);

    final titleController = TextEditingController(text: project['title']?.toString() ?? '');
    final descriptionController = TextEditingController(text: project['description']?.toString() ?? '');
    final subjectController = TextEditingController(
      text: (project['subject'] != null && project['subject'] != 'General')
          ? project['subject'].toString()
          : '',
    );
    final classController = TextEditingController(text: className);
    final sectionController = TextEditingController(text: sectionStr);
    final submissionDateController = TextEditingController(
      text: project['due_date'] != null ? _dateOnly(project['due_date'].toString()) : '',
    );

    bool updateLoading = false;
    String? editSelectedClass = initialClass;
    final editFormKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.edit, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Text(
                'Edit Project',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: editFormKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: titleController,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      label: RichText(
                        text: const TextSpan(
                          text: 'Project Title',
                          style: TextStyle(color: Colors.black54, fontSize: 16),
                          children: [
                            TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      hintText: 'Enter project title',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.title),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'This field is required';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: descriptionController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [CapitalizeFirstLetterFormatter()],
                    decoration: InputDecoration(
                      label: RichText(
                        text: const TextSpan(
                          text: 'Description',
                          style: TextStyle(color: Colors.black54, fontSize: 16),
                          children: [
                            TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      hintText: 'Enter project description',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.description),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'This field is required';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: subjectController,
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [CapitalizeWordsInputFormatter()],
                    decoration: InputDecoration(
                      label: RichText(
                        text: const TextSpan(
                          text: 'Subject',
                          style: TextStyle(color: Colors.black54, fontSize: 16),
                          children: [
                            TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      hintText: 'e.g., Telugu, Mathematics',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.book),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'This field is required';
                      final fc = validateFirstLetterCapital(v);
                      if (fc != null) return fc;
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: editSelectedClass,
                            decoration: InputDecoration(
                              label: RichText(
                                text: const TextSpan(
                                  text: 'Class',
                                style: TextStyle(color: Colors.black54, fontSize: 16),
                                children: [
                                  TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            prefixIcon: const Icon(Icons.class_),
                          ),
                          hint: const Text('Select class'),
                          items: _kCreateProjectClassOptions
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            setDialogState(() => editSelectedClass = v);
                            classController.text = v ?? '';
                          },
                          validator: (v) => v == null ? 'This field is required' : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: sectionController,
                          textCapitalization: TextCapitalization.none,
                          inputFormatters: [FirstLetterUpperCaseFormatter()],
                          decoration: InputDecoration(
                            label: RichText(
                              text: const TextSpan(
                                text: 'Section',
                                style: TextStyle(color: Colors.black54, fontSize: 16),
                                children: [
                                  TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                            hintText: 'e.g., A, B, C',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            prefixIcon: const Icon(Icons.group),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'This field is required' : null,
                        ),
                      ),
                    ],
                  ),
              const SizedBox(height: 16),
              TextField(
                controller: submissionDateController,
                decoration: InputDecoration(
                  label: RichText(
                    text: const TextSpan(
                      text: 'Submission Date',
                      style: TextStyle(color: Colors.black54, fontSize: 16),
                      children: [
                        TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  hintText: 'Select submission date',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: const Icon(Icons.calendar_today),
                ),
                readOnly: true,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    submissionDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                  }
                },
              ),
            ],
          ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: updateLoading ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: updateLoading
                ? null
                : () async {
                    if (!editFormKey.currentState!.validate()) return;
                    if (submissionDateController.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please select submission date')),
                      );
                      return;
                    }
                    setDialogState(() => updateLoading = true);
                    try {
                      int? classId;
                      if (classController.text.isNotEmpty && sectionController.text.isNotEmpty) {
                        try {
                          final classResponse = await api.ApiService.authenticatedRequest(
                            'teacher/classes/?name=${Uri.encodeComponent(classController.text.trim())}&section=${Uri.encodeComponent(sectionController.text.trim())}',
                            method: 'GET',
                          );
                          if (classResponse.statusCode == 200) {
                            final classList = json.decode(classResponse.body);
                            if (classList is List && classList.isNotEmpty) {
                              classId = classList[0]['id'];
                            }
                          }
                        } catch (e) {
                          debugPrint('Error finding class: $e');
                        }
                      }

                      final String className = classController.text.trim();
                      final String sectionName = sectionController.text.trim();
                      final updateData = <String, dynamic>{
                        'title': titleController.text,
                        'description': descriptionController.text,
                        'subject': subjectController.text.trim().isEmpty ? 'General' : subjectController.text.trim(),
                        'due_date': '${submissionDateController.text}T23:59:59Z',
                        'target_class': className,
                        'target_section': sectionName,
                      };
                      if (classId != null) updateData['class_id'] = classId;

                      final response = await api.ApiService.authenticatedRequest(
                        'teacher/projects/${project['id']}/',
                        method: 'PATCH',
                        body: updateData,
                      );

                      if (response.statusCode == 200) {
                        if (mounted) {
                          Navigator.of(context).pop();
                          fetchProjects();
                          if (mounted) {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Success'),
                                content: const Text('Project updated successfully!'),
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
                      } else {
                        if (mounted) {
                          setDialogState(() => updateLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to update: ${response.statusCode}')),
                          );
                        }
                      }
                    } catch (e) {
                      debugPrint('Error updating project: $e');
                      if (mounted) {
                        setDialogState(() => updateLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')),
                        );
                      }
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF667eea),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: updateLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Update'),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }

  void _showCreateProjectDialog() {
    setState(() {
      _createProjectSelectedClass = null;
      _createProjectLoading = false;
    });
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController subjectController = TextEditingController();
    final TextEditingController classController = TextEditingController();
    final TextEditingController sectionController = TextEditingController();
    final TextEditingController submissionDateController = TextEditingController();

    bool createLoading = false;
    final createFormKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.folder, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Create New Project',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: createFormKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: titleController,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                      decoration: InputDecoration(
                        label: RichText(
                          text: const TextSpan(
                            text: 'Project Title',
                            style: TextStyle(color: Colors.black54, fontSize: 16),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        hintText: 'Enter project title',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.title),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'This field is required';
                        final fc = validateFirstLetterCapital(v);
                        if (fc != null) return fc;
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: descriptionController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [CapitalizeFirstLetterFormatter()],
                      decoration: InputDecoration(
                        label: RichText(
                          text: const TextSpan(
                            text: 'Description',
                            style: TextStyle(color: Colors.black54, fontSize: 16),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        hintText: 'Enter project description',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.description),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'This field is required';
                        final fc = validateFirstLetterCapital(v);
                        if (fc != null) return fc;
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: subjectController,
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [CapitalizeWordsInputFormatter()],
                      decoration: InputDecoration(
                        label: RichText(
                          text: const TextSpan(
                            text: 'Subject',
                            style: TextStyle(color: Colors.black54, fontSize: 16),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        hintText: 'e.g., Telugu, Mathematics',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.book),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'This field is required';
                        final fc = validateFirstLetterCapital(v);
                        if (fc != null) return fc;
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _createProjectSelectedClass,
                          decoration: InputDecoration(
                            label: RichText(
                              text: const TextSpan(
                                text: 'Class',
                                style: TextStyle(color: Colors.black54, fontSize: 16),
                                children: [
                                  TextSpan(
                                    text: ' *',
                                    style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.class_),
                          ),
                          hint: const Text('Select class'),
                          items: _kCreateProjectClassOptions
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            setState(() => _createProjectSelectedClass = v);
                            classController.text = v ?? '';
                          },
                          validator: (v) => v == null ? 'This field is required' : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: sectionController,
                          textCapitalization: TextCapitalization.none,
                          inputFormatters: [FirstLetterUpperCaseFormatter()],
                          decoration: InputDecoration(
                            label: RichText(
                              text: const TextSpan(
                                text: 'Section',
                                style: TextStyle(color: Colors.black54, fontSize: 16),
                                children: [
                                  TextSpan(
                                    text: ' *',
                                    style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                            hintText: 'e.g., A, B, C',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            prefixIcon: const Icon(Icons.group),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'This field is required' : null,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: submissionDateController,
                  decoration: InputDecoration(
                    label: RichText(
                      text: const TextSpan(
                        text: 'Submission Date',
                        style: TextStyle(color: Colors.black54, fontSize: 16),
                        children: [
                          TextSpan(
                            text: ' *',
                            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    hintText: 'Select submission date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: const Icon(Icons.calendar_today),
                  ),
                  readOnly: true,
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      submissionDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                    }
                  },
                ),
              ],
            ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: createLoading ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: createLoading
                  ? null
                  : () async {
                      if (!createFormKey.currentState!.validate()) return;
                      if (submissionDateController.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please select submission date')),
                        );
                        return;
                      }
                      setDialogState(() => createLoading = true);
                      try {
                        int? classId;
                        if (classController.text.isNotEmpty && sectionController.text.isNotEmpty) {
                          try {
                          final classResponse = await api.ApiService.authenticatedRequest(
                            'teacher/classes/?name=${Uri.encodeComponent(classController.text.trim())}&section=${Uri.encodeComponent(sectionController.text.trim())}',
                            method: 'GET',
                          );
                            if (classResponse.statusCode == 200) {
                              final classList = json.decode(classResponse.body);
                              if (classList is List && classList.isNotEmpty) {
                                classId = classList[0]['id'];
                              }
                            }
                          } catch (e) {
                            debugPrint('Error finding class: $e');
                          }
                        }

                        final String className = classController.text.trim();
                        final String sectionName = sectionController.text.trim();
                        final Map<String, dynamic> projectData = {
                          'title': titleController.text,
                          'description': descriptionController.text,
                          'subject': subjectController.text.trim().isEmpty ? 'General' : subjectController.text.trim(),
                          'due_date': '${submissionDateController.text}T23:59:59Z',
                          'target_class': className,
                          'target_section': sectionName,
                        };
                        if (classId != null) projectData['class_id'] = classId;

                        final response = await api.ApiService.authenticatedRequest(
                          'teacher/projects/',
                          method: 'POST',
                          body: projectData,
                        );

                        if (response.statusCode == 201) {
                          if (mounted) {
                            Navigator.of(context).pop();
                            fetchProjects();
                            if (mounted) {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Success'),
                                  content: const Text('Project created successfully!'),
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
                        } else {
                          if (mounted) {
                            setDialogState(() => createLoading = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to create project: ${response.statusCode}')),
                            );
                          }
                        }
                      } catch (e) {
                        debugPrint('Error creating project: $e');
                        if (mounted) {
                          setDialogState(() => createLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667eea),
                foregroundColor: Colors.white,
              ),
              child: createLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create'),
            ),
          ],
        ),
        );
      },
    );
  }
}
