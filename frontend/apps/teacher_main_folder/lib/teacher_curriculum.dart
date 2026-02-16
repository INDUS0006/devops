import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'dart:convert';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:management_org/models/curriculum_model.dart'; // Reusing the model from management_org or moving it to core if needed
import 'teacher-curriculum_detail.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

class TeacherCurriculumPage extends StatefulWidget {
  const TeacherCurriculumPage({super.key});

  @override
  State<TeacherCurriculumPage> createState() => _TeacherCurriculumPageState();
}

class _TeacherCurriculumPageState extends State<TeacherCurriculumPage> {
  List<Curriculum> _curriculums = [];
  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  String _selectedFilter = 'All'; // Daily, Weekly, Monthly, All
  final TextEditingController _searchController = TextEditingController();
  final ApiService _apiService = ApiService();

  // Class filtering
  String? _selectedClass;
  String? _selectedSection;
  final List<String> _classes = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
    'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
    'Class 11', 'Class 12'
  ];
  final List<String> _sections = ['A', 'B', 'C', 'D'];

  @override
  void initState() {
    super.initState();
    _fetchCurriculums();
  }

  Future<void> _fetchCurriculums() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Assuming endpoint is same but filtered for teacher or different endpoint
      // Using Endpoints.curriculum for now, might need adjustment specific to teacher
      String endpoint = Endpoints.curriculum;
      
      // Build filters
      List<String> queryParams = [];
      // Filters removed


      final response = await _apiService.get(endpoint);

      if (response.success) {
        // response.data is dynamic/decoded
        List<dynamic> listData = [];
        final dynamic data = response.data;
        
        if (data is Map && data.containsKey('results')) {
          listData = data['results'] as List? ?? [];
        } else if (data is List) {
          listData = data;
        }

        setState(() {
          _curriculums = listData.map((json) => Curriculum.fromJson(json)).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Failed to load curriculums: ${response.error}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error: $e';
          _isLoading = false;
        });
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
            _fetchCurriculums();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Import failed: ${response.error}'),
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
          SnackBar(content: Text('Error: $e')),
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
          SnackBar(content: Text('Error: $e')),
        );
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
         _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + direction, _selectedDate.day);
      }
    });
  }

  List<Curriculum> _getEventsForDay(DateTime day) {
    return _curriculums.where((c) {
      if (c.date == null) return false;
      return isSameDay(c.date, day);
    }).toList();
  }

  List<Curriculum> get _filteredCurriculums {
    DateTime targetDate = _selectedDate;
    
    return _curriculums.where((c) {
      // 1. Search Filter Removed
      
      // 2. Apply Temporal Filter
      if (_selectedFilter == 'All') return true;
      
      if (c.date == null) return false;
      DateTime itemDate = c.date!;

      if (_selectedFilter == 'Daily') {
        return isSameDay(itemDate, targetDate);
      } else if (_selectedFilter == 'Weekly') {
        DateTime firstDayOfWeek = targetDate.subtract(Duration(days: targetDate.weekday - 1));
        firstDayOfWeek = DateTime(firstDayOfWeek.year, firstDayOfWeek.month, firstDayOfWeek.day);
        DateTime lastDayOfWeek = firstDayOfWeek.add(const Duration(days: 6, hours: 23, minutes: 59));
        return itemDate.isAfter(firstDayOfWeek.subtract(const Duration(seconds: 1))) && 
               itemDate.isBefore(lastDayOfWeek.add(const Duration(seconds: 1)));
      } else if (_selectedFilter == 'Monthly') {
         return isSameDay(itemDate, targetDate);
      }
      
      return true;
    }).toList();
  }

  Widget _buildCalendarView() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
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
          });
        },
        onPageChanged: (focusedDay) {
           setState(() {
             _selectedDate = focusedDay; 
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
        children: ['Daily', 'Weekly', 'Monthly', 'All'].map((filter) {
          bool isSelected = _selectedFilter == filter;
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedFilter = filter;
                if(filter == 'Daily' || filter == 'Weekly' || filter == 'Monthly') {
                    _selectedDate = DateTime.now(); // Reset to today
                }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Curriculum Management'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF667eea), Color(0xFF764ba2)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // _buildClassFilter(), // Removed as per request
            _buildSearchBar(),
          if (_selectedFilter == 'Monthly')
            _buildCalendarView(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildErrorWidget()
                    : _selectedFilter == 'Weekly'
                        ? _buildWeeklyGridView()
                        : _buildCurriculumList(),
          ),
        ],
        ),
      ),
      // floatingActionButton removed as per request

    );
  }

  Widget _buildClassFilter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _selectedClass,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                hintText: 'Select Class',
                prefixIcon: const Icon(Icons.class_, size: 20, color: Colors.blueGrey),
              ),
              items: _classes.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 14)))).toList(),
              onChanged: (v) {
                setState(() => _selectedClass = v);
                _fetchCurriculums();
              },
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: DropdownButtonFormField<String>(
              value: _selectedSection,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                hintText: 'Section',
              ),
              items: _sections.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 14)))).toList(),
              onChanged: (v) {
                setState(() => _selectedSection = v);
                if (_selectedClass != null) _fetchCurriculums();
              },
            ),
          ),
          if (_selectedClass != null)
             Padding(
               padding: const EdgeInsets.only(left: 8.0),
               child: IconButton(
                 icon: const Icon(Icons.clear, color: Colors.grey),
                 onPressed: () {
                   setState(() {
                     _selectedClass = null;
                     _selectedSection = null;
                   });
                   _fetchCurriculums();
                 },
               ),
             ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Wrap(
        spacing: 16,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Search Box removed as per request
          
          _buildDateNavigator(),
          _buildFilterToggles(),
          
          // Action Icons
          Container(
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
               mainAxisSize: MainAxisSize.min,
               children: [
                 IconButton(
                   icon: const Icon(Icons.file_download, color: Color(0xFF667eea)),
                   tooltip: 'Download Template',
                   onPressed: _downloadTemplate,
                 ),
                 IconButton(
                   icon: const Icon(Icons.file_upload, color: Color(0xFF764ba2)),
                   tooltip: 'Import Excel',
                   onPressed: _importExcel,
                 ),
                 IconButton(
                   icon: const Icon(Icons.refresh, color: Colors.blueGrey),
                   onPressed: _fetchCurriculums,
                 ),
               ],
             ),
          ),
          
          // Add Entry Button removed as per request

        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 16),
          Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _fetchCurriculums,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildCurriculumList() {
    if (_filteredCurriculums.isEmpty) {
      return const Center(
        child: Text('No curriculum logs found'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _filteredCurriculums.length,
      itemBuilder: (context, index) {
        final curriculum = _filteredCurriculums[index];
        return _buildCurriculumCard(curriculum);
      },
    );
  }

  Widget _buildWeeklyGridView() {
    // Generate dates for Monday to Saturday of the selected week
    DateTime firstDayOfWeek = _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
    firstDayOfWeek = DateTime(firstDayOfWeek.year, firstDayOfWeek.month, firstDayOfWeek.day);
    
    final weekDays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    
    return Column(
      children: [
        // Table Header
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          color: Colors.white,
          child: Row(
            children: List.generate(weekDays.length, (index) {
              DateTime date = firstDayOfWeek.add(Duration(days: index));
              return Expanded(
                child: Center(
                  child: Text(
                    "${weekDays[index]}\n${DateFormat('MMM d').format(date)}",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(weekDays.length, (index) {
                DateTime currentDay = firstDayOfWeek.add(Duration(days: index));
                List<Curriculum> dayLogs = _curriculums.where((c) {
                   if (c.date == null) return false;
                   return isSameDay(c.date, currentDay);
                }).toList();

                return Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        right: index < weekDays.length - 1 
                            ? BorderSide(color: Colors.grey[200]!) 
                            : BorderSide.none,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                    constraints: const BoxConstraints(minHeight: 500),
                    child: Column(
                      children: dayLogs.isEmpty 
                        ? []
                        : dayLogs.map((c) => _buildCompactCurriculumCard(c)).toList(),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactCurriculumCard(Curriculum curriculum) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F4FF), // Light blue background
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC0D1FF)), // Light blue border
      ),
      child: InkWell(
        onTap: () => _navigateToDetail(curriculum, viewOnly: true),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                curriculum.subject,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF4C75FF), // Vibrant blue
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Class ${curriculum.classSection}',
                style: TextStyle(
                  fontSize: 12, 
                  fontWeight: FontWeight.w500,
                  color: Colors.blueGrey[700],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Room ${(curriculum.remarks?.isNotEmpty ?? false) ? curriculum.remarks!.split('\n').first : "N/A"}', // Fallback display logic
                style: TextStyle(fontSize: 11, color: Colors.blueGrey[400]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurriculumCard(Curriculum curriculum) {
    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _navigateToDetail(curriculum, viewOnly: true),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      curriculum.subject,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF667eea),
                      ),
                    ),
                  ),
                  Text(
                    curriculum.date != null
                        ? DateFormat('MMM dd, yyyy').format(curriculum.date!)
                        : 'No Date',
                    style: TextStyle(color: Colors.grey[600], fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildInfoRow(Icons.class_, 'Class: ${curriculum.classSection}'),
              const SizedBox(height: 4),
              _buildInfoRow(Icons.topic, 'Topic: ${curriculum.topicCovered}'),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              // const Divider(),
              // const SizedBox(height: 8),
              // Row(
              //   mainAxisAlignment: MainAxisAlignment.end,
              //   children: [
              //     TextButton.icon(
              //       onPressed: () => _navigateToDetail(curriculum),
              //       icon: const Icon(Icons.edit, size: 18),
              //       label: const Text('Edit'),
              //     ),
              //     const SizedBox(width: 8),
              //     TextButton.icon(
              //       onPressed: () => _confirmDelete(curriculum),
              //       icon: const Icon(Icons.delete, size: 18, color: Colors.red),
              //       label: const Text('Delete', style: TextStyle(color: Colors.red)),
              //     ),
              //   ],
              // ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  void _navigateToDetail(Curriculum? curriculum, {bool viewOnly = false}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeacherCurriculumDetailPage(curriculum: curriculum, viewOnly: viewOnly),
      ),
    );

    if (result == true) {
      _fetchCurriculums();
    }
  }

  void _confirmDelete(Curriculum curriculum) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Curriculum Log'),
        content: Text('Are you sure you want to delete the log for ${curriculum.subject}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteCurriculum(curriculum.id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCurriculum(int id) async {
    try {
      final response = await _apiService.delete( 
        '${Endpoints.curriculum}$id/', 
      );

      if (response.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Log deleted successfully')),
        );
        _fetchCurriculums();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete log: ${response.error}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
}
