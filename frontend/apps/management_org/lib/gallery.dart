import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';
import 'package:core/api/api_service.dart';
import 'dart:ui';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:main_login/main.dart' as main_login;
import 'main.dart' as app;
import 'dashboard.dart';
import 'fees.dart';


class PhotoEntry {
  final int id;
  final String photoId;
  final String title;
  final String category;
  final String description;
  final DateTime date;
  final String photographer;
  final String location;
  final String emoji;
  bool isFavorite;
  List<Uint8List> images;

  PhotoEntry({
    required this.id,
    required this.photoId,
    required this.title,
    required this.category,
    required this.description,
    required this.date,
    required this.photographer,
    required this.location,
    required this.emoji,
    this.isFavorite = false,
    List<Uint8List>? images,
  }) : images = images ?? [];
}

// ... existing code ...



class PhotoGalleryPage extends StatefulWidget {
  const PhotoGalleryPage({super.key});

  @override
  State<PhotoGalleryPage> createState() => _PhotoGalleryPageState();
}

class _PhotoGalleryPageState extends State<PhotoGalleryPage> {
  final List<PhotoEntry> _allPhotos = [];

  late List<PhotoEntry> _visiblePhotos;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  final _formKey = GlobalKey<FormState>();
  final _photoIdController = TextEditingController(); // Added Photo ID controller
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _photographerController = TextEditingController();
  final _locationController = TextEditingController();

  String? _newCategory;
  DateTime? _newDate;
  List<Uint8List> _selectedImageBytes = [];

  String _searchQuery = '';
  String? _categoryFilter;
  String? _dateFilter;
  bool _isLoading = true;
  bool _isAddingPhoto = false;
  
  // -- Helper Widgets --

  Widget _buildUserInfo() {
    return SchoolProfileHeader(apiService: ApiService());
  }

