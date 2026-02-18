import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/utils/capitalization_formatters.dart';

/// A utility to create a MaterialColor from a single color (used for theme).
MaterialColor createMaterialColor(Color color) {
  List<double> strengths = <double>[.05];
  final Map<int, Color> swatch = <int, Color>{};
  final int r = color.red, g = color.green, b = color.blue;
  for (int i = 1; i < 10; i++) {
    strengths.add(0.1 * i);
  }
  for (var strength in strengths) {
    final double ds = 0.5 - strength;
    swatch[(strength * 1000).round()] = Color.fromRGBO(
      r + ((ds < 0 ? r : (255 - r)) * ds).round(),
      g + ((ds < 0 ? g : (255 - g)) * ds).round(),
      b + ((ds < 0 ? b : (255 - b)) * ds).round(),
      1,
    );
  }
  return MaterialColor(color.value, swatch);
}

/// Model for a material item
class MaterialItem {
  int id;
  String title;
  String subject;
  String className;
  String type;
  String description;
  double sizeMB;
  DateTime date;
  List<String> tags;
  String fileName;

  MaterialItem({
    required this.id,
    required this.title,
    required this.subject,
    required this.className,
    required this.type,
    required this.description,
    required this.sizeMB,
    required this.date,
    required this.tags,
    required this.fileName,
  });
}

