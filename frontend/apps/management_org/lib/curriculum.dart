import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';
import 'widgets/glass_container.dart';
import 'package:main_login/main.dart' as main_login;
import 'dashboard.dart';
import 'fees.dart';
import 'curriculum_detail.dart';
import 'models/curriculum_model.dart';
import 'main.dart' as app;

class CurriculumManagementPage extends StatefulWidget {
  const CurriculumManagementPage({super.key});

  @override
  State<CurriculumManagementPage> createState() => _CurriculumManagementPageState();
}

class _CurriculumManagementPageState extends State<CurriculumManagementPage> {
  // Data variables
  List<Curriculum> _allCurriculum = [];
  List<Curriculum> _filteredCurriculum = [];
  String _searchQuery = '';
  String _selectedFilter = 'All'; // Daily, Weekly, Monthly, All
  bool _isLoading = true;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _fetchCurriculum();
  }

  Future<void> _fetchCurriculum() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiService.get(Endpoints.curriculum);
      
      if (mounted) {
        if (response.success && response.data != null) {
          List<dynamic> listData = [];
          
          // Handle pagination (if response is Map with 'results') or direct List
          if (response.data is Map && response.data.containsKey('results')) {
            listData = response.data['results'] as List? ?? [];
          } else if (response.data is List) {
            listData = response.data as List;
          }
          
          setState(() {
            _allCurriculum = listData.map((json) => Curriculum.fromJson(json)).toList();
            _filterCurriculum(_searchQuery); // Re-apply filter
            _isLoading = false;
          });
        } else {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load curriculum: ${response.error ?? "Unknown error"}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading curriculum: $e')),
        );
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
        
        // Use uploadFile from ApiService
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
            _fetchCurriculum(); // Refresh the list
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

  Future<void> _deleteCurriculum(Curriculum item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Curriculum Log'),
        content: Text('Are you sure you want to delete the log for "${item.subject}"?'),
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
        final url = '${Endpoints.curriculum}${item.id}/';
        final response = await _apiService.delete(url);
        if (mounted) {
          if (response.success) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Curriculum deleted successfully')),
            );
            _fetchCurriculum();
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

  DateTime _selectedDate = DateTime.now();

  // Helper to format the date range
  String get _dateRangeDisplay {
    if (_selectedFilter == 'Daily') {
      return DateFormat('EEEE, MMMM d, yyyy').format(_selectedDate);
    } else if (_selectedFilter == 'Weekly') {
      DateTime firstDay = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
      DateTime lastDay = firstDay.add(const Duration(days: 6));
      return "${DateFormat('MMM d').format(firstDay)} - ${DateFormat('MMM d, yyyy').format(lastDay)}";
    } else if (_selectedFilter == 'Monthly') {
      return DateFormat('MMMM yyyy').format(_selectedDate);
    }
    return 'All Records';
  }

  void _navigateDate(int direction) {
    setState(() {
      if (_selectedFilter == 'Daily') {
        _selectedDate = _selectedDate.add(Duration(days: direction));
      } else if (_selectedFilter == 'Weekly') {
        _selectedDate = _selectedDate.add(Duration(days: direction * 7));
      } else if (_selectedFilter == 'Monthly') {
         // Add months safely
         _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + direction, _selectedDate.day);
      }
      _filterCurriculum(_searchQuery);
    });
  }


  List<Curriculum> _getEventsForDay(DateTime day) {
    return _allCurriculum.where((item) {
      if (item.date == null) return false;
      return isSameDay(item.date, day);
    }).toList();
  }

  void _filterCurriculum(String query) {
    setState(() {
      _searchQuery = query;
      DateTime targetDate = _selectedDate;
      
      _filteredCurriculum = _allCurriculum.where((item) {
        // 1. Apply Search Filter
        bool matchesSearch = query.isEmpty || 
            item.subject.toLowerCase().contains(query.toLowerCase()) ||
            item.classSection.toLowerCase().contains(query.toLowerCase()) ||
            item.topicCovered.toLowerCase().contains(query.toLowerCase());
        
        if (!matchesSearch) return false;

        // 2. Apply Temporal Filter
        if (_selectedFilter == 'All') return true;
        
        if (item.date == null) return false;
        DateTime itemDate = item.date!;

        if (_selectedFilter == 'Daily') {
          return isSameDay(itemDate, targetDate);
        } else if (_selectedFilter == 'Weekly') {
          DateTime firstDayOfWeek = targetDate.subtract(Duration(days: targetDate.weekday - 1));
          firstDayOfWeek = DateTime(firstDayOfWeek.year, firstDayOfWeek.month, firstDayOfWeek.day);
          DateTime lastDayOfWeek = firstDayOfWeek.add(const Duration(days: 6, hours: 23, minutes: 59));
          
          return itemDate.isAfter(firstDayOfWeek.subtract(const Duration(seconds: 1))) && 
                 itemDate.isBefore(lastDayOfWeek.add(const Duration(seconds: 1)));
        } else if (_selectedFilter == 'Monthly') {
           // For Monthly view:
           // We show the Calendar.
           // The LIST below checks: does the user want to see ALL logs for the month or just the selected day?
           // Convention: Calendar click -> Selects Day -> List shows logs for THAT day.
           // Date Navigator (Monthly mode) -> Changes Focused Month -> Selected Day usually stays same or resets?
           // Let's assume List shows items for `targetDate` (which is _selectedDate).
           return isSameDay(itemDate, targetDate);
        }
        
        return true;
      }).toList();
    });
  }

  Widget _buildCalendarView() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TableCalendar(
        firstDay: DateTime.utc(2020, 1, 1),
        lastDay: DateTime.utc(2030, 12, 31),
        focusedDay: _selectedDate,
        calendarFormat: CalendarFormat.month,
        selectedDayPredicate: (day) => isSameDay(_selectedDate, day),
        onDaySelected: (selectedDay, focusedDay) {
          setState(() {
            _selectedDate = selectedDay;
            _filterCurriculum(_searchQuery);
          });
        },
        onPageChanged: (focusedDay) {
           // If user swipes calendar, update selected date to keep them in sync or just focused?
           // Usually just keep focused. But our navigator relies on _selectedDate.
           setState(() {
             _selectedDate = focusedDay; 
             _filterCurriculum(_searchQuery);
           });
        },
        eventLoader: _getEventsForDay,
        headerStyle: const HeaderStyle(
          formatButtonVisible: false,
          titleCentered: true,
          titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        calendarStyle: const CalendarStyle(
          selectedDecoration: BoxDecoration(
            color: Color(0xFF667EEA),
            shape: BoxShape.circle,
          ),
          todayDecoration: BoxDecoration(
            color: Color(0x80667EEA),
            shape: BoxShape.circle,
          ),
          markerDecoration: BoxDecoration(
             color: Color(0xFF667EEA),
             shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildDateNavigator() {
    if (_selectedFilter == 'All') return const SizedBox.shrink();
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _navigateDate(-1),
          tooltip: "Previous",
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
             color: Colors.white,
             borderRadius: BorderRadius.circular(8),
             border: Border.all(color: Colors.grey.shade300),
          ),
          child: Text(
            _dateRangeDisplay,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => _navigateDate(1),
           tooltip: "Next",
        ),
      ],
    );
  }

  Widget _buildFilterToggles() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[200], // Background for the pill shape
        borderRadius: BorderRadius.circular(20), // More rounded pill shape
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ['All', 'Daily', 'Weekly', 'Monthly'].map((filter) {
          bool isSelected = _selectedFilter == filter;
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedFilter = filter;
                if (filter == 'Daily' || filter == 'Weekly' || filter == 'Monthly') {
                  _selectedDate = DateTime.now(); // Reset to today when switching modes
                }
                _filterCurriculum(_searchQuery);
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: isSelected
                    ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4, spreadRadius: 1)]
                    : null,
              ),
              child: Text(
                filter,
                style: TextStyle(
                  color: isSelected ? Colors.black87 : Colors.grey[600],
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /* // Removed as we use GlassContainer now
  Widget _buildHeader(BuildContext context) { ... }
  */
  
  // Refactored Header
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

  Widget _buildSidebar() {
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return SizedBox(
      width: 280,
      child: ManagementSidebar(gradient: gradient, activeRoute: '/curriculum'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Sidebar (using LayoutBuilder to hide on small screens if needed, but for now hardcoded desktop style as per standard)
           _buildSidebar(),
          
          Expanded(
            child: Container(
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    children: [
                      // Header with GlassContainer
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
                                        Row(
                                          children: [
                                            const Text('📚', style: TextStyle(fontSize: 32)),
                                            const SizedBox(width: 15),
                                            Expanded(
                                              child: Text(
                                                'Curriculum',
                                                style: TextStyle(
                                                  fontSize: narrow ? 20 : 28,
                                                  fontWeight: FontWeight.w600,
                                                  color: const Color(0xFF333333),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1,
                                              ),
                                            ),
                                          ],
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

                      // Search and Filters
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Row(
                          children: [
                            // Disable search for financial users (view-only)
                            Expanded(
                              flex: 2,
                              child: IgnorePointer(
                                ignoring: _apiService.userRole == 'financial',
                                child: Opacity(
                                  opacity: _apiService.userRole == 'financial' ? 0.5 : 1.0,
                                  child: _buildSearchAndFilters(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 15),
                            _buildDateNavigator(),
                            const SizedBox(width: 15),
                            _buildFilterToggles(),
                            const SizedBox(width: 15),
                            // Action Buttons Grouped - Disabled for financial users
                            IgnorePointer(
                              ignoring: _apiService.userRole == 'financial',
                              child: Opacity(
                                opacity: _apiService.userRole == 'financial' ? 0.5 : 1.0,
                                child: Container(
                                   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                   decoration: BoxDecoration(
                                     color: Colors.white,
                                     borderRadius: BorderRadius.circular(12),
                                     boxShadow: [
                                       BoxShadow(
                                         color: Colors.black.withOpacity(0.05),
                                         blurRadius: 10,
                                         offset: const Offset(0, 4),
                                       ),
                                     ],
                                   ),
                                   child: Row(
                                     children: [
                                       IconButton(
                                         onPressed: _downloadTemplate,
                                         icon: const Icon(Icons.file_download, color: Color(0xFF667EEA)),
                                         tooltip: "Template",
                                       ),
                                       IconButton(
                                         onPressed: _importExcel,
                                         icon: const Icon(Icons.file_upload, color: Color(0xFF764BA2)),
                                         tooltip: "Import",
                                       ),
                                     ],
                                   ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 15),
                            IgnorePointer(
                              ignoring: _apiService.userRole == 'financial',
                              child: Opacity(
                                opacity: _apiService.userRole == 'financial' ? 0.5 : 1.0,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (context) => CurriculumDetailPage()),
                                    ).then((_) => _fetchCurriculum());
                                  },
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text("Add Entry"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF667EEA),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    elevation: 4,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (_selectedFilter == 'Monthly')
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                          child: _buildCalendarView(),
                        ),

                      const SizedBox(height: 20),
                      
                      // Curriculum List
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: _buildCurriculumList(),
                      ),
                      
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildSearchAndFilters() {
    return Container(
       decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha:0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      child: TextField(
        decoration: InputDecoration(
          hintText: 'Search curriculum...',
          prefixIcon: const Icon(Icons.search, color: Colors.grey),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
        onChanged: _filterCurriculum,
      ),
    );
  }

  Widget _buildCurriculumList() {
    if (_isLoading) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(40.0),
        child: CircularProgressIndicator(),
      ));
    }
    
    if (_filteredCurriculum.isEmpty) {
       return Center(
        child: Padding(
          padding: const EdgeInsets.all(40.0),
          child: Column(
            children: [
              Icon(Icons.book_outlined, size: 64, color: Colors.grey[300]),
              const SizedBox(height: 16),
              Text('No curriculum found', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
            ],
          ),
        ),
      );
    }
    
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredCurriculum.length,
      itemBuilder: (context, index) {
        final item = _filteredCurriculum[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
          color: Colors.white,
          child: IgnorePointer(
            ignoring: _apiService.userRole == 'financial',
            child: Opacity(
              opacity: _apiService.userRole == 'financial' ? 0.7 : 1.0,
              child: InkWell( // Make the card clickable (disabled for financial users)
                onTap: () {
                   Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => CurriculumDetailPage(curriculum: item)),
                  ).then((_) => _fetchCurriculum());
                },
                borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF667EEA).withValues(alpha:0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.book, color: Color(0xFF667EEA), size: 28),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.subject, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (item.date != null)
                              _buildInfoBadge(DateFormat('dd-MMM-yyyy').format(item.date!), Colors.blue),
                            const SizedBox(width: 8),
                            _buildInfoBadge(item.classSection, Colors.purple),
                            const SizedBox(width: 8),
                            _buildInfoBadge(item.topicCovered, Colors.orange),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Actions - Disabled for financial users
                  IgnorePointer(
                    ignoring: _apiService.userRole == 'financial',
                    child: Opacity(
                      opacity: _apiService.userRole == 'financial' ? 0.3 : 1.0,
                      child: IconButton(
                        icon: const Icon(Icons.edit_outlined, color: Colors.blue),
                        tooltip: 'Edit',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => CurriculumDetailPage(curriculum: item)),
                          ).then((_) => _fetchCurriculum());
                        },
                      ),
                    ),
                  ),
                  IgnorePointer(
                    ignoring: _apiService.userRole == 'financial',
                    child: Opacity(
                      opacity: _apiService.userRole == 'financial' ? 0.3 : 1.0,
                      child: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        tooltip: 'Delete',
                        onPressed: () => _deleteCurriculum(item),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
            ),
              ),
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildInfoBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        text, 
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}


