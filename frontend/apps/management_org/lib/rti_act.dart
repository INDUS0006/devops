import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:main_login/main.dart' as main_login;
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_picker/file_picker.dart';
import 'widgets/management_sidebar.dart';
import 'widgets/school_profile_header.dart';
import 'fees.dart';
import 'dashboard.dart';

class RTIDocument {
  final int id;
  final String title;
  final String category;
  final String description;
  final String document;
  final String? documentUrl;
  final String publishedDate;
  final bool isActive;
  final String? schoolId;
  final String? schoolName;
  final String? createdAt;
  final String? updatedAt;

  const RTIDocument({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.document,
    this.documentUrl,
    required this.publishedDate,
    required this.isActive,
    this.schoolId,
    this.schoolName,
    this.createdAt,
    this.updatedAt,
  });

  factory RTIDocument.fromJson(Map<String, dynamic> json) {
    return RTIDocument(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      category: json['category'] ?? 'Other',
      description: json['description'] ?? '',
      document: json['document'] ?? '',
      documentUrl: json['document_url'],
      publishedDate: json['published_date'] ?? '',
      isActive: json['is_active'] ?? true,
      schoolId: json['school_id'],
      schoolName: json['school_name'],
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
    );
  }
}

class RTIActPage extends StatefulWidget {
  const RTIActPage({Key? key}) : super(key: key);

  @override
  State<RTIActPage> createState() => _RTIActPageState();
}

class _RTIActPageState extends State<RTIActPage> {
  List<RTIDocument> _documents = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  late List<RTIDocument> _visibleDocuments;

  final List<String> _categories = [
    'All',
    'Policy',
    'Guideline',
    'Form',
    'Disclosure',
    'Annual Report',
    'Circular',
    'Other'
  ];

  bool get _canEdit => ApiService().userRole != 'financial';

  @override
  void initState() {
    super.initState();
    _visibleDocuments = [];
    _loadDocuments();
  }

  Future<void> _loadDocuments() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final apiService = ApiService();
      await apiService.initialize();
      final response = await apiService.get(Endpoints.rtiDocuments);

      if (response.success && response.data != null) {
        List<dynamic> docsJson;
        if (response.data is List) {
          docsJson = response.data as List<dynamic>;
        } else if (response.data is Map) {
          final dataMap = response.data as Map<String, dynamic>;
          docsJson = dataMap['results'] ?? dataMap['data'] ?? [];
        } else {
          docsJson = [];
        }

        setState(() {
          _documents = docsJson.map((json) => RTIDocument.fromJson(json as Map<String, dynamic>)).toList();
          _applyFilters();
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = response.error ?? 'Failed to load RTI documents';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading documents: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _visibleDocuments = _documents.where((doc) {
        final matchesSearch = doc.title.toLowerCase().contains(query) ||
            doc.description.toLowerCase().contains(query);
        final matchesCategory = _selectedCategory == 'All' || doc.category == _selectedCategory;
        return matchesSearch && matchesCategory;
      }).toList();
    });
  }