/// Dashboard screen
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Mock data
  List<MaterialItem> _materials = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchMaterials();
  }

  Future<void> _fetchMaterials() async {
    setState(() => isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');
      // Using localhost for now as in other files
      final uri = Uri.parse('http://127.0.0.1:8000/api/teacher/study-materials/');
      
      var headers = <String, String>{};
      if (token != null) headers['Authorization'] = 'Bearer $token';

      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        debugPrint('Fetched materials raw: ${response.body}');
        final dynamic decoded = json.decode(response.body);
        List<dynamic> data = [];
        if (decoded is Map<String, dynamic> && decoded.containsKey('results')) {
          data = decoded['results'];
        } else if (decoded is List) {
          data = decoded;
        }

        debugPrint('Parsing ${data.length} items');
        setState(() {
          _materials = data.map((json) {
            // Safe parsing helper
            DateTime parseDate(String? s) {
              if (s == null) return DateTime.now();
              try { return DateTime.parse(s); } catch(_) { return DateTime.now(); }
            }
            
            return MaterialItem(
              id: json['id'] ?? 0,
              title: json['title'] ?? 'Untitled',
              subject: json['subject'] ?? 'Unknown',
              className: json['class_name']?.toString() ?? 'N/A', // Assuming backend sends class info
              type: json['material_type'] ?? 'document',
              description: json['description'] ?? '',
              sizeMB: 0.0, // Backend might not send size, default 0
              date: parseDate(json['material_date'] ?? json['created_at']),
              tags: [], // Parsing tags if needed
              fileName: json['file']?.split('/').last ?? 'file',
            );
          }).toList();
        });
      } else {
         debugPrint('Fetch failed: ${response.statusCode}');
         setState(() {});
      }
    } catch (e) {
      debugPrint('Error fetching materials: $e');
      setState(() {});
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // UI state
  String filterSubject = '';
  String filterClass = '';
  String filterType = '';
  DateTime? filterDate;
  String filterDateStr = '';
  String sortBy = 'date';

  // Upload form controllers
  final _titleController = TextEditingController();
  final _subjectController = TextEditingController(); // Changed to controller
  String selectedClass = '';
  final _sectionController = TextEditingController(); // Changed to controller
  final _typeController = TextEditingController();    // Changed to controller
  String selectedBoard = ''; // Not used but kept for completeness
  DateTime? selectedDate;
  final _tagsController = TextEditingController();
  final _descriptionController = TextEditingController();

  // file picker results
  List<PlatformFile> pickedFiles = [];
  bool isUploading = false;
  double uploadProgress = 0.0;

  // upload simulation
  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    _sectionController.dispose();
    _typeController.dispose();
    _tagsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  List<MaterialItem> get filteredAndSortedMaterials {
    // No filters for now (user requested removal), just return all materials (sorted by date)
    List<MaterialItem> list = List.from(_materials);
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  static const double _maxPdfSizeMB = 40.0;

  // pick files using file_picker — PDF only, max 40 MB
  Future<void> pickFiles() async {
    try {
      debugPrint('Picking PDF file...');
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final picked = result.files.single;
        final sizeBytes = picked.size ?? 0;
        final sizeMB = sizeBytes / (1024 * 1024);
        if (sizeMB > _maxPdfSizeMB) {
          _showSnack('PDF must be 40 MB or smaller. This file is ${sizeMB.toStringAsFixed(1)} MB.');
          return;
        }
        if (!picked.name.toLowerCase().endsWith('.pdf')) {
          _showSnack('Only PDF files are allowed.');
          return;
        }
        debugPrint('File picked: ${picked.name} (${sizeMB.toStringAsFixed(1)} MB)');
        setState(() {
          pickedFiles = result.files;
        });
      } else {
        debugPrint('File picking cancelled.');
      }
    } catch (e) {
      debugPrint('Error picking file: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error picking file: $e')));
    }
  }

  void resetForm() {
    _titleController.clear();
    _subjectController.clear();
    selectedClass = '';
    _sectionController.clear();
    _typeController.clear();
    selectedBoard = '';
    selectedDate = null;
    _tagsController.clear();
    _descriptionController.clear();
    pickedFiles = [];
    if (mounted) setState(() {});
  }
  
  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  Future<http.Response?> uploadMaterial() async {
    // validation
    if (_titleController.text.trim().isEmpty) {
      _showSnack('Please enter a title.');
      return null;
    }
    if (_subjectController.text.trim().isEmpty) {
      _showSnack('Please enter a subject.');
      return null;
    }
    if (selectedClass.isEmpty) { // Fix: check selectedClass directly
      _showSnack('Please select a class.');
      return null;
    }
    if (_sectionController.text.trim().isEmpty) {
      _showSnack('Please enter a section.');
      return null;
    }
    if (_typeController.text.trim().isEmpty) {
      _showSnack('Please enter a material type.');
      return null;
    }
    if (pickedFiles.isEmpty) {
      _showSnack('Please select a PDF file to upload.');
      return null;
    }
    final pickedFile = pickedFiles.first;
    final sizeBytes = pickedFile.size ?? 0;
    final sizeMB = sizeBytes / (1024 * 1024);
    if (sizeMB > _maxPdfSizeMB) {
      _showSnack('PDF must be 40 MB or smaller. This file is ${sizeMB.toStringAsFixed(1)} MB.');
      return null;
    }
    if (!pickedFile.name.toLowerCase().endsWith('.pdf')) {
      _showSnack('Only PDF files are allowed for study materials.');
      return null;
    }

    setState(() {
      isUploading = true;
      uploadProgress = 0.1;
    });

    final token = await _getToken();
    if (token == null) {
      _showSnack('Authentication token not found.');
      setState(() {
        isUploading = false;
        uploadProgress = 0.0;
      });
      return null;
    }

    // Using localhost for consistency
    final uri = Uri.parse('http://127.0.0.1:8000/api/teacher/study-materials/');
    
    var request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $token';
    
    request.fields['title'] = _titleController.text.trim();
    request.fields['description'] = _descriptionController.text.trim();
    request.fields['subject'] = _subjectController.text.trim();
    request.fields['class_name'] = selectedClass; 
    request.fields['section'] = _sectionController.text.trim(); 
    request.fields['material_type'] = _typeController.text.trim();
    request.fields['tags'] = _tagsController.text;
    if (selectedDate != null) {
      request.fields['material_date'] = "${selectedDate!.year}-${selectedDate!.month.toString().padLeft(2, '0')}-${selectedDate!.day.toString().padLeft(2, '0')}";
    }

    // File
    final file = pickedFiles.first;
    if (file.bytes != null) {
      request.files.add(http.MultipartFile.fromBytes(
        'file', 
        file.bytes!, 
        filename: file.name
      ));
    } else if (file.path != null) {
      request.files.add(await http.MultipartFile.fromPath(
        'file', 
        file.path!
      ));
    }

    try {
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return response;
    } catch (e) {
       debugPrint('Error uploading: $e');
       return null;
    } finally {
       if (mounted) {
         setState(() {
           isUploading = false;
           uploadProgress = 0.0;
         });
       }
    }
  }

  Future<void> _deleteMaterial(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Material?'),
        content: const Text('Are you sure you want to delete this material? This will remove it from the server.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      final token = await _getToken();
      if (token == null) {
        _showSnack('Authentication token not found.');
        return;
      }
      final uri = Uri.parse('http://127.0.0.1:8000/api/teacher/study-materials/$id/');
      final response = await http.delete(uri, headers: {'Authorization': 'Bearer $token'});
      if (!mounted) return;
      if (response.statusCode == 204 || response.statusCode == 200) {
        setState(() => _materials.removeWhere((m) => m.id == id));
        _showSnack('Material deleted.');
      } else {
        final msg = json.decode(response.body) is Map ? (json.decode(response.body) as Map)['detail']?.toString() : null;
        _showSnack(msg ?? 'Failed to delete: ${response.statusCode}');
      }
    } catch (e) {
      if (mounted) _showSnack('Error deleting: $e');
    }
  }

  Future<void> _editMaterial(int id) async {
    final item = _materials.firstWhere((m) => m.id == id, orElse: () => throw 'not found');
    final titleCtrl = TextEditingController(text: item.title);
    final descCtrl = TextEditingController(text: item.description);
    final subjectCtrl = TextEditingController(text: item.subject);
    final typeCtrl = TextEditingController(text: item.type);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Material'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title'), textCapitalization: TextCapitalization.sentences),
              const SizedBox(height: 12),
              TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject'), textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              TextField(controller: typeCtrl, decoration: const InputDecoration(labelText: 'Type'), textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description'), textCapitalization: TextCapitalization.sentences, maxLines: 3),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final title = titleCtrl.text.trim();
              final description = descCtrl.text.trim();
              final subject = subjectCtrl.text.trim();
              final materialType = typeCtrl.text.trim();
              if (title.isEmpty) {
                _showSnack('Title is required.');
                return;
              }
              Navigator.pop(context);
              try {
                final token = await _getToken();
                if (token == null) {
                  _showSnack('Authentication token not found.');
                  return;
                }
                final uri = Uri.parse('http://127.0.0.1:8000/api/teacher/study-materials/$id/');
                final response = await http.patch(
                  uri,
                  headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
                  body: json.encode({
                    'title': title,
                    'description': description,
                    'subject': subject.isEmpty ? null : subject,
                    'material_type': materialType.isEmpty ? null : materialType,
                  }),
                );
                if (!mounted) return;
                if (response.statusCode == 200) {
                  await _fetchMaterials();
                  _showSnack('Material updated.');
                } else {
                  final body = json.decode(response.body);
                  final msg = body is Map ? body['detail']?.toString() : null;
                  _showSnack(msg ?? 'Failed to update: ${response.statusCode}');
                }
              } catch (e) {
                if (mounted) _showSnack('Error updating: $e');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _downloadMaterial(MaterialItem item) {
    _showSnack('Downloading ${item.fileName} ...');
    // Implement actual download logic here
  }

  String fmtDate(DateTime d) {
    return "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
  }

  // Dialog to show upload form
  void _showUploadDialog() {
    final formKey = GlobalKey<FormState>();
    
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Upload New Material'),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFormField(
                          'Title',
                          TextFormField(
                            controller: _titleController,
                            decoration: const InputDecoration(border: OutlineInputBorder()),
                            textCapitalization: TextCapitalization.sentences,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          isRequired: true,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Subject',
                          TextFormField(
                            controller: _subjectController,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              hintText: 'e.g. Mathematics',
                            ),
                            textCapitalization: TextCapitalization.words,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          isRequired: true,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Class',
                          DropdownButtonFormField<String>(
                            value: selectedClass.isEmpty ? null : selectedClass,
                            items: [
                              const DropdownMenuItem(value: 'nursery', child: Text('Nursery')),
                              const DropdownMenuItem(value: 'lkg', child: Text('LKG')),
                              const DropdownMenuItem(value: 'ukg', child: Text('UKG')),
                              ...List.generate(12, (i) => DropdownMenuItem(value: 'Class ${i+1}', child: Text('Class ${i+1}'))),
                            ],
                            onChanged: (v) => setDialogState(() => selectedClass = v ?? ''),
                            decoration: const InputDecoration(border: OutlineInputBorder()),
                            validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                          ),
                          isRequired: true,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Section',
                          TextFormField(
                            controller: _sectionController,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              hintText: 'e.g. A',
                            ),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [FirstLetterUpperCaseFormatter()],
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          isRequired: true,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Type',
                          TextFormField(
                            controller: _typeController,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              hintText: 'e.g. Notes',
                            ),
                            textCapitalization: TextCapitalization.words,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                          ),
                          isRequired: true,
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Description',
                          TextFormField(
                            controller: _descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(border: OutlineInputBorder()),
                            textCapitalization: TextCapitalization.sentences,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Date',
                          GestureDetector(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedDate ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                // We update the parent state AND the dialog state just in case
                                setState(() => selectedDate = picked);
                                setDialogState(() => selectedDate = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    selectedDate == null
                                        ? 'Select Date (Optional)'
                                        : "${selectedDate!.day}-${selectedDate!.month}-${selectedDate!.year}",
                                    style: TextStyle(
                                      color: selectedDate == null ? Colors.grey[700] : Colors.black,
                                    ),
                                  ),
                                  const Spacer(),
                                  const Icon(Icons.calendar_today, size: 20, color: Colors.grey),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildFormField(
                          'Attachment',
                          GestureDetector(
                            onTap: () async {
                                await pickFiles();
                                // Force rebuild of dialog to show picked file
                                setDialogState(() {});
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                              borderRadius: BorderRadius.circular(8),
                              color: Theme.of(context).primaryColor.withOpacity(0.04),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                const Icon(Icons.upload_file),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    pickedFiles.isEmpty
                                        ? 'Click to select file'
                                        : 'Selected: ${pickedFiles.first.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        isRequired: true,
                        ),
                        if (isUploading) ...[
                           const SizedBox(height: 12),
                           LinearProgressIndicator(value: uploadProgress),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                     resetForm();
                     Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isUploading ? null : () async {
                    if (formKey.currentState?.validate() != true) {
                      return;
                    }
                    if (pickedFiles.isEmpty) {
                       _showSnack('Please select a file.');
                       return;
                    }
                    
                    // Start upload which updates parent state (isUploading)
                    // We need to update dialog state to show progress bar
                    setDialogState(() => isUploading = true);
                    final response = await uploadMaterial(); // Assuming uploadMaterial returns http.Response
                    
                    if (response != null && response.statusCode == 201) {
                      // If dialog is still open (successful upload), update state
                      if (mounted) {
                         setDialogState(() {
                           isUploading = false;
                         });
                      }
                      Navigator.pop(context); // Close dialog on success
                      _showSnack('Material uploaded successfully!');
                      _fetchMaterials(); // Refresh materials list
                    } else {
                      debugPrint(response?.body);
                      String errorMsg = 'Failed to upload: ${response?.statusCode ?? 'Unknown error'}';
                      try {
                        final decoded = json.decode(response?.body ?? '{}');
                        if (decoded is Map && decoded.containsKey('detail')) {
                          errorMsg = decoded['detail'];
                        } else if (decoded is Map) {
                           errorMsg = decoded.toString();
                        }
                      } catch (_) {}
                      
                      _showSnack(errorMsg);
                      if (mounted) {
                         setDialogState(() => isUploading = false);
                      }
                    }
                  },
                  child: Text(isUploading ? 'Uploading...' : 'Upload'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Responsive: change layout based on width
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF8E6BFF), Color(0xFF7A4BE6)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 10,
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Teacher',
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isNarrow = width < 900;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18.0),
                child: Text(
                  'Study Materials Management',
                  style: TextStyle(
                    fontSize: isNarrow ? 26 : 34,
                    fontWeight: FontWeight.w800,
                    foreground: Paint()
                      ..shader = const LinearGradient(
                        colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                      ).createShader(const Rect.fromLTWH(0, 0, 200, 70)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18.0),
                child: const Text(
                  'Manage your uploaded study materials',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
              const SizedBox(height: 20),
              
              if (isLoading)
                const Expanded(child: Center(child: CircularProgressIndicator()))
              else
                Expanded(
                  child: filteredAndSortedMaterials.isEmpty 
                  ? const Center(child: Text('No study materials found.'))
                  : ListView.builder(
                    padding: const EdgeInsets.all(18),
                    itemCount: filteredAndSortedMaterials.length,
                    itemBuilder: (context, index) {
                       final item = filteredAndSortedMaterials[index];
                       return Container(
                         margin: const EdgeInsets.only(bottom: 12),
                         decoration: BoxDecoration(
                           color: Colors.white,
                           borderRadius: BorderRadius.circular(12),
                           boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                         ),
                         child: ListTile(
                           leading: const CircleAvatar(child: Icon(Icons.description)),
                           title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                           subtitle: Column(
                             crossAxisAlignment: CrossAxisAlignment.start,
                             children: [
                               Text('${item.subject.toUpperCase()} • ${item.className} • ${item.type}'),
                               Text(fmtDate(item.date), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                             ],
                           ),
                           trailing: Row(
                             mainAxisSize: MainAxisSize.min,
                             children: [
                               IconButton(
                                 icon: const Icon(Icons.edit, color: Color(0xFF667EEA)),
                                 onPressed: () => _editMaterial(item.id),
                               ),
                               IconButton(
                                 icon: const Icon(Icons.download, color: Colors.blue),
                                 onPressed: () => _downloadMaterial(item),
                               ),
                               IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _deleteMaterial(item.id),
                               ),
                             ],
                           ),
                         ),
                       );
                    },
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showUploadDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Material'),
      ),
    );
  }

  Widget _buildFormField(String label, Widget child, {bool isRequired = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.black,
              fontFamily: 'Segoe UI',
            ),
            children: [
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

/// Widget for individual material card (not used in ListView directly but kept for possible use)
class MaterialCard extends StatelessWidget {
  final MaterialItem item;
  final VoidCallback onDownload;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const MaterialCard({
    super.key,
    required this.item,
    required this.onDownload,
    required this.onEdit,
    required this.onDelete,
  });

  String fmtDate(DateTime d) =>
      "${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}";

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        color: Colors.white,
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // header (stacked)
          Text(
            item.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            "${capitalize(item.subject)} • ${item.className.replaceAll('class-', 'Class ')}",
            style: const TextStyle(
              color: Color(0xFF667EEA),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          // action buttons aligned to right
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onDownload,
                icon: const Icon(Icons.download_outlined, color: Colors.green),
              ),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, color: Color(0xFF667EEA)),
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ],
          ),

          const SizedBox(height: 4),
          Text(
            item.description,
            style: const TextStyle(color: Colors.black87),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.insert_drive_file, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    "${item.sizeMB.toStringAsFixed(1)} MB",
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    fmtDate(item.date),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: item.tags.map((t) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  t,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  static String capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
