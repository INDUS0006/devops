import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:core/utils/capitalization_formatters.dart';
import '../services/api_service.dart' as api;

// Class options for Create/Edit Task: Nursery to Class 12 (same as Projects)
const List<String> _kTaskClassOptions = [
  'Nursery', 'LKG', 'UKG',
  'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5', 'Class 6',
  'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12',
];

String _dateOnly(String? iso) {
  if (iso == null || iso.isEmpty) return 'N/A';
  final parts = iso.toString().split('T');
  return parts.isNotEmpty ? parts[0] : iso.toString();
}

String _classDisplayValue(Map<String, dynamic>? classObj) {
  if (classObj == null) return '';
  final name = classObj['name']?.toString() ?? '';
  final section = classObj['section']?.toString() ?? '';
  return '$name $section'.trim();
}

class TeacherTasksScreen extends StatefulWidget {
  @override
  _TeacherTasksScreenState createState() => _TeacherTasksScreenState();
}

class _TeacherTasksScreenState extends State<TeacherTasksScreen> {
  List<dynamic> tasks = [];
  bool isLoading = true;
  String errorMessage = '';
  String? _createTaskSelectedClass;

  @override
  void initState() {
    super.initState();
    fetchTasks();
  }

  Future<void> fetchTasks() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await api.ApiService.authenticatedRequest(
        'teacher/tasks/',
        method: 'GET',
      );