  Future<void> _viewDocument(RTIDocument doc) async {
    final url = doc.documentUrl ?? doc.document;
    if (url.isEmpty) return;

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open document')),
        );
      }
    }
  }

  Widget _buildBackButton() {
    return InkWell(
      onTap: () => Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ApiService().userRole == 'financial'
              ? FeesManagementPage()
              : const DashboardPage(),
        ),
      ),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6C757D), Color(0xFF495057)],
          ),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF495057).withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.arrow_back, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              ApiService().userRole == 'financial' ? 'Back to Dashboard' : 'Back to Dashboard',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const ManagementSidebar(activeRoute: '/rti-act'),
      body: Row(
        children: [
          if (MediaQuery.of(context).size.width > 900)
            const ManagementSidebar(activeRoute: '/rti-act'),
          Expanded(
            child: Column(
              children: [
                SchoolProfileHeader(apiService: ApiService()),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.construction, size: 80, color: Colors.indigo.shade200),
                        const SizedBox(height: 24),
                        Text(
                          'Coming Soon',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo.shade900,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'The RTI Act Documents module is currently under development.\nPlease check back later.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        const SizedBox(height: 32),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pushReplacementNamed(context, '/dashboard'),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Back to Dashboard'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Builder(
      builder: (context) {
        final narrow = MediaQuery.sizeOf(context).width < 500;
        return Row(
          children: [
            Expanded(
              child: Text(
                'RTI Act',
                style: TextStyle(
                  fontSize: narrow ? 20 : 28,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E1E2D),
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (narrow) ...[
                  IconButton(
                    onPressed: () => _handleBackButton(context),
                    icon: const Icon(Icons.arrow_back),
                    tooltip: 'Back to Dashboard',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF5C51FF).withValues(alpha: 0.15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Logout'),
                          content: const Text('Are you sure you want to logout?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const main_login.LoginScreen(),
                                  ),
                                  (route) => false,
                                );
                              },
                              child: const Text('Logout', style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                    },
                    icon: const Icon(Icons.logout, color: Color(0xFFFF6B6B)),
                    tooltip: 'Logout',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B6B).withValues(alpha: 0.15),
                    ),
                  ),
                ] else
                  ElevatedButton.icon(
                    onPressed: () => _handleBackButton(context),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back to Dashboard'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5C51FF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _handleBackButton(BuildContext context) {
    Navigator.of(context).pushNamedAndRemoveUntil('/financial-dashboard', (route) => false);
  }

  Widget _buildStatsCards() {
    return Row(
      children: [
        _buildStatItem('Total Documents', _documents.length.toString(), Icons.folder_outlined, Colors.blue),
        const SizedBox(width: 16),
        _buildStatItem('Proactive Disclosures', _documents.where((d) => d.category == 'Disclosure').length.toString(), Icons.visibility_outlined, Colors.green),
        const SizedBox(width: 16),
        _buildStatItem('Forms & Guidelines', _documents.where((d) => d.category == 'Form' || d.category == 'Guideline').length.toString(), Icons.assignment_outlined, Colors.orange),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilter() {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: _searchController,
            onChanged: (v) => _applyFilters(),
            decoration: InputDecoration(
              hintText: 'Search documents...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCategory,
                isExpanded: true,
                items: _categories.map((String category) {
                  return DropdownMenuItem<String>(
                    value: category,
                    child: Text(category),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  if (newValue != null) {
                    setState(() {
                      _selectedCategory = newValue;
                      _applyFilters();
                    });
                  }
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentsGrid() {
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 3 : MediaQuery.of(context).size.width > 800 ? 2 : 1,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 2.5,
      ),
      itemCount: _visibleDocuments.length,
      itemBuilder: (context, index) {
        final doc = _visibleDocuments[index];
        return _buildDocumentCard(doc);
      },
    );
  }

  Widget _buildDocumentCard(RTIDocument doc) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.picture_as_pdf, color: Colors.red),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  doc.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  doc.category,
                  style: TextStyle(
                    color: const Color(0xFF5C51FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Published: ${doc.publishedDate}',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.download, color: Color(0xFF5C51FF)),
                onPressed: () => _viewDocument(doc),
                tooltip: 'Download',
              ),
              if (_canEdit)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onSelected: (val) {
                    if (val == 'edit') {
                      _showAddDialog(doc: doc);
                    } else if (val == 'delete') {
                      _confirmDelete(doc);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddDialog({RTIDocument? doc}) {
    showDialog(
      context: context,
      builder: (context) => RTIDocumentDialog(
        document: doc,
        onSave: () {
          _loadDocuments();
        },
      ),
    );
  }

  void _confirmDelete(RTIDocument doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text('Are you sure you want to delete "${doc.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _deleteDocument(doc);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteDocument(RTIDocument doc) async {
    try {
      final apiService = ApiService();
      final response = await apiService.delete('${Endpoints.rtiDocuments}${doc.id}/');
      if (response.success) {
        _loadDocuments();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Document deleted successfully')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.error ?? 'Failed to delete document')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }
}

class RTIDocumentDialog extends StatefulWidget {
  final RTIDocument? document;
  final VoidCallback onSave;

  const RTIDocumentDialog({Key? key, this.document, required this.onSave}) : super(key: key);

  @override
  State<RTIDocumentDialog> createState() => _RTIDocumentDialogState();
}

class _RTIDocumentDialogState extends State<RTIDocumentDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late String _category;
  late DateTime _publishedDate;
  bool _isActive = true;
  String? _fileName;
  Uint8List? _fileBytes;
  bool _isSaving = false;

  final List<String> _categories = [
    'Policy',
    'Guideline',
    'Form',
    'Disclosure',
    'Annual Report',
    'Circular',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.document?.title ?? '');
    _descriptionController = TextEditingController(text: widget.document?.description ?? '');
    _category = widget.document?.category ?? 'Other';
    _publishedDate = widget.document != null 
        ? DateTime.parse(widget.document!.publishedDate) 
        : DateTime.now();
    _isActive = widget.document?.isActive ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'png'],
    );

    if (result != null && result.files.single.bytes != null) {
      setState(() {
        _fileName = result.files.single.name;
        _fileBytes = result.files.single.bytes;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.document == null && _fileBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a document file')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final apiService = ApiService();
      final fields = {
        'title': _titleController.text,
        'category': _category,
        'description': _descriptionController.text,
        'published_date': _publishedDate.toIso8601String().split('T')[0],
        'is_active': _isActive.toString(),
      };

      ApiResponse response;
      if (widget.document == null) {
        // Create new
        response = await apiService.uploadFile(
          Endpoints.rtiDocuments,
          fileBytes: _fileBytes!,
          fileName: _fileName!,
          fieldName: 'document',
          additionalFields: fields,
        );
      } else {
        // Update
        if (_fileBytes != null) {
          // Update with new file
          response = await apiService.uploadFile(
            '${Endpoints.rtiDocuments}${widget.document!.id}/',
            fileBytes: _fileBytes!,
            fileName: _fileName!,
            fieldName: 'document',
            method: 'PATCH',
            additionalFields: fields,
          );
        } else {
          // Update without changing file
          response = await apiService.patch(
            '${Endpoints.rtiDocuments}${widget.document!.id}/',
            body: fields,
          );
        }
      }

      if (response.success) {
        widget.onSave();
        if (mounted) Navigator.pop(context);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.error ?? 'Failed to save document')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.document == null ? 'Add RTI Document' : 'Edit RTI Document'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Title *'),
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _category = v!),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                ListTile(
                  title: const Text('Published Date'),
                  subtitle: Text('${_publishedDate.day}/${_publishedDate.month}/${_publishedDate.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _publishedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (date != null) setState(() => _publishedDate = date);
                  },
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Is Active'),
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _fileName ?? widget.document?.document.split('/').last ?? 'No file selected',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _pickFile,
                        child: const Text('Pick File'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5C51FF), foregroundColor: Colors.white),
          child: _isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
        ),
      ],
    );
  }
}
