
import 'dart:async';
import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Model for a material item
class MaterialItem {
  int id;
  String title;
  String subject;
  String? className;
  String? type;
  String description;
  double? sizeMB;
  DateTime date;
  String? fileUrl;
  String? fileName;

  MaterialItem({
    required this.id,
    required this.title,
    required this.subject,
    this.className,
    this.type,
    required this.description,
    this.sizeMB,
    required this.date,
    this.fileUrl,
    this.fileName,
  });

  factory MaterialItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final idInt = id is int ? id : int.tryParse(id?.toString() ?? '') ?? 0;
    final dateRaw = json['material_date'];
    DateTime parsedDate = DateTime.now();
    if (dateRaw != null && dateRaw.toString().isNotEmpty) {
      try {
        parsedDate = DateTime.parse(dateRaw.toString());
      } catch (_) {}
    }
    final fileUrlVal = json['file_url'] ?? json['file'] ?? json['file_path'];
    final fileUrlStr = fileUrlVal != null && fileUrlVal.toString().isNotEmpty ? fileUrlVal.toString() : null;
    return MaterialItem(
      id: idInt,
      title: json['title']?.toString() ?? 'Untitled',
      subject: json['subject']?.toString() ?? 'General',
      className: json['class_section']?.toString(),
      type: json['material_type']?.toString(),
      description: json['description']?.toString() ?? '',
      sizeMB: json['file_size'] != null ? double.tryParse(json['file_size'].toString()) : null,
      date: parsedDate,
      fileUrl: fileUrlStr,
      fileName: fileUrlStr != null ? fileUrlStr.split('/').last : 'document',
    );
  }
}

/// Parent Study Material Screen
class ParentStudyMaterialScreen extends StatefulWidget {
  final String? studentId;
  const ParentStudyMaterialScreen({super.key, this.studentId});

  @override
  State<ParentStudyMaterialScreen> createState() => _ParentStudyMaterialScreenState();
}

class _ParentStudyMaterialScreenState extends State<ParentStudyMaterialScreen> {
  List<MaterialItem> _materials = [];
  bool _isLoading = true;
  String? _error;

  // UI state
  String filterSubject = '';
  String filterType = '';
  String sortBy = 'date';

  @override
  void initState() {
    super.initState();
    _loadMaterials();
  }

  Future<void> _loadMaterials() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await ApiService.fetchStudyMaterials(studentId: widget.studentId);
      if (data != null) {
        setState(() {
          _materials = data.map((item) => MaterialItem.fromJson(item)).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Failed to load study materials';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  List<MaterialItem> get filteredAndSortedMaterials {
    List<MaterialItem> list = _materials.where((m) {
      final subjectMatch = filterSubject.isEmpty || m.subject.toLowerCase() == filterSubject.toLowerCase();
      final typeMatch = filterType.isEmpty || (m.type != null && m.type!.toLowerCase() == filterType.toLowerCase());
      return subjectMatch && typeMatch;
    }).toList();

    switch (sortBy) {
      case 'name':
        list.sort((a, b) => a.title.compareTo(b.title));
        break;
      case 'size':
        list.sort((a, b) => (a.sizeMB ?? 0).compareTo(b.sizeMB ?? 0));
        break;
      case 'type':
        list.sort((a, b) => (a.type ?? '').compareTo(b.type ?? ''));
        break;
      default:
        list.sort((a, b) => b.date.compareTo(a.date));
    }

    return list;
  }

  // compute summary metrics
  int get totalMaterialsCount => _materials.length;
  double get totalSizeMB => _materials.fold(0.0, (p, e) => p + (e.sizeMB ?? 0));
  int get thisMonthCount {
    final now = DateTime.now();
    return _materials.where((m) => m.date.year == now.year && m.date.month == now.month).length;
  }

  Widget _buildStatCard(String icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(icon, style: const TextStyle(fontSize: 20)),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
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
    );
  }

  Widget _buildFilterChip(String label, String value, String currentValue, Function(String) onSelected) {
    final isSelected = value == currentValue;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(isSelected ? '' : value),
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFF5A67C4).withOpacity(0.2),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF5A67C4) : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF5A67C4) : Colors.grey.shade300,
        ),
      ),
    );
  }

  Future<void> _launchUrl(String? url) async {
    if (url == null || url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open file')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Study Materials'),
        backgroundColor: const Color(0xFF5A67C4),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _loadMaterials,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Stats Row
                        Row(
                          children: [
                            Expanded(child: _buildStatCard('📚', totalMaterialsCount.toString(), 'Total Files', Colors.blue)),
                            const SizedBox(width: 12),
                            Expanded(child: _buildStatCard('📅', thisMonthCount.toString(), 'New This Month', Colors.green)),
                          ],
                        ),
                        const SizedBox(height: 24),
                        // Filters removed as per request
                        const SizedBox(height: 16),

                        // List of Materials
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredAndSortedMaterials.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final item = filteredAndSortedMaterials[index];
                            return Card(
                              elevation: 2,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(16),
                                leading: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF5A67C4).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.description, color: Color(0xFF5A67C4)),
                                ),
                                title: Text(
                                  item.title,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Chip(
                                          label: Text(item.subject, style: const TextStyle(fontSize: 10, color: Colors.white)),
                                          backgroundColor: Colors.blueGrey,
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        const SizedBox(width: 8),
                                        if (item.type != null)
                                          Chip(
                                            label: Text(item.type!, style: const TextStyle(fontSize: 10)),
                                            backgroundColor: Colors.grey.shade200,
                                            visualDensity: VisualDensity.compact,
                                            padding: EdgeInsets.zero,
                                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                        const Spacer(),
                                        Text(
                                          '${item.date.year}-${item.date.month}-${item.date.day}',
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                onTap: () => _showMaterialDetails(context, item),
                                trailing: IconButton(
                                    icon: const Icon(Icons.download_rounded, color: Color(0xFF5A67C4)),
                                    onPressed: () => _launchUrl(item.fileUrl),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (filteredAndSortedMaterials.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(32.0),
                              child: Center(child: Text('No study materials found')),
                            ),
                        ],
                      ),
                    ),
                  ),
      );
    }

  IconData _getFileIcon(String? type) {
    if (type == null) return Icons.insert_drive_file;
    type = type.toLowerCase();
    if (type.contains('pdf')) return Icons.picture_as_pdf;
    if (type.contains('image') || type.contains('jpg') || type.contains('png')) return Icons.image;
    if (type.contains('video') || type.contains('mp4')) return Icons.video_file;
    if (type.contains('doc')) return Icons.description;
    return Icons.insert_drive_file;
  }

  void _showMaterialDetails(BuildContext context, MaterialItem item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(_getFileIcon(item.type), color: const Color(0xFF5A67C4)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow(Icons.subject, 'Subject', item.subject),
            const SizedBox(height: 12),
            _buildDetailRow(Icons.calendar_today, 'Date', '${item.date.day}/${item.date.month}/${item.date.year}'),
            if (item.sizeMB != null) ...[
              const SizedBox(height: 12),
              _buildDetailRow(Icons.data_usage, 'Size', '${item.sizeMB!.toStringAsFixed(2)} MB'),
            ],
            if (item.description.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Description:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 4),
              Text(item.description),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _launchUrl(item.fileUrl);
            },
            icon: const Icon(Icons.open_in_browser),
            label: const Text('Open File'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5A67C4),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
        Expanded(child: Text(value)),
      ],
    );
  }
}