  void _goToDashboard() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ApiService().userRole == 'financial'
            ? FeesManagementPage()
            : DashboardPage(),
      ),
    );
  }

  Widget _buildBackButton() {
    return InkWell(
      onTap: _goToDashboard,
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
        child: const Row(
          children: [
            Icon(Icons.arrow_back, size: 16, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Back to Dashboard',
              style: TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButtonCompact() {
    return IconButton(
      onPressed: _goToDashboard,
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Back to Dashboard',
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF6C757D).withValues(alpha: 0.15),
      ),
    );
  }

  Widget _buildLogoutButtonCompact() {
    return IconButton(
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
    );
  }

  @override
  void initState() {
    super.initState();
    _visiblePhotos = List<PhotoEntry>.from(_allPhotos);
    _fetchGalleries();
  }

  @override
  void dispose() {
    _photoIdController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _photographerController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _showNotification(String message, {bool isError = false}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isError ? 'Error' : 'Notification'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _filterPhotos() {
    setState(() {
      _visiblePhotos = _allPhotos.where((photo) {
        final matchesSearch = _searchQuery.isEmpty ||
            photo.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            photo.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            photo.photographer.toLowerCase().contains(_searchQuery.toLowerCase());

        final matchesCategory =
            _categoryFilter == null || photo.category == _categoryFilter;

        bool matchesDate = true;
        if (_dateFilter != null) {
          final now = DateTime.now();
          switch (_dateFilter) {
            case 'today':
              matchesDate = photo.date.year == now.year &&
                  photo.date.month == now.month &&
                  photo.date.day == now.day;
              break;
            case 'week':
              final weekAgo = now.subtract(const Duration(days: 7));
              matchesDate = photo.date.isAfter(weekAgo) || photo.date.isAtSameMomentAs(weekAgo);
              break;
            case 'month':
              matchesDate = photo.date.year == now.year &&
                  photo.date.month == now.month;
              break;
            case 'year':
              matchesDate = photo.date.year == now.year;
              break;
          }
        }

        return matchesSearch && matchesCategory && matchesDate;
      }).toList();
    });
  }

  Map<String, int> _stats() {
    final total = _allPhotos.length;
    final now = DateTime.now();
    final thisMonth = _allPhotos
        .where((photo) =>
            photo.date.year == now.year && photo.date.month == now.month)
        .length;
    final events = _allPhotos
        .where((photo) => photo.category == 'Events')
        .length;
    final activities = _allPhotos
        .where((photo) => photo.category == 'Activities')
        .length;

    return {
      'total': total,
      'month': thisMonth,
      'events': events,
      'activities': activities,
    };
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _newDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() {
        _newDate = date;
      });
    }
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage();
    if (picked.isEmpty) return;
    
    final List<Uint8List> imageBytesList = [];
    for (var image in picked) {
      final length = await image.length();
      if (length > 20 * 1024 * 1024) {
        if (!mounted) return;
        _showNotification('Image "${image.name}" exceeds 20MB limit', isError: true);
        continue;
      }
      final bytes = await image.readAsBytes();
      imageBytesList.add(bytes);
    }
    
    if (!mounted) return;
    setState(() {
      _selectedImageBytes.addAll(imageBytesList);
    });
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImageBytes.removeAt(index);
    });
  }

  Future<void> _fetchGalleries() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final response = await ApiService().get('/management-admin/galleries/');
      
      if (response.success && response.data != null) {
        // Handle both paginated and non-paginated responses
        List<dynamic> galleriesJson;
        
        if (response.data is Map && response.data.containsKey('results')) {
          // Paginated response
          galleriesJson = response.data['results'] as List<dynamic>;
        } else if (response.data is List) {
          // Direct array response
          galleriesJson = response.data as List<dynamic>;
        } else {
          throw Exception('Unexpected response format');
        }
        
        final List<PhotoEntry> fetchedPhotos = [];
        
        for (var galleryJson in galleriesJson) {
          // Fetch images for this gallery
          List<Uint8List> imageBytes = [];
          if (galleryJson['images'] != null && galleryJson['images'] is List) {
            for (var imageData in galleryJson['images']) {
              try {
                // Get the image URL from the backend
                String imageUrl = imageData['image'];
                
                // If it's a relative URL, make it absolute
                if (!imageUrl.startsWith('http')) {
                  // Assuming backend is at localhost:8000
                  imageUrl = 'http://localhost:8000$imageUrl';
                }
                
                // Fetch the image bytes using http package
                final imageResponse = await http.get(Uri.parse(imageUrl));
                if (imageResponse.statusCode == 200) {
                  imageBytes.add(imageResponse.bodyBytes);
                }
              } catch (e) {
                print('Error loading image: $e');
                // Continue with other images even if one fails
              }
            }
          }
          
          // Parse the gallery data
          final photoEntry = PhotoEntry(
            id: galleryJson['id'] ?? 0,
            photoId: galleryJson['photo_id'] ?? '',
            title: galleryJson['title'] ?? '',
            category: galleryJson['category'] ?? 'Other',
            description: galleryJson['description'] ?? '',
            date: galleryJson['date'] != null 
                ? DateTime.parse(galleryJson['date']) 
                : DateTime.now(),
            photographer: galleryJson['photographer'] ?? '',
            location: galleryJson['location'] ?? '',
            emoji: galleryJson['emoji'] ?? '📷',
            isFavorite: galleryJson['is_favorite'] ?? false,
            images: imageBytes,
          );
          
          fetchedPhotos.add(photoEntry);
        }
        
        setState(() {
          _allPhotos.clear();
          _allPhotos.addAll(fetchedPhotos);
          _filterPhotos();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
        if (mounted) {
          _showNotification('Failed to load galleries: ${response.error ?? "Unknown error"}', isError: true);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _showNotification('Error loading galleries: $e', isError: true);
      }
    }
  }


  Future<void> _addPhoto() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedImageBytes.isEmpty) {
      _showNotification('Please select at least one photo', isError: true);
      return;
    }
    if (_isAddingPhoto) return;

    setState(() => _isAddingPhoto = true);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    String photoId = _photoIdController.text.trim();
    if (photoId.isEmpty) {
      final randomId = (timestamp % 10000) + 1000;
      photoId = 'PID-$timestamp-$randomId';
    }

    final galleryData = {
      'photo_id': photoId,
      'title': _titleController.text.trim().isEmpty ? 'Untitled' : _titleController.text.trim(),
      'category': _newCategory ?? 'Other',
      'description': _descriptionController.text.trim(),
      'date': _newDate?.toIso8601String().split('T')[0] ?? DateTime.now().toIso8601String().split('T')[0],
      'photographer': _photographerController.text.trim(),
      'location': _locationController.text.trim(),
      'emoji': '📷',
    };

    try {
      final response = await ApiService().post(
        '/management-admin/galleries/',
        body: galleryData,
      );

      if (!response.success) {
        final msg = response.error ?? 'Failed to create gallery';
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Failed'),
              content: Text(msg),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
        return;
      }

      final createdGallery = response.data;
      final galleryId = createdGallery['id'];

      if (_selectedImageBytes.isNotEmpty && mounted) {
        for (int i = 0; i < _selectedImageBytes.length; i++) {
          try {
            await ApiService().uploadFile(
              '/management-admin/galleries/$galleryId/upload-image/',
              fileBytes: _selectedImageBytes[i],
              fileName: 'image_${timestamp}_$i.jpg',
              fieldName: 'image',
              additionalFields: {
                'caption': i == 0 ? 'main image' : 'image ${i + 1}',
              },
            );
          } catch (_) {}
        }
      }

      if (!mounted) return;
      final images = List<Uint8List>.from(_selectedImageBytes);
      final photo = PhotoEntry(
        id: galleryId,
        photoId: photoId,
        title: _titleController.text.trim().isEmpty ? 'Untitled' : _titleController.text.trim(),
        category: _newCategory ?? 'Other',
        description: _descriptionController.text.trim(),
        date: _newDate ?? DateTime.now(),
        photographer: _photographerController.text.trim(),
        location: _locationController.text.trim(),
        emoji: '📷',
        images: images,
      );

      setState(() {
        _allPhotos.insert(0, photo);
        _filterPhotos();
      });

      _formKey.currentState!.reset();
      _photoIdController.clear();
      _titleController.clear();
      _descriptionController.clear();
      _photographerController.clear();
      _locationController.clear();
      setState(() {
        _newCategory = null;
        _newDate = null;
        _selectedImageBytes = [];
      });

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Success'),
          content: const Text('Photo added successfully!'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Error'),
            content: Text('Error adding photo: ${e.toString()}'),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingPhoto = false);
    }
  }

  void _toggleFavorite(PhotoEntry photo) {
    setState(() {
      photo.isFavorite = !photo.isFavorite;
    });
  }

  void _deletePhoto(PhotoEntry photo) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Photo'),
        content: Text('Are you sure you want to delete "${photo.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _performDeletePhoto(photo);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _performDeletePhoto(PhotoEntry photo) async {
    try {
      final response = await ApiService().delete(
        '/management-admin/galleries/${photo.id}/',
      );
      if (!mounted) return;
      if (response.success) {
        await _fetchGalleries();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo deleted successfully')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.error ?? 'Failed to delete photo'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting photo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showFullImage(BuildContext context, List<Uint8List> images, int initialIndex) {
    final pageController = PageController(initialPage: initialIndex);
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            PageView.builder(
              controller: pageController,
              itemCount: images.length,
              itemBuilder: (context, index) {
                return Center(
                  child: InteractiveViewer(
                    child: Image.memory(
                      images[index],
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 20,
              left: 20,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF667EEA)),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF555555),
          ),
        ),
      ],
    );
  }

  void _viewImages(PhotoEntry photo) {
    final formatter = DateFormat('MMM dd, yyyy');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (sbContext, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: 700,
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE0E0E0)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              photo.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${photo.images.length} image${photo.images.length > 1 ? 's' : ''}',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ApiService().userRole != 'financial')
                        ElevatedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            final picked = await picker.pickImage(source: ImageSource.gallery);
                            if (picked == null) return;
                            
                            // Check file size (Added from origin/sunny)
                            final length = await picked.length();
                            if (length > 20 * 1024 * 1024) { // 20 MB limit
                               if (!mounted) return;
                               _showNotification('Image exceeds 20MB limit', isError: true);
                               return;
                            }

                            final bytes = await picked.readAsBytes();
                            if (!mounted) return;
                            
                            // Upload to backend
                            try {
                              final timestamp = DateTime.now().millisecondsSinceEpoch;
                              final uploadResponse = await ApiService().uploadFile(
                                '/management-admin/galleries/${photo.id}/upload-image/',
                                fileBytes: bytes,
                                fileName: 'image_$timestamp.jpg',
                                fieldName: 'image',
                                additionalFields: {
                                  'caption': 'additional image',
                                }
                              );

                              if (uploadResponse.success) {
                                setState(() {
                                  photo.images.add(bytes);
                                });
                                setDialogState(() {});
                                _showNotification('Image uploaded successfully!');
                              } else {
                                _showNotification('Upload failed: ${uploadResponse.error}', isError: true);
                              }
                            } catch (e) {
                              _showNotification('Error uploading image: $e', isError: true);
                            }
                          },
                          icon: const Icon(Icons.upload, size: 18),
                          label: const Text('Upload Photo'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF667EEA),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE0E0E0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (photo.description.isNotEmpty) ...[
                          Text(
                            photo.description,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF333333),
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            _detailChip(Icons.calendar_today, formatter.format(photo.date)),
                            _detailChip(Icons.person_outline, photo.photographer),
                            _detailChip(Icons.location_on_outlined, photo.location),
                            _detailChip(Icons.category_outlined, photo.category),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (photo.images.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.image_outlined,
                          size: 64,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No images uploaded yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  _OneByOneImageBrowser(
                    photo: photo,
                    dialogContext: dialogContext,
                    onFullScreen: _showFullImage,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final stats = _stats();

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 1100;
        return Scaffold(
          key: _scaffoldKey,
          drawer: showSidebar
              ? null
              : Drawer(
                  child: SizedBox(
                    width: 280,
                    child: ManagementSidebar(gradient: gradient, activeRoute: '/gallery'),
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar) ManagementSidebar(gradient: gradient, activeRoute: '/gallery'),
              Expanded(
                child: Container(
                  color: const Color(0xFFF5F6FA),
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- TOP HEADER ---
                          GlassContainer(
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 30),
                            margin: const EdgeInsets.only(bottom: 30),
                            child: Builder(
                              builder: (context) {
                                final narrow = MediaQuery.sizeOf(context).width < 500;
                                return Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Photo Gallery',
                                            style: TextStyle(
                                              fontSize: narrow ? 20 : 28,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF333333),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (narrow) ...[
                                      SchoolProfileHeader(apiService: ApiService(), compact: true),
                                      const SizedBox(width: 8),
                                      _buildBackButtonCompact(),
                                      const SizedBox(width: 8),
                                      _buildLogoutButtonCompact(),
                                    ] else ...[
                                      _buildUserInfo(),
                                      const SizedBox(width: 20),
                                      _buildBackButton(),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ),
                          _StatsOverview(stats: stats),
                          const SizedBox(height: 24),
                          LayoutBuilder(
                            builder: (context, inner) {
                              final stacked = inner.maxWidth < 1100;
                              return Flex(
                                mainAxisSize: MainAxisSize.min,
                                direction:
                                    stacked ? Axis.vertical : Axis.horizontal,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: ApiService().userRole == 'financial' 
                                      ? const SizedBox.shrink() 
                                      : _AddPhotoSection(
                                          formKey: _formKey,
                                          photoIdController: _photoIdController,
                                          titleController: _titleController,
                                          descriptionController:
                                              _descriptionController,
                                          photographerController:
                                              _photographerController,
                                          locationController: _locationController,
                                          category: _newCategory,
                                          onCategoryChanged: (value) =>
                                              setState(() => _newCategory = value),
                                          date: _newDate,
                                          onPickDate: _pickDate,
                                          selectedImageBytes: _selectedImageBytes,
                                          onPickPhoto: _pickPhoto,
                                          onRemoveImage: _removeImage,
                                          onSubmit: _addPhoto,
                                          isSubmitting: _isAddingPhoto,
                                        ),
                                  ),
                                  SizedBox(
                                    width: stacked ? 0 : 24,
                                    height: stacked ? 24 : 0,
                                  ),
                                  Flexible(
                                    fit: FlexFit.loose,
                                    child: _SearchFilterSection(
                                      searchQuery: _searchQuery,
                                      onSearchChanged: (value) {
                                        setState(() {
                                          _searchQuery = value;
                                        });
                                        _filterPhotos();
                                      },
                                      categoryFilter: _categoryFilter,
                                      onCategoryChanged: (value) {
                                        setState(() {
                                          _categoryFilter = value;
                                        });
                                        _filterPhotos();
                                      },
                                      dateFilter: _dateFilter,
                                      onDateChanged: (value) {
                                        setState(() {
                                          _dateFilter = value;
                                        });
                                        _filterPhotos();
                                      },
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                          if (_isLoading)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: Column(
                                  children: [
                                    CircularProgressIndicator(),
                                    SizedBox(height: 16),
                                    Text(
                                      'Loading galleries...',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            _GalleryGrid(
                              photos: _visiblePhotos,
                              onToggleFavorite: _toggleFavorite,
                              onDelete: _deletePhoto,
                              onViewImages: (photo) => _viewImages(photo),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}



class _StatsOverview extends StatelessWidget {
  final Map<String, int> stats;

  const _StatsOverview({required this.stats});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w < 400 ? 1 : w < 600 ? 2 : w < 900 ? 3 : 4;
        final childAspectRatio = w < 400 ? 2.2 : w < 600 ? 1.5 : 1.35;
        return GridView.count(
          shrinkWrap: true,
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: childAspectRatio,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _StatCard(
              icon: '🖼️',
              label: 'Total Albums',
              value: '${stats['total'] ?? 0}',
              color: const Color(0xFF667EEA),
            ),
            _StatCard(
              icon: '📅',
              label: 'This Month',
              value: '${stats['month'] ?? 0}',
              color: Colors.green,
            ),
            _StatCard(
              icon: '🎭',
              label: 'Events',
              value: '${stats['events'] ?? 0}',
              color: Colors.orange,
            ),
            _StatCard(
              icon: '⚽',
              label: 'Activities',
              value: '${stats['activities'] ?? 0}',
              color: Colors.blue,
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(10.0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(icon, style: TextStyle(fontSize: 32, color: color)),
              if (value.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF666666),
                  fontSize: 11,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddPhotoSection extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController photoIdController;
  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final TextEditingController photographerController;
  final TextEditingController locationController;
  final String? category;
  final ValueChanged<String?> onCategoryChanged;
  final DateTime? date;
  final Future<void> Function() onPickDate;
  final List<Uint8List> selectedImageBytes;
  final Future<void> Function() onPickPhoto;
  final ValueChanged<int> onRemoveImage;
  final VoidCallback onSubmit;
  final bool isSubmitting;

  const _AddPhotoSection({
    required this.formKey,
    required this.photoIdController,
    required this.titleController,
    required this.descriptionController,
    required this.photographerController,
    required this.locationController,
    required this.category,
    required this.onCategoryChanged,
    required this.date,
    required this.onPickDate,
    required this.selectedImageBytes,
    required this.onPickPhoto,
    required this.onRemoveImage,
    required this.onSubmit,
    this.isSubmitting = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE0E0E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              children: [
                Text('➕', style: TextStyle(fontSize: 20)),
                SizedBox(width: 10),
                Text(
                  'Add New Photo',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Center(
              child: GestureDetector(
                onTap: onPickPhoto,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFE0E0E0),
                      style: BorderStyle.solid,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: selectedImageBytes.isNotEmpty
                      ? Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (int i = 0; i < selectedImageBytes.length; i++)
                              Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      selectedImageBytes[i],
                                      width: 100,
                                      height: 100,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                      child: GestureDetector(
                                        onTap: () => onRemoveImage(i),
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        )
                      : Column(
                          children: [
                            const Text(
                              '📷',
                              style: TextStyle(fontSize: 40),
                            ),
                            const SizedBox(height: 10),
                            const Text('Click to upload photos *', style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 5),
                            Text(
                              'Select multiple images (JPG, PNG, GIF)',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  _buildTextField("Photo ID", photoIdController, isRequired: false, helperText: "Leave empty to auto-generate", textCapitalization: TextCapitalization.characters, inputFormatters: [UpperCaseTextFormatter()]),
                  const SizedBox(height: 15),
                  _buildTextField("Photo Title", titleController, minLength: 3, maxLength: 100, requireFirstLetterCapital: true, textCapitalization: TextCapitalization.words, inputFormatters: [CapitalizeWordsInputFormatter()]),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: InputDecoration(
                            labelText: 'Category *',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                                value: 'Events', child: Text('School Events')),
                            DropdownMenuItem(
                                value: 'Activities',
                                child: Text('Extra Curricular')),
                            DropdownMenuItem(value: 'Sports', child: Text('Sports')),
                            DropdownMenuItem(
                                value: 'Academic', child: Text('Academic')),
                            DropdownMenuItem(
                                value: 'Cultural', child: Text('Cultural')),
                            DropdownMenuItem(
                                value: 'Awards',
                                child: Text('Awards & Recognition')),
                            DropdownMenuItem(value: 'Other', child: Text('Other')),
                          ],
                          onChanged: onCategoryChanged,
                          validator: (value) =>
                              value == null ? 'Please select category' : null,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: FormField<DateTime>(
                          key: ValueKey(date),
                          initialValue: date,
                          validator: (value) => value == null ? 'Required' : null,
                          builder: (state) => InkWell(
                            onTap: () async {
                              await onPickDate();
                              // Since onPickDate updates the parent state, we need to trigger the field change
                              // However, since the parent rebuilds with new date prop, this might be tricky.
                              // Actually, the parent rebuilds the entire widget. 
                              // But FormField keeps its own state unless key changes or logic handles it.
                              // Better to just let parent rebuild update initialValue? No, FormField ignores initialValue after first build.
                            },
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Date Taken *',
                                errorText: state.errorText,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                suffixIcon: const Icon(Icons.calendar_today),
                              ),
                              child: Text(
                                date == null
                                    ? 'Select date'
                                    : DateFormat('yyyy-MM-dd').format(date!),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  _buildTextField("Description", descriptionController, maxLines: 3, isRequired: false, hint: "Describe the photo, event, or memory...", minLength: 10, maxLength: 500, requireFirstLetterCapital: true, textCapitalization: TextCapitalization.sentences, inputFormatters: [CapitalizeFirstLetterFormatter()]),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField("Photographer", photographerController, isRequired: false, hint: "Who took the photo?", minLength: 3, maxLength: 50, requireFirstLetterCapital: true, textCapitalization: TextCapitalization.words, inputFormatters: [CapitalizeWordsInputFormatter()]),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildTextField("Location", locationController, isRequired: false, hint: "Where was it taken?", minLength: 3, maxLength: 100, requireFirstLetterCapital: true, textCapitalization: TextCapitalization.words, inputFormatters: [CapitalizeWordsInputFormatter()]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : onSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF667EEA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: isSubmitting
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Add Photo'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    bool isRequired = true,
    String? hint,
    String? helperText,
    bool isReadOnly = false,
    int? minLength,
    int? maxLength,
    bool requireFirstLetterCapital = false,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isRequired ? '$label *' : label, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF333333))),
        const SizedBox(height: 5),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          readOnly: isReadOnly,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          validator: (val) {
             if (isRequired && (val == null || val.trim().isEmpty)) {
               return "Required";
             }
             if (val != null && val.isNotEmpty) {
               if (minLength != null && val.trim().length < minLength) {
                 return "At least $minLength characters";
               }
               if (maxLength != null && val.trim().length > maxLength) {
                 return "Max $maxLength characters";
               }
               if (requireFirstLetterCapital) {
                 final fc = validateFirstLetterCapital(val);
                 if (fc != null) return fc;
               }
             }
             return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            helperText: helperText,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 2)),
            contentPadding: const EdgeInsets.all(12),
            fillColor: isReadOnly ? Colors.grey[100] : Colors.white,
            filled: true,
          ),
        ),
      ],
    );
  }
}

class _SearchFilterSection extends StatelessWidget {
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final String? categoryFilter;
  final ValueChanged<String?> onCategoryChanged;
  final String? dateFilter;
  final ValueChanged<String?> onDateChanged;

  const _SearchFilterSection({
    required this.searchQuery,
    required this.onSearchChanged,
    required this.categoryFilter,
    required this.onCategoryChanged,
    required this.dateFilter,
    required this.onDateChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE0E0E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            children: [
              Text('🔍', style: TextStyle(fontSize: 20)),
              SizedBox(width: 10),
              Text(
                'Search & Filter',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: TextEditingController(text: searchQuery)
              ..selection = TextSelection.collapsed(offset: searchQuery.length),
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search photos...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: categoryFilter,
                  decoration: InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Categories')),
                    DropdownMenuItem(value: 'Events', child: Text('Events')),
                    DropdownMenuItem(value: 'Activities', child: Text('Activities')),
                    DropdownMenuItem(value: 'Sports', child: Text('Sports')),
                    DropdownMenuItem(value: 'Academic', child: Text('Academic')),
                    DropdownMenuItem(value: 'Cultural', child: Text('Cultural')),
                    DropdownMenuItem(value: 'Awards', child: Text('Awards')),
                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  onChanged: onCategoryChanged,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: dateFilter,
                  decoration: InputDecoration(
                    labelText: 'Date',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Dates')),
                    DropdownMenuItem(value: 'today', child: Text('Today')),
                    DropdownMenuItem(value: 'week', child: Text('This Week')),
                    DropdownMenuItem(value: 'month', child: Text('This Month')),
                    DropdownMenuItem(value: 'year', child: Text('This Year')),
                  ],
                  onChanged: onDateChanged,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GalleryGrid extends StatelessWidget {
  final List<PhotoEntry> photos;
  final ValueChanged<PhotoEntry> onToggleFavorite;
  final ValueChanged<PhotoEntry> onDelete;
  final ValueChanged<PhotoEntry> onViewImages;

  const _GalleryGrid({
    required this.photos,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onViewImages,
  });

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: const Center(
          child: Column(
            children: [
              Text(
                'No photos found',
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              SizedBox(height: 10),
              Text(
                'Add some photos to get started!',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1000
            ? 4
            : constraints.maxWidth > 700
                ? 3
                : constraints.maxWidth > 500
                    ? 2
                    : 1;
        final spacing = 20.0;
        final cardWidth = (constraints.maxWidth - spacing * (crossAxisCount - 1)) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (int i = 0; i < photos.length; i++)
              SizedBox(
                width: cardWidth,
                child: _PhotoCard(
                  photo: photos[i],
                  onToggleFavorite: () => onToggleFavorite(photos[i]),
                  onDelete: () => onDelete(photos[i]),
                  onViewImages: () => onViewImages(photos[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PhotoCard extends StatelessWidget {
  final PhotoEntry photo;
  final VoidCallback onToggleFavorite;
  final VoidCallback onDelete;
  final VoidCallback onViewImages;

  const _PhotoCard({
    required this.photo,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onViewImages,
  });

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('MMM dd, yyyy');
    return GestureDetector(
      onDoubleTap: onViewImages,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E0E0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 180,
              decoration: BoxDecoration(
                gradient: photo.images.isEmpty
                    ? const LinearGradient(
                        colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                      )
                    : null,
                color: photo.images.isEmpty ? null : Colors.black,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Stack(
                children: [
                  if (photo.images.isNotEmpty)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      child: Image.memory(
                        photo.images.first,
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Center(
                      child: Text(
                        photo.emoji,
                        style: const TextStyle(fontSize: 64),
                      ),
                    ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      photo.category,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: IconButton(
                    icon: Icon(
                      photo.isFavorite
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: photo.isFavorite ? Colors.red : Colors.white,
                    ),
                    onPressed: onToggleFavorite,
                  ),
                ),
                if (ApiService().userRole != 'financial')
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.white),
                      onPressed: onDelete,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  photo.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  photo.description,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                    height: 1.4,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '📅 ${formatter.format(photo.date)}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        photo.category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '📸 ${photo.photographer}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '📍 ${photo.location}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onViewImages,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('View'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF667EEA),
                      side: const BorderSide(color: Color(0xFF667EEA)),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _OneByOneImageBrowser extends StatefulWidget {
  final PhotoEntry photo;
  final BuildContext dialogContext;
  final void Function(BuildContext context, List<Uint8List> images, int index) onFullScreen;

  const _OneByOneImageBrowser({
    required this.photo,
    required this.dialogContext,
    required this.onFullScreen,
  });

  @override
  State<_OneByOneImageBrowser> createState() => _OneByOneImageBrowserState();
}

class _OneByOneImageBrowserState extends State<_OneByOneImageBrowser> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.photo.images;
    final hasPrev = _currentIndex > 0;
    final hasNext = _currentIndex < images.length - 1;
    final maxHeight = MediaQuery.of(context).size.height * 0.5;
    return SizedBox(
      height: maxHeight,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF667EEA)),
                  onPressed: hasPrev
                      ? () => setState(() => _currentIndex--)
                      : null,
                ),
                const SizedBox(width: 16),
                Text(
                  'Image ${_currentIndex + 1} of ${images.length}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_ios, color: Color(0xFF667EEA)),
                  onPressed: hasNext
                      ? () => setState(() => _currentIndex++)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GestureDetector(
                onDoubleTap: () => widget.onFullScreen(
                  widget.dialogContext,
                  images,
                  _currentIndex,
                ),
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      images[_currentIndex],
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Glass Container Widget
class GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool drawRightBorder;
  final double borderRadius;

  const GlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.drawRightBorder = false,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final radius = drawRightBorder
        ? BorderRadius.zero
        : BorderRadius.circular(borderRadius);

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: radius,
              border: Border(
                right: drawRightBorder
                    ? BorderSide(color: Colors.white.withValues(alpha: 0.2))
                    : BorderSide.none,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 24,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