      debugPrint('Tasks response status: ${response.statusCode}');
      debugPrint('Tasks response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          // Handle both paginated (with 'results' key) and non-paginated responses
          if (data is Map && data.containsKey('results')) {
            tasks = data['results'] is List ? data['results'] : [];
          } else if (data is List) {
            tasks = data;
          } else {
            tasks = [];
          }
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage = 'Failed to load tasks: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Exception loading tasks: $e');
      setState(() {
        errorMessage = 'Error loading tasks: $e';
        isLoading = false;
      });
    }
  }

  Color _getPriorityColor(String? priority) {
    switch (priority?.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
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
                        onPressed: fetchTasks,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : tasks.isEmpty
                  ? const Center(
                      child: Text(
                        'No tasks yet. Create one by clicking the + button!',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: fetchTasks,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          final task = tasks[index];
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
                                          Icons.task_alt,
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
                                              task['title'] ?? 'Untitled Task',
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: _getPriorityColor(task['priority']).withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          task['priority']?.toUpperCase() ?? 'MEDIUM',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: _getPriorityColor(task['priority']),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (task['description'] != null && task['description'].toString().isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(
                                        task['description'],
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                  if (task['subject'] != null && task['subject'].toString().isNotEmpty && task['subject'] != 'General')
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.bookmark_outline, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Subject: ${task['subject']}',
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
                                        'Due: ${_dateOnly(task['due_date'])}',
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                      const SizedBox(width: 16),
                                      if (task['category'] != null)
                                        Chip(
                                          label: Text(
                                            task['category'].toString().toUpperCase(),
                                            style: const TextStyle(fontSize: 10),
                                          ),
                                          backgroundColor: Colors.purple.shade50,
                                          padding: EdgeInsets.zero,
                                        ),
                                      const Spacer(),
                                      if (task['class_obj'] != null && task['class_obj']['name'] != null)
                                        Chip(
                                          label: Text(
                                            _classDisplayValue(task['class_obj'] as Map<String, dynamic>?),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                          backgroundColor: Colors.blue.shade50,
                                        )
                                      else if (task['subject'] != null && task['subject'] != 'General')
                                        Chip(
                                          label: Text(
                                            task['subject'].toString(),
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
                                          _viewTask(task);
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
                                          _editTask(task);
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
                                          _deleteTask(task['id']);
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
        onPressed: _showCreateTaskDialog,
        backgroundColor: const Color(0xFF667eea),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _viewTask(Map<String, dynamic> task) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(task['title'] ?? 'Task Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Description', task['description'] ?? 'No description'),
              if (task['subject'] != null && task['subject'].toString() != 'General')
                _buildDetailRow('Subject', task['subject'].toString()),
              _buildDetailRow('Category', task['category']?.toUpperCase() ?? 'N/A'),
              _buildDetailRow('Priority', task['priority']?.toUpperCase() ?? 'N/A'),
              _buildDetailRow('Due Date', _dateOnly(task['due_date'])),
              if (task['class_obj'] != null && task['class_obj']['name'] != null)
                _buildDetailRow('Class', _classDisplayValue(task['class_obj'] as Map<String, dynamic>?)),
              _buildDetailRow('Created', _dateOnly(task['created_at'])),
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

  Future<void> _deleteTask(int taskId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Task'),
        content: const Text('Are you sure you want to delete this task? This action cannot be undone.'),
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
          'teacher/tasks/$taskId/',
          method: 'DELETE',
        );

        if (response.statusCode == 204) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Task deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
          fetchTasks();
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
            content: Text('Error deleting task: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _editTask(Map<String, dynamic> task) {
    final co = task['class_obj'] as Map<String, dynamic>?;
    final className = co?['name']?.toString() ?? '';
    final sectionStr = co?['section']?.toString() ?? '';
    final String? initialClass = _kTaskClassOptions.contains(className)
        ? className
        : (className.isNotEmpty ? className : null);

    final titleController = TextEditingController(text: task['title']?.toString() ?? '');
    final descriptionController = TextEditingController(text: task['description']?.toString() ?? '');
    final subjectController = TextEditingController(
      text: (task['subject'] != null && task['subject'] != 'General')
          ? task['subject'].toString()
          : '',
    );
    final classController = TextEditingController(text: className);
    final sectionController = TextEditingController(text: sectionStr);
    final submissionDateController = TextEditingController(
      text: task['due_date'] != null ? _dateOnly(task['due_date'].toString()) : '',
    );
    String selectedCategory = task['category'] == 'homework'
        ? 'assignment'
        : (task['category'] ?? 'assignment');
    String selectedPriority = task['priority'] ?? 'medium';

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
                'Edit Task',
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
                          text: 'Task Title',
                          style: TextStyle(color: Colors.black54, fontSize: 16),
                          children: [
                            TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      hintText: 'Enter task title',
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
                      hintText: 'Enter task description',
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
                        items: _kTaskClassOptions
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
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: InputDecoration(
                    label: const Text('Category'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: ['assignment', 'project', 'exam', 'other']
                      .map((cat) => DropdownMenuItem(
                            value: cat,
                            child: Text(cat.toUpperCase()),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setDialogState(() => selectedCategory = value!);
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedPriority,
                  decoration: InputDecoration(
                    label: const Text('Priority'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: ['low', 'medium', 'high']
                      .map((pri) => DropdownMenuItem(
                            value: pri,
                            child: Text(pri.toUpperCase()),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setDialogState(() => selectedPriority = value!);
                  },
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
                          'category': selectedCategory,
                          'priority': selectedPriority,
                          'due_date': submissionDateController.text,
                          'target_class': className,
                          'target_section': sectionName,
                        };
                        if (classId != null) updateData['class_id'] = classId;

                        final response = await api.ApiService.authenticatedRequest(
                          'teacher/tasks/${task['id']}/',
                          method: 'PATCH',
                          body: updateData,
                        );

                        if (response.statusCode == 200) {
                          if (mounted) {
                            Navigator.of(context).pop();
                            fetchTasks();
                            if (mounted) {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Success'),
                                  content: const Text('Task updated successfully!'),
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
                        debugPrint('Error updating task: $e');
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

  void _showCreateTaskDialog() {
    setState(() => _createTaskSelectedClass = null);
    final TextEditingController titleController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController subjectController = TextEditingController();
    final TextEditingController classController = TextEditingController();
    final TextEditingController sectionController = TextEditingController();
    final TextEditingController submissionDateController = TextEditingController();

    bool createLoading = false;
    String createSelectedCategory = 'assignment';
    String createSelectedPriority = 'medium';
    final createFormKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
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
                  child: const Icon(Icons.task_alt, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Create New Task',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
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
                            text: 'Task Title',
                            style: TextStyle(color: Colors.black54, fontSize: 16),
                            children: [
                              TextSpan(text: ' *', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        hintText: 'Enter task title',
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
                        hintText: 'Enter task description',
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
                            value: _createTaskSelectedClass,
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
                            items: _kTaskClassOptions
                                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (v) {
                              setState(() => _createTaskSelectedClass = v);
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
                  DropdownButtonFormField<String>(
                    value: createSelectedCategory,
                    decoration: InputDecoration(
                      label: const Text('Category'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.category),
                    ),
                    items: ['assignment', 'project', 'exam', 'other']
                        .map((cat) => DropdownMenuItem(
                              value: cat,
                              child: Text(cat.toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (value) {
                      setDialogState(() => createSelectedCategory = value ?? 'assignment');
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: createSelectedPriority,
                    decoration: InputDecoration(
                      label: const Text('Priority'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      prefixIcon: const Icon(Icons.flag),
                    ),
                    items: ['low', 'medium', 'high']
                        .map((pri) => DropdownMenuItem(
                              value: pri,
                              child: Text(pri.toUpperCase()),
                            ))
                        .toList(),
                    onChanged: (value) {
                      setDialogState(() => createSelectedPriority = value ?? 'medium');
                    },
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
                          final Map<String, dynamic> taskData = {
                            'title': titleController.text,
                            'description': descriptionController.text,
                            'subject': subjectController.text.trim().isEmpty ? 'General' : subjectController.text.trim(),
                            'category': createSelectedCategory,
                            'priority': createSelectedPriority,
                            'due_date': submissionDateController.text,
                            'target_class': className,
                            'target_section': sectionName,
                          };
                          if (classId != null) taskData['class_id'] = classId;

                          final response = await api.ApiService.authenticatedRequest(
                            'teacher/tasks/',
                            method: 'POST',
                            body: taskData,
                          );

                          if (response.statusCode == 201 || response.statusCode == 200) {
                            if (mounted) {
                              Navigator.of(context).pop();
                              fetchTasks();
                              if (mounted) {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Success'),
                                    content: const Text('Task created successfully!'),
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
                                SnackBar(content: Text('Failed to create task: ${response.statusCode}')),
                              );
                            }
                          }
                        } catch (e) {
                          debugPrint('Error creating task: $e');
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
