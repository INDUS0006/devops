import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/api_service.dart';
import 'services/download_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Awards page for parent portal: shows awards for the selected student,
/// with View Certificate and Download (save to device gallery).
class ParentAwardsPage extends StatefulWidget {
  final String? studentId;

  const ParentAwardsPage({super.key, this.studentId});

  @override
  State<ParentAwardsPage> createState() => _ParentAwardsPageState();
}

class _ParentAwardsPageState extends State<ParentAwardsPage> {
  List<Map<String, dynamic>> _awards = [];
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAwards();
  }

  Future<void> _loadAwards() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      String? studentId = widget.studentId;
      if (studentId == null || studentId.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        studentId = prefs.getString('selected_student_id');
      }
      final profile = await ApiService.fetchStudentProfile(studentId: studentId);
      if (profile != null && profile['awards'] is List) {
        final list = profile['awards'] as List;
        setState(() {
          _awards = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _loading = false;
        });
      } else {
        setState(() {
          _awards = [];
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load awards: $e';
        _loading = false;
      });
    }
  }

  void _showCertificateDialog(Map<String, dynamic> award) {
    final docUrl = award['document_url'] ?? award['document'];
    if (docUrl == null || docUrl.toString().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No certificate document available')),
      );
      return;
    }

    String fullUrl = docUrl.toString();
    if (!fullUrl.startsWith('http')) {
      String path = fullUrl;
      if (!path.startsWith('/media/') && !path.startsWith('media/')) {
        path = '/media/${path.startsWith('/') ? path.substring(1) : path}';
      }
      final mediaBase = 'http://127.0.0.1:8000';
      fullUrl = '$mediaBase${path.startsWith('/') ? '' : '/'}$path';
    }

    final title = award['title']?.toString() ?? 'Certificate';
    final id = award['id']?.toString() ?? '0';
    final safeFileName = '${title.replaceAll(RegExp(r'[^\w\s-]'), '_')}_$id.jpg';

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(10),
          child: Container(
            width: double.infinity,
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              children: [
                // Header with Download at top
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Certificate: $title',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.download, size: 20),
                        label: const Text('Download'),
                        onPressed: () async {
                          try {
                            await DownloadService.downloadCertificate(fullUrl, safeFileName);
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Certificate saved to gallery')),
                              );
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Download failed: $e')),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF667eea),
                          foregroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                    ],
                  ),
                ),
                // Image viewer
                Expanded(
                  child: Container(
                    color: Colors.grey[200],
                    child: InteractiveViewer(
                      panEnabled: true,
                      minScale: 0.5,
                      maxScale: 4.0,
                      child: Center(
                        child: Image.network(
                          fullUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return const Center(child: CircularProgressIndicator());
                          },
                          errorBuilder: (context, error, stackTrace) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.broken_image, size: 64, color: Colors.grey),
                              const SizedBox(height: 10),
                              const Text('Could not load certificate image'),
                              TextButton(
                                onPressed: () => launchUrl(Uri.parse(fullUrl)),
                                child: const Text('Open in Browser'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Open in Browser'),
                        onPressed: () => launchUrl(Uri.parse(fullUrl), mode: LaunchMode.externalApplication),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Awards', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF667eea),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_errorMessage!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      ElevatedButton(onPressed: _loadAwards, child: const Text('Retry')),
                    ],
                  ),
                )
              : _awards.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.emoji_events_outlined, size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'No awards yet',
                            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadAwards,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _awards.length,
                        itemBuilder: (context, index) {
                          final award = _awards[index];
                          final hasDoc = award['document'] != null &&
                              award['document'].toString().isNotEmpty ||
                              award['document_url'] != null &&
                                  award['document_url'].toString().isNotEmpty;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          award['title'] ?? 'Award',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      if (award['level'] != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade100,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            award['level'].toString(),
                                            style: TextStyle(
                                              color: Colors.amber.shade900,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${award['date'] ?? 'N/A'} • ${award['category'] ?? 'General'}',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (award['description'] != null &&
                                      award['description'].toString().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      award['description'].toString(),
                                      style: TextStyle(
                                        color: Colors.grey[700],
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                  if (hasDoc) ...[
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      height: 36,
                                      child: ElevatedButton.icon(
                                        icon: const Icon(Icons.visibility, size: 18),
                                        label: const Text('View Certificate'),
                                        onPressed: () => _showCertificateDialog(award),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF667eea),
                                          foregroundColor: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
