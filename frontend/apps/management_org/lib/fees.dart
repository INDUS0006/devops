import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:core/utils/capitalization_formatters.dart';
import 'package:intl/intl.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'package:core/api/auth_service.dart';
import 'widgets/school_profile_header.dart';
import 'widgets/management_sidebar.dart';
import 'package:main_login/main.dart' as main_login;
import 'package:main_login/financial_login.dart';

enum FeeStatus { paid, pending, overdue }

class PaymentHistoryRecord {
  final int id;
  final double paymentAmount;
  final DateTime paymentDate;
  final String receiptNumber;
  final String notes;
  final DateTime? createdAt;

  PaymentHistoryRecord({
    required this.id,
    required this.paymentAmount,
    required this.paymentDate,
    required this.receiptNumber,
    required this.notes,
    this.createdAt,
  });
}

class FeeRecord {
  final int id;
  final String? studentId; // UUID string for student
  final String studentName;
  final String applyingClass;
  final String feeType;
  final String section;
  final double totalAmount;
  final String frequency;
  final DateTime dueDate;
  final double lateFee;
  final String description;
  FeeStatus status;
  double paidAmount;
  double dueAmount;
  DateTime? lastPaidDate;
  List<PaymentHistoryRecord> paymentHistory;
  
  DateTime? createdAt;
  DateTime? updatedAt;

  FeeRecord({
    required this.id,
    this.studentId,
    required this.studentName,
    required this.applyingClass,
    required this.feeType,
    required this.section,
    required this.totalAmount,
    required this.frequency,
    required this.dueDate,
    required this.lateFee,
    required this.description,
    required this.status,
    required this.paidAmount,
    required this.dueAmount,
    this.lastPaidDate,
    required this.paymentHistory,
    this.createdAt,
    this.updatedAt,
  });

  String get typeLabel => feeType.replaceAll('-', ' ').toUpperCase();
  String get classLabel => applyingClass.replaceAll('-', ' ').toUpperCase();
  String get sectionLabel => section.replaceAll('-', ' ').toUpperCase();
  String get frequencyLabel => frequency.replaceAll('-', ' ').toUpperCase();
}

class FeesManagementPage extends StatefulWidget {
  const FeesManagementPage({super.key});

  @override
  State<FeesManagementPage> createState() => _FeesManagementPageState();
}

class _FeesManagementPageState extends State<FeesManagementPage> {
  List<FeeRecord> _allFees = [];
  late List<FeeRecord> _visibleFees;
  
  final ApiService _apiService = ApiService();
  bool _isLoading = false;
  bool _isSubmitting = false;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  final _formKey = GlobalKey<FormState>();
  final _studentIdController = TextEditingController();
  final _studentNameController = TextEditingController();
  final _classController = TextEditingController();
  final _sectionController = TextEditingController(); // Section from student fetch, read-only
  final _totalAmountController = TextEditingController();
  final _lateFeeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _searchController = TextEditingController(); // Controller for search field
  
  String? _selectedSearchClass; // Selected class for filter
  String? _selectedSearchSection; // Selected section for filter

  final List<String> _classOptions = [
    'Nursery', 'LKG', 'UKG',
    'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
    'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
    'Class 11', 'Class 12'
  ];
  List<String> _sectionOptions = []; // Dynamic now

  String? _newFeeType;
  String? _newFrequency;
  String? _selectedSection;
  DateTime? _newDueDate;
  
  String? _selectedStudentIdForFilter; // For filtering displayed fees
  String? _studentEmail; // Store student email for POST request

  String _searchQuery = ''; // Single search field for name or student_id

  // New variables for student-focused view
  Map<String, dynamic>? _studentFeeSummary;
  bool _isLoadingSummary = false;
  String? _selectedStudentIdForView;
  Map<String, bool> _expandedFeeTypes = {}; // Track which fee types are expanded

  @override
  void initState() {
    super.initState();
    _visibleFees = List<FeeRecord>.from(_allFees);
    // Load fees immediately when page opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadFees();
      _fetchSections();
    });
  }

  Future<void> _fetchSections() async {
    try {
      final response = await _apiService.get('${Endpoints.students}sections/');
      if (response.success && response.data != null) {
        final List<dynamic> data = response.data;
        if (mounted) {
           setState(() {
            _sectionOptions = data.map((e) => e.toString()).toList();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching sections: $e');
    }
  }

  @override
  void dispose() {
    _studentIdController.dispose();
    _studentNameController.dispose();
    _classController.dispose();
    _sectionController.dispose();
    _totalAmountController.dispose();
    _lateFeeController.dispose();
    _descriptionController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // New method to load student fee summary - always fetches fresh data
  Future<void> _loadStudentFeeSummary(String studentId) async {
    // Clear old state first to ensure we don't show stale data
    setState(() {
      _isLoadingSummary = true;
      _selectedStudentIdForView = studentId;
      _studentFeeSummary = null; // Clear old data first
      _expandedFeeTypes = {}; // Clear old expanded states
    });

    try {
      // Always fetch fresh data with cache-busting timestamp to ensure latest data
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final response = await _apiService.get(
        '${Endpoints.fees}student-summary/?student_id=$studentId&_t=$timestamp'
      );

      if (response.success && response.data != null) {
        final newSummary = response.data as Map<String, dynamic>;
        
        // Verify we have the data we need
        if (newSummary['fees_by_type'] != null && newSummary['student'] != null) {
          setState(() {
            _studentFeeSummary = newSummary;
            // Initialize expanded states for all fee types
            final feesByType = _studentFeeSummary!['fees_by_type'] as Map<String, dynamic>;
            feesByType.keys.forEach((feeType) {
              _expandedFeeTypes[feeType] = true; // All expanded by default
            });
          });
        } else {
          // Invalid data structure - clear summary silently
          setState(() {
            _studentFeeSummary = null;
          });
        }
      } else {
        // Clear summary on failure - no error message for search scenarios
        setState(() {
          _studentFeeSummary = null;
        });
      }
    } catch (e) {
      // Clear summary on error - no error message for search scenarios
      setState(() {
        _studentFeeSummary = null;
      });
      print('Error loading student fee summary: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSummary = false;
        });
      }
    }
  }

  // Helper method to clear all form fields completely
  void _clearForm() {
    if (!mounted) return;
    
    // Clear all text controllers first
    _studentIdController.text = '';
    _studentNameController.text = '';
    _classController.text = '';
    _sectionController.text = '';
    _totalAmountController.text = '';
    _lateFeeController.text = '';
    _descriptionController.text = '';
    
    // Reset form validation state
    _formKey.currentState?.reset();
    
    // Clear all state variables and force UI update
    setState(() {
      _selectedSection = null;
      _studentEmail = null;
      _newFeeType = null;
      _newFrequency = null;
      _newDueDate = null;
      _selectedStudentIdForFilter = null;
    });
    
    // Ensure controllers are cleared (in case setState didn't trigger properly)
    Future.microtask(() {
      if (mounted) {
        _studentIdController.clear();
        _studentNameController.clear();
        _classController.clear();
        _sectionController.clear();
        _totalAmountController.clear();
        _lateFeeController.clear();
        _descriptionController.clear();
        setState(() {}); // Force another rebuild to ensure UI reflects cleared state
      }
    });
  }

  // Fetch admission fees and student info by student_id
  Future<void> _fetchStudentInfoByStudentId(String studentId) async {
    // Clear fields first
    if (mounted) {
      setState(() {
        _studentNameController.clear();
        _classController.clear();
        _sectionController.clear();
        _selectedSection = null;
        _studentEmail = null;
      });
    }
    
    try {
      // Try to find in NewAdmission first (by student_id field)
      final admissionsResponse = await _apiService.get(
        '${Endpoints.admissions}?student_id=$studentId'
      );
      
      if (admissionsResponse.success && admissionsResponse.data != null) {
        dynamic data = admissionsResponse.data;
        List<dynamic> admissions = [];
        
        if (data is List) {
          admissions = data;
        } else if (data is Map && data['results'] != null) {
          admissions = data['results'] as List;
        }
        
        if (admissions.isNotEmpty) {
          final admission = admissions.first as Map<String, dynamic>;
          final section = admission['section'] ?? admission['student_section'];
          final sectionStr = (section?.toString().trim() ?? '').isNotEmpty ? section.toString().trim() : '';
          if (mounted) {
            setState(() {
              _studentNameController.text = admission['student_name'] ?? '';
              _classController.text = admission['applying_class'] ?? '';
              _selectedSection = sectionStr.isEmpty ? null : sectionStr;
              _sectionController.text = sectionStr;
              _studentEmail = admission['email'];
            });
          }
          // Load fees for this student
          await _loadFeesByStudentId(studentId);
          return;
        }
      }
      
      // If not found in admissions, try Student table by UUID
      final studentsResponse = await _apiService.get(Endpoints.students);
      if (studentsResponse.success && studentsResponse.data != null) {
        dynamic data = studentsResponse.data;
        List<dynamic> students = [];
        
        if (data is List) {
          students = data;
        } else if (data is Map && data['results'] != null) {
          students = data['results'] as List;
        }
        
        // Find student by student_id (UUID or string)
        bool studentFound = false;
        for (var s in students) {
          if (s['student_id']?.toString().toUpperCase() == studentId.toUpperCase() || 
              s['id']?.toString() == studentId ||
              (s['student_id'] != null && s['student_id'].toString().contains(studentId))) {
            final section = s['section'] ?? s['student_section'];
            final sectionStr = (section?.toString().trim() ?? '').isNotEmpty ? section.toString().trim() : '';
            if (mounted) {
              setState(() {
                _studentNameController.text = s['student_name'] ?? '';
                _classController.text = s['applying_class'] ?? '';
                _selectedSection = sectionStr.isEmpty ? null : sectionStr;
                _sectionController.text = sectionStr;
                _studentEmail = s['email'];
              });
            }
            studentFound = true;
          // Load fees for this student
          await _loadFeesByStudentId(studentId);
            break;
          }
        }
        
        if (!studentFound && mounted) {
          // Student not found - fields already cleared above
          return;
        }
      } else {
        // No students found
        if (mounted) {
          return;
        }
      }
    } catch (e) {
      print('Error fetching student info: $e');
      if (mounted) {
        // Fields already cleared, just show error
        return;
      }
    }
  }

  // Load fees filtered by student_id
  Future<void> _loadFeesByStudentId(String? studentId) async {
    if (studentId == null || studentId.isEmpty) {
      // If no student ID, load all fees instead of filtering
      await _loadFees();
      return;
    }

    setState(() {
      _isLoading = true;
      _selectedStudentIdForFilter = studentId;
    });

    try {
      // First, try to find the Student UUID by student_id
      String? studentUuid;
      
      // Try NewAdmission first
      final admissionsResponse = await _apiService.get(
        '${Endpoints.admissions}?student_id=$studentId'
      );
      
      if (admissionsResponse.success && admissionsResponse.data != null) {
        dynamic data = admissionsResponse.data;
        List<dynamic> admissions = [];
        
        if (data is List) {
          admissions = data;
        } else if (data is Map && data['results'] != null) {
          admissions = data['results'] as List;
        }
        
        if (admissions.isNotEmpty) {
          final admission = admissions.first as Map<String, dynamic>;
          // Try to get the created student's UUID
          if (admission['created_student'] != null) {
            studentUuid = admission['created_student']['student_id']?.toString();
          }
        }
      }
      
      // If not found, try Student table directly
      if (studentUuid == null) {
        final studentsResponse = await _apiService.get(Endpoints.students);
        if (studentsResponse.success && studentsResponse.data != null) {
          dynamic data = studentsResponse.data;
          List<dynamic> students = [];
          
          if (data is List) {
            students = data;
          } else if (data is Map && data['results'] != null) {
            students = data['results'] as List;
          }
          
          // Find by student_id field (UUID or string)
          final student = students.firstWhere(
            (s) => s['student_id']?.toString() == studentId || 
                   s['id']?.toString() == studentId,
            orElse: () => null,
          );
          
          if (student != null) {
            studentUuid = student['student_id']?.toString() ?? student['id']?.toString();
          }
        }
      }
      
      // If still not found, use the studentId as-is (might be UUID)
      studentUuid ??= studentId;
      
      // Filter fees by student UUID
      final response = await _apiService.get(
        '${Endpoints.fees}?student=$studentUuid'
      );

      if (response.success && response.data != null) {
        List<FeeRecord> fees = [];
        
        dynamic data = response.data;
        if (data is List) {
          for (var item in data) {
            if (item is Map<String, dynamic>) {
              final fee = _parseFeeFromJson(item);
              if (fee != null) {
                fees.add(fee);
              }
            }
          }
        } else if (data is Map<String, dynamic>) {
          if (data['results'] != null && data['results'] is List) {
            for (var item in data['results'] as List) {
              if (item is Map<String, dynamic>) {
                final fee = _parseFeeFromJson(item);
                if (fee != null) {
                  fees.add(fee);
                }
              }
            }
          }
        }

        setState(() {
          _allFees = fees;
          _filterFees();
        });
      }
    } catch (e) {
      print('Error loading fees by student ID: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // -- API Methods --
  
  Future<void> _loadFees() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      print('=== Loading ALL fees from: ${Endpoints.baseUrl}${Endpoints.fees} ===');
      
      // Ensure API service is initialized
      await _apiService.initialize();
      
      final response = await _apiService.get(Endpoints.fees);
      
      print('Response success: ${response.success}');
      print('Response status code: ${response.statusCode}');
      print('Response data type: ${response.data?.runtimeType ?? "null"}');
      
      if (response.data != null) {
        if (response.data is List) {
          print('Response data: List with ${(response.data as List).length} items');
        } else if (response.data is Map) {
          print('Response data: Map with keys: ${(response.data as Map).keys.toList()}');
        }
      } else {
        print('Response data is null');
      }
      
      if (response.error != null) {
        print('Response error: ${response.error}');
      }

      if (response.success && response.data != null) {
        List<FeeRecord> fees = [];
        
        // Handle different response formats
        dynamic data = response.data;
        
        // If response is a list, use it directly
        if (data is List) {
          print('✓ Data is a List with ${data.length} items');
          for (var item in data) {
            if (item is Map<String, dynamic>) {
              final fee = _parseFeeFromJson(item);
              if (fee != null) {
                fees.add(fee);
              } else {
                print('✗ Failed to parse fee from: $item');
              }
            }
          }
        }
        // If response is an object with a 'results' field (pagination)
        else if (data is Map<String, dynamic>) {
          print('✓ Data is a Map with keys: ${data.keys.toList()}');
          if (data['results'] != null && data['results'] is List) {
            print('✓ Found results list with ${(data['results'] as List).length} items');
            for (var item in data['results'] as List) {
              if (item is Map<String, dynamic>) {
                final fee = _parseFeeFromJson(item);
                if (fee != null) {
                  fees.add(fee);
                } else {
                  print('✗ Failed to parse fee from: $item');
                }
              }
            }
          }
          // If data itself is a list-like structure
          else if (data['data'] != null && data['data'] is List) {
            print('✓ Found data list with ${(data['data'] as List).length} items');
            for (var item in data['data'] as List) {
              if (item is Map<String, dynamic>) {
                final fee = _parseFeeFromJson(item);
                if (fee != null) {
                  fees.add(fee);
                } else {
                  print('✗ Failed to parse fee from: $item');
                }
              }
            }
          } else {
            print('✗ No recognized data structure found in response. Keys: ${data.keys.toList()}');
            // Try to parse the entire map as a single fee (unlikely but possible)
            final fee = _parseFeeFromJson(data);
            if (fee != null) {
              fees.add(fee);
            }
          }
        } else {
          print('✗ Unexpected data type: ${data.runtimeType}');
        }

        print('=== Successfully parsed ${fees.length} fees ===');
        
        if (mounted) {
          setState(() {
            _allFees = fees;
            _filterFees();
          });
          
          if (fees.isEmpty) {
            print('⚠ No fees found in database');
          }
        }
      } else {
        // Handle error
        print('✗ Failed to load fees. Error: ${response.error ?? "Unknown error"}');
        print('✗ Status code: ${response.statusCode}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to load fees: ${response.error ?? "Unknown error"}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('✗ Exception loading fees: $e');
      print('Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading fees: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  FeeRecord? _parseFeeFromJson(Map<String, dynamic> json) {
    try {
      print('Parsing fee JSON: $json');
      
      // Parse dates
      DateTime? dueDate;
      DateTime? createdAt;
      DateTime? updatedAt;
      
      if (json['due_date'] != null) {
        if (json['due_date'] is String) {
          dueDate = DateTime.tryParse(json['due_date']);
          if (dueDate == null) {
            // Try parsing with time component
            dueDate = DateTime.tryParse('${json['due_date']}T00:00:00');
          }
        } else if (json['due_date'] is DateTime) {
          dueDate = json['due_date'];
        }
      }
      
      if (json['created_at'] != null) {
        if (json['created_at'] is String) {
          createdAt = DateTime.tryParse(json['created_at']);
        } else if (json['created_at'] is DateTime) {
          createdAt = json['created_at'];
        }
      }
      
      if (json['updated_at'] != null) {
        if (json['updated_at'] is String) {
          updatedAt = DateTime.tryParse(json['updated_at']);
        } else if (json['updated_at'] is DateTime) {
          updatedAt = json['updated_at'];
        }
      }
      
      // Parse status
      FeeStatus status;
      final statusStr = json['status']?.toString().toLowerCase() ?? 'pending';
      switch (statusStr) {
        case 'paid':
          status = FeeStatus.paid;
          break;
        case 'overdue':
          status = FeeStatus.overdue;
          break;
        default:
          status = FeeStatus.pending;
      }

      // Parse numeric fields - handle both String and numeric types
      double parseDouble(dynamic value) {
        if (value == null) return 0.0;
        if (value is double) return value;
        if (value is int) return value.toDouble();
        if (value is String) {
          return double.tryParse(value) ?? 0.0;
        }
        return 0.0;
      }

      // Parse amounts from backend (backend calculates due_amount correctly)
      final totalAmt = parseDouble(json['total_amount']);
      final paidAmt = parseDouble(json['paid_amount']);
      
      // Parse payment history
      List<PaymentHistoryRecord> paymentHistory = [];
      if (json['payment_history'] != null && json['payment_history'] is List) {
        for (var item in json['payment_history'] as List) {
          if (item is Map<String, dynamic>) {
            DateTime? historyDate;
            if (item['payment_date'] != null) {
              if (item['payment_date'] is String) {
                historyDate = DateTime.tryParse(item['payment_date']);
                if (historyDate == null) {
                  historyDate = DateTime.tryParse('${item['payment_date']}T00:00:00');
                }
              } else if (item['payment_date'] is DateTime) {
                historyDate = item['payment_date'];
              }
            }
            
            if (historyDate != null) {
              // Parse created_at timestamp
              DateTime? createdAt;
              if (item['created_at'] != null) {
                if (item['created_at'] is String) {
                  createdAt = DateTime.tryParse(item['created_at']);
                } else if (item['created_at'] is DateTime) {
                  createdAt = item['created_at'];
                }
              }
              
              paymentHistory.add(PaymentHistoryRecord(
                id: item['id'] is int ? item['id'] : int.tryParse(item['id']?.toString() ?? '0') ?? 0,
                paymentAmount: parseDouble(item['payment_amount']),
                paymentDate: historyDate,
                receiptNumber: item['receipt_number']?.toString() ?? '',
                notes: item['notes']?.toString() ?? '',
                createdAt: createdAt,
              ));
            }
          }
        }
      }
      // Sort payment history by date (newest first)
      paymentHistory.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
      
      // Parse last paid date
      DateTime? lastPaidDate;
      if (json['last_paid_date'] != null) {
        if (json['last_paid_date'] is String) {
          lastPaidDate = DateTime.tryParse(json['last_paid_date']);
          if (lastPaidDate == null) {
            lastPaidDate = DateTime.tryParse('${json['last_paid_date']}T00:00:00');
          }
        } else if (json['last_paid_date'] is DateTime) {
          lastPaidDate = json['last_paid_date'];
        }
      }
      
      final fee = FeeRecord(
        id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
        studentId: json['student_id']?.toString() ?? 
                   json['student']?.toString() ?? 
                   (json['student'] is Map ? json['student']['student_id']?.toString() : null) ?? '',
        studentName: json['student_name']?.toString() ?? 
                     (json['student'] is Map ? json['student']['student_name']?.toString() : null) ?? 
                     'Unknown Student',
        applyingClass: json['applying_class']?.toString() ?? 
                       (json['student'] is Map ? json['student']['applying_class']?.toString() : null) ?? 
                       '',
        feeType: json['fee_type']?.toString() ?? 'tuition',
        section: json['section']?.toString() ?? '',
        totalAmount: totalAmt,
        frequency: json['frequency']?.toString() ?? 'monthly',
        dueDate: dueDate ?? DateTime.now(),
        lateFee: parseDouble(json['late_fee']),
        description: json['description']?.toString() ?? '',
        status: status,
        paidAmount: paidAmt,
        dueAmount: parseDouble(json['due_amount']), // Always use the backend calculated value
        lastPaidDate: lastPaidDate,
        paymentHistory: paymentHistory,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
      
      print('Successfully parsed fee: ${fee.studentName} - ${fee.feeType}');
      return fee;
    } catch (e, stackTrace) {
      print('Error parsing fee: $e');
      print('Stack trace: $stackTrace');
      print('JSON that failed: $json');
      return null;
    }
  }

  Map<String, dynamic> _feeToJson(FeeRecord fee) {
    return {
      if (fee.studentId != null) 'student': fee.studentId,
      'fee_type': fee.feeType,
      'section': fee.section,
      'total_amount': fee.totalAmount.toString(),
      'frequency': fee.frequency,
      'due_date': DateFormat('yyyy-MM-dd').format(fee.dueDate),
      'late_fee': fee.lateFee.toString(),
      'description': fee.description,
      'status': fee.status.name,
      'paid_amount': fee.paidAmount.toString(),
      if (fee.lastPaidDate != null)
        'last_paid_date': DateFormat('yyyy-MM-dd').format(fee.lastPaidDate!),
    };
  }

  void _filterFees() {
    setState(() {
      _visibleFees = _allFees.where((fee) {
          final query = _searchQuery.toLowerCase();
          final classQuery = _selectedSearchClass?.toLowerCase() ?? '';
          final sectionQuery = _selectedSearchSection?.toLowerCase() ?? '';

          // Search by name or student ID
          bool matchesSearch = query.isEmpty ||
              fee.studentName.toLowerCase().contains(query) ||
              (fee.studentId != null && fee.studentId!.toLowerCase().contains(query));
              
          // Search by Class - robust matching
          bool matchesClass = classQuery.isEmpty;
          if (!matchesClass) {
            // Extract numbers for comparison (handles "Class 1", "1", "Class-1" etc)
            final classDigits = classQuery.replaceAll(RegExp(r'[^0-9]'), '');
            final feeClassDigits = fee.applyingClass.toString().replaceAll(RegExp(r'[^0-9]'), '');
            
            if (classDigits.isNotEmpty && feeClassDigits.isNotEmpty) {
              // Exact number match (avoids "1" matching "10")
              matchesClass = feeClassDigits == classDigits;
            } else {
              // Fallback to text text search if no digits found
               matchesClass = fee.applyingClass.toLowerCase().contains(classQuery);
            }
          }
              
          // Search by Section - robust matching
          bool matchesSection = sectionQuery.isEmpty;
          if (!matchesSection) {
             // Handle "A" vs "Section A" vs "10A"
             final sectionLetter = sectionQuery.replaceAll(RegExp(r'[^a-zA-Z]'), '');
             final feeSectionLetter = fee.section.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
             
             // If we have just a letter like 'A', look for it specifically
             if (sectionLetter.isNotEmpty && feeSectionLetter.isNotEmpty) {
                // Check if the fee grade *ends with* the section letter (common for '10A')
                // OR if it equals it exactly
                matchesSection = feeSectionLetter == sectionLetter || 
                                 fee.section.toLowerCase().endsWith(sectionQuery);
             } else {
                matchesSection = fee.section.toLowerCase().contains(sectionQuery);
             }
          }

          return matchesSearch && matchesClass && matchesSection;
      }).toList();
    });
  }

  Future<void> _pickDueDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _newDueDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() {
        _newDueDate = date;
      });
    }
  }

  Future<void> _addFee() async {
    if (!_formKey.currentState!.validate()) return;
    if (_newFeeType == null ||
        _newFrequency == null ||
        _newDueDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    // Validate student_id
    final studentId = _studentIdController.text.trim();
    if (studentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter student ID')),
      );
      return;
    }

    // Find the Student email (primary key) and fetch section
    String? studentEmail;
    String? sectionFromAdmission;
    
    // Use stored email if available
    if (_studentEmail != null && _studentEmail!.isNotEmpty) {
      studentEmail = _studentEmail;
    } else {
      // Try to find Student by student_id
      try {
        final studentsResponse = await _apiService.get(Endpoints.students);
        if (studentsResponse.success && studentsResponse.data != null) {
          dynamic data = studentsResponse.data;
          List<dynamic> students = [];
          
          if (data is List) {
            students = data;
          } else if (data is Map && data['results'] != null) {
            students = data['results'] as List;
          }
          
          // Find student by student_id
          final student = students.firstWhere(
            (s) => s['student_id']?.toString() == studentId,
            orElse: () => null,
          );
          
          if (student != null) {
            studentEmail = student['email']?.toString();
            // If grade is empty in form, try to get from student
            if ((_selectedSection == null || _selectedSection!.isEmpty) && student['section'] != null) {
              sectionFromAdmission = student['section']?.toString();
            }
          }
        }
      } catch (e) {
        print('Error finding student: $e');
      }
      
      // If not found, try to get from admission
      if (studentEmail == null || studentEmail.isEmpty) {
        try {
          final admissionsResponse = await _apiService.get(
            '${Endpoints.admissions}?student_id=$studentId'
          );
          
          if (admissionsResponse.success && admissionsResponse.data != null) {
            dynamic data = admissionsResponse.data;
            List<dynamic> admissions = [];
            
            if (data is List) {
              admissions = data;
            } else if (data is Map && data['results'] != null) {
              admissions = data['results'] as List;
            }
            
            if (admissions.isNotEmpty) {
              final admission = admissions.first as Map<String, dynamic>;
              // Get section from admission if not already set
              if ((_selectedSection == null || _selectedSection!.isEmpty) && admission['section'] != null) {
                sectionFromAdmission = admission['section']?.toString();
              }
              studentEmail = admission['email']?.toString();
            }
          }
        } catch (e) {
          print('Error finding student from admission: $e');
        }
      }
    }
    
    // Validate that we have student email
    if (studentEmail == null || studentEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not find student. Please ensure the student ID is correct.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    // Update section dropdown if section was found and form field is empty
    if (sectionFromAdmission != null && sectionFromAdmission.isNotEmpty && (_selectedSection == null || _selectedSection!.isEmpty)) {
      setState(() {
        _selectedSection = sectionFromAdmission;
      });
    }

    // Check if student already has ANY fee of the same type (not just paid)
    FeeRecord? existingFee;
    try {
      existingFee = _allFees.firstWhere(
        (fee) => fee.studentId == studentId && 
                 fee.feeType.toLowerCase() == _newFeeType!.toLowerCase(),
      );
    } catch (e) {
      // No existing fee found, which is fine
      existingFee = null;
    }
    
    if (existingFee != null) {
      // Show warning dialog with existing fee details
      final feeTypeLabel = _newFeeType!.replaceAll('-', ' ').toUpperCase();
      final fee = existingFee; // Local variable for null safety
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Existing ${fee.typeLabel} Fee Found'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This student already has a $feeTypeLabel fee.\n',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text('Student: ${fee.studentName}'),
                Text('Fee Type: ${fee.typeLabel}'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Amount:'),
                          Text(
                            '₹${fee.totalAmount.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Amount Paid:'),
                          Text(
                            '₹${fee.paidAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: fee.paidAmount > 0 ? Colors.green : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Due Amount:'),
                          Text(
                            '₹${fee.dueAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: fee.dueAmount > 0 ? Colors.orange : Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Choose an action:',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('update'),
              child: const Text('Update Fee'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('add'),
              child: const Text('Add New'),
            ),
          ],
        ),
      );
      
      if (action == null || action.isEmpty) {
        // User cancelled - clear all form fields completely
        if (mounted) {
          _clearForm();
        }
        return; // User cancelled
      }
      
      // If user chose to update existing fee
      if (action == 'update' && existingFee != null) {
        final newAmount = double.tryParse(_totalAmountController.text.trim()) ?? 0.0;
        final currentTotal = existingFee.totalAmount;
        final updatedTotal = currentTotal + newAmount;
        
        // Update existing fee
        final updateData = {
          'total_amount': updatedTotal.toString(),
          'due_date': DateFormat('yyyy-MM-dd').format(_newDueDate!),
          'late_fee': (_lateFeeController.text.trim().isEmpty) ? '0' : _lateFeeController.text.trim(),
          'description': _descriptionController.text.trim(),
        };
        
        setState(() {
          _isSubmitting = true;
        });
        
        try {
          final updateResponse = await _apiService.patch(
            '${Endpoints.fees}${existingFee.id}/',
            body: updateData,
          );
          
          if (updateResponse.success && updateResponse.data != null) {
            final updatedFee = _parseFeeFromJson(updateResponse.data);
            if (updatedFee != null && existingFee != null) {
              final feeId = existingFee.id;
              setState(() {
                final index = _allFees.indexWhere((f) => f.id == feeId);
                if (index != -1) {
                  _allFees[index] = updatedFee;
                } else {
                  _allFees.add(updatedFee);
                }
                _filterFees();
              });
              
              await _loadFees();
              _clearForm();
              
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Fee updated successfully! New total: ₹${updatedTotal.toStringAsFixed(2)}'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            }
          } else {
            throw Exception(updateResponse.error ?? 'Failed to update fee');
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error updating fee: ${e.toString()}'),
                backgroundColor: Colors.red,
              ),
            );
          }
        } finally {
          if (mounted) {
            setState(() {
              _isSubmitting = false;
            });
          }
        }
        return; // Exit after updating
      }
      // If user chose 'add', continue to create new fee below
    }
    
    // Prepare fee data
    final totalAmountValue = _totalAmountController.text.trim();
    
    final feeData = {
      'student': studentEmail, // Student email (primary key) for ForeignKey
      'fee_type': _newFeeType!,
      'section': _selectedSection ?? '',
      'total_amount': totalAmountValue,
      'frequency': _newFrequency!,
      'due_date': DateFormat('yyyy-MM-dd').format(_newDueDate!),
      'late_fee': (_lateFeeController.text.trim().isEmpty) ? '0' : _lateFeeController.text.trim(),
      'description': _descriptionController.text.trim(),
      'status': 'pending',
      'paid_amount': '0',
    };
    
    print('Submitting fee data: $feeData');

    setState(() {
      _isSubmitting = true;
    });

    try {
      // Call API to create fee
      // Note: Student lookup by name should be handled on backend or we need student ID
      final response = await _apiService.post(
        Endpoints.fees,
        body: feeData,
      );

      if (response.success && response.data != null) {
        // Parse the created fee from response
        final createdFee = _parseFeeFromJson(response.data);
        
        if (createdFee != null) {
          setState(() {
            _allFees.insert(0, createdFee);
            _filterFees();
          });

          // Reload fees for this student after adding
          await _loadFeesByStudentId(studentId);
          
          // Clear form using helper method
          _clearForm();
          
          // Reload all fees after adding
          await _loadFees();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Fee added successfully!'),
                backgroundColor: Colors.green,
              ),
            );
            
            // Load student fee summary stat card after adding fee (will show in Search & Filter section)
            await _loadStudentFeeSummary(studentId);
          }
        } else {
          throw Exception('Failed to parse created fee');
        }
      } else {
        throw Exception(response.error ?? 'Failed to create fee');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding fee: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _markAsPaid(FeeRecord fee) async {
    // Default to remaining due amount, or total amount if nothing paid yet
    final defaultAmount = fee.dueAmount > 0 ? fee.dueAmount : fee.totalAmount;
    final controller = TextEditingController(text: defaultAmount.toStringAsFixed(0));
    final dateController = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now())
    );
    final receiptController = TextEditingController();
    
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Record Payment for ${fee.studentName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Payment Amount (₹) *',
                  hintText: 'Enter amount to pay',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) {
                    dateController.text = DateFormat('yyyy-MM-dd').format(date);
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Payment Date *',
                    suffixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(dateController.text),
                ),
              ),
              const SizedBox(height: 16),
                TextField(
                  controller: receiptController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Receipt Number *',
                    hintText: 'Enter receipt number',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final paymentAmount = double.tryParse(controller.text);
              if (paymentAmount == null || paymentAmount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid payment amount'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              
              if (paymentAmount > fee.dueAmount && fee.dueAmount > 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Payment amount (₹${paymentAmount.toStringAsFixed(2)}) cannot exceed due amount (₹${fee.dueAmount.toStringAsFixed(2)})'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }
              
              if (receiptController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter receipt number'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              
              Navigator.pop(context);
              
              // Show loading
              setState(() {
                _isLoading = true;
              });
              
              try {
                // Record payment via API
                final paymentUrl = '${Endpoints.fees}${fee.id}/record-payment/';
                print('Recording payment to: $paymentUrl');
                print('Payment amount: $paymentAmount');
                print('Payment date: ${dateController.text}');
                
                final response = await _apiService.post(
                  paymentUrl,
                  body: {
                    'payment_amount': paymentAmount.toString(),
                    'payment_date': dateController.text,
                    'receipt_number': receiptController.text.trim(),
                    'notes': '',
                  },
                );
                
                print('Payment response success: ${response.success}');
                print('Payment response status: ${response.statusCode}');
                print('Payment response data type: ${response.data?.runtimeType}');
                if (response.data != null) {
                  print('Payment response data: ${response.data}');
                  if (response.data is Map) {
                    final dataMap = response.data as Map;
                    print('Payment response - paid_amount: ${dataMap['paid_amount']}');
                    print('Payment response - due_amount: ${dataMap['due_amount']}');
                    print('Payment response - payment_history: ${dataMap['payment_history']}');
                    if (dataMap['payment_history'] != null) {
                      print('Payment history count: ${(dataMap['payment_history'] as List).length}');
                    }
                  }
                }
                print('Payment response error: ${response.error}');
                
                if (response.success) {
                  // Parse the updated fee from response if available
                  if (response.data != null) {
                    print('=== Parsing updated fee from response ===');
                    if (response.data is Map) {
                      final dataMap = response.data as Map;
                      print('Response data - paid_amount: ${dataMap['paid_amount']} (type: ${dataMap['paid_amount']?.runtimeType})');
                      print('Response data - due_amount: ${dataMap['due_amount']} (type: ${dataMap['due_amount']?.runtimeType})');
                      print('Response data - last_paid_date: ${dataMap['last_paid_date']}');
                    }
                    
                    final updatedFee = _parseFeeFromJson(response.data);
                    if (updatedFee != null) {
                      print('Updated fee parsed successfully:');
                      print('  - paid_amount: ${updatedFee.paidAmount}');
                      print('  - due_amount: ${updatedFee.dueAmount}');
                      print('  - last_paid_date: ${updatedFee.lastPaidDate}');
                      print('  - payment_history_count: ${updatedFee.paymentHistory.length}');
                      if (updatedFee.paymentHistory.isNotEmpty) {
                        print('  - First payment: ₹${updatedFee.paymentHistory.first.paymentAmount} on ${updatedFee.paymentHistory.first.paymentDate}');
                      }
                      
                      // Update the fee in the list immediately
                      final index = _allFees.indexWhere((f) => f.id == fee.id);
                      if (index != -1) {
                        print('Updating fee at index $index');
                        setState(() {
                          _allFees[index] = updatedFee;
                          _filterFees();
                          print('Fee updated in list at index $index');
                          print('  - paid_amount: ${_allFees[index].paidAmount}');
                          print('  - due_amount: ${_allFees[index].dueAmount}');
                          print('  - last_paid_date: ${_allFees[index].lastPaidDate}');
                          print('  - payment_history: ${_allFees[index].paymentHistory.length} items');
                        });
                      } else {
                        print('Fee not found in list, adding it');
                        setState(() {
                          _allFees.add(updatedFee);
                          _filterFees();
                        });
                      }
                      
                      // Force multiple rebuilds to ensure UI updates
                      if (mounted) {
                        setState(() {});
                        // Additional rebuild after a short delay
                        Future.delayed(const Duration(milliseconds: 50), () {
                          if (mounted) {
                            setState(() {});
                          }
                        });
                      }
                    } else {
                      print('Failed to parse updated fee from response, reloading all fees');
                      // Reload fees if parsing failed
                      await _loadFees();
                    }
                  } else {
                    print('Response data is null, reloading all fees');
                    // Reload fees to get updated data with payment history
                    await _loadFees();
                  }
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Payment of ₹${paymentAmount.toStringAsFixed(2)} recorded successfully'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to record payment: ${response.error ?? "Unknown error"}'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              } catch (e, stackTrace) {
                print('Exception recording payment: $e');
                print('Stack trace: $stackTrace');
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error recording payment: ${e.toString()}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } finally {
                if (mounted) {
                  setState(() {
                    _isLoading = false;
                  });
                }
              }
            },
            child: const Text('Record Payment'),
          ),
        ],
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
                    child: ManagementSidebar(gradient: gradient, activeRoute: '/fees'),
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar) ManagementSidebar(gradient: gradient, activeRoute: '/fees'),
              Expanded(
                child: Container(
                  color: const Color(0xFFF5F6FA),
                  child: SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Header(
                            showMenuButton: !showSidebar,
                            onMenuTap: () =>
                                _scaffoldKey.currentState?.openDrawer(),
                            onBackToDashboard: () {
                              final role = ApiService().userRole;
                              final targetRoute = role == 'financial' ? '/financial-dashboard' : '/dashboard';
                              Navigator.pushNamedAndRemoveUntil(
                                context,
                                targetRoute,
                                (route) => false,
                              );
                            },
                            onLogout: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Confirm Logout'),
                                  content: const Text('Are you sure you want to logout?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        Navigator.pop(context); // Close dialog
                                        // Standard logout logic
                                        final role = ApiService().userRole;
                                        await ApiService().setAuthToken(null);
                                        await ApiService().setRefreshToken(null);
                                        await ApiService().setUserRole(null);
                                        
                                        if (context.mounted) {
                                          if (role == 'financial') {
                                            Navigator.of(context).pushNamedAndRemoveUntil(
                                              '/financial-login',
                                              (route) => false,
                                            );
                                          } else {
                                            Navigator.of(context).pushNamedAndRemoveUntil(
                                              '/login', 
                                              (route) => false,
                                            );
                                          }
                                        }
                                      },
                                      child: const Text(
                                        'Logout',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },

                          ),
                          const SizedBox(height: 24),
                          // Stat Cards Overview
                          _StatsOverview(fees: _allFees),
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
                                    flex: 1,
                                    child: _AddFeeSection(
                                      formKey: _formKey,
                                      studentIdController: _studentIdController,
                                      studentNameController: _studentNameController,
                                      classController: _classController,
                                      sectionController: _sectionController,
                                      selectedSection: _selectedSection,
                                      onSectionChanged: (value) => setState(() => _selectedSection = value),
                                      studentDataFetched: _studentNameController.text.trim().isNotEmpty,
                                      totalAmountController: _totalAmountController,
                                      lateFeeController: _lateFeeController,
                                      descriptionController: _descriptionController,
                                      onStudentIdChanged: () async {
                                        final studentId = _studentIdController.text.trim();
                                        if (studentId.isNotEmpty) {
                                          setState(() {
                                            _isLoading = true;
                                          });
                                          
                                          try {
                                          await _fetchStudentInfoByStudentId(studentId);
                                            
                                            // Check if student was found by checking if name field was populated
                                            if (_studentNameController.text.trim().isEmpty) {
                                              // Student not found
                                              if (mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(
                                                    content: Text('No student data found for this Student ID'),
                                                    backgroundColor: Colors.orange,
                                                  ),
                                                );
                                              }
                                            }
                                            // Removed auto-sync to search field - forms are now independent
                                          } finally {
                                            if (mounted) {
                                              setState(() {
                                                _isLoading = false;
                                              });
                                            }
                                          }
                                        } else {
                                          // Clear fields if student ID is empty
                                          setState(() {
                                            _studentNameController.clear();
                                            _classController.clear();
                                            _sectionController.clear();
                                            _selectedSection = null;
                                          });
                                        }
                                      },
                                      feeType: _newFeeType,
                                      onFeeTypeChanged: (value) =>
                                          setState(() => _newFeeType = value),
                                      frequency: _newFrequency,
                                      onFrequencyChanged: (value) =>
                                          setState(() => _newFrequency = value),
                                      dueDate: _newDueDate,
                                      onPickDueDate: _pickDueDate,
                                      onSubmit: _addFee,
                                      isSubmitting: _isSubmitting,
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
                                      searchController: _searchController,
                                      selectedClass: _selectedSearchClass,
                                      selectedSection: _selectedSearchSection,
                                      classOptions: _classOptions,
                                      sectionOptions: _sectionOptions,
                                      onClassChanged: (value) {
                                        setState(() {
                                          _selectedSearchClass = value;
                                        });
                                        _filterFees();
                                      },
                                      onSectionChanged: (value) {
                                        setState(() {
                                          _selectedSearchSection = value;
                                        });
                                        _filterFees();
                                      },
                                      onSearchChanged: (value) async {
                                        setState(() {
                                          _searchQuery = value;
                                          _isLoadingSummary = value.trim().isNotEmpty;
                                        });
                                        _filterFees();
                                        // If any search query is entered, try to load student fee summary
                                        if (value.trim().isNotEmpty) {
                                          // Convert to uppercase for consistent matching
                                          final searchQuery = value.trim().toUpperCase();
                                          
                                          // Try to load student fee summary for any search query
                                          // This handles both student IDs (STUD-XXX) and partial matches
                                          await _loadStudentFeeSummary(searchQuery);
                                          
                                          // Check if student was found
                                          if (_studentFeeSummary == null && mounted) {
                                            // If no summary found, keep the filtered list visible
                                            setState(() {
                                              _isLoadingSummary = false;
                                            });
                                          }
                                        } else {
                                          // Clear stat card if search is cleared
                                          setState(() {
                                            _studentFeeSummary = null;
                                            _expandedFeeTypes = {};
                                            _selectedStudentIdForView = null;
                                          });
                                        }
                                      },
                                      fees: _visibleFees,
                                      onMarkPaid: _markAsPaid,
                                      studentFeeSummary: _studentFeeSummary,
                                      expandedFeeTypes: _expandedFeeTypes,
                                      onToggleFeeType: (feeType) {
                                        setState(() {
                                          _expandedFeeTypes[feeType] = !(_expandedFeeTypes[feeType] ?? false);
                                        });
                                      },
                                      onMarkAsPaid: (feeId) async {
                                        final feesByType = _studentFeeSummary!['fees_by_type'] as Map<String, dynamic>;
                                        FeeRecord? feeRecordToUpdate;
                                        for (var feeList in feesByType.values) {
                                          for (var fee in feeList as List) {
                                            if (fee['id'] == feeId) {
                                              feeRecordToUpdate = _parseFeeFromJson(fee);
                                              break;
                                            }
                                          }
                                          if (feeRecordToUpdate != null) break;
                                        }
                                        
                                        if (feeRecordToUpdate == null) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Fee not found')),
                                          );
                                          return;
                                        }
                                        
                                        // Store in local variable for null safety (already checked above)
                                        final fee = feeRecordToUpdate;
                                        
                                        // Show payment dialog (same as _markAsPaid method)
                                        final defaultAmount = fee.dueAmount > 0 
                                            ? fee.dueAmount 
                                            : fee.totalAmount;
                                        final amountController = TextEditingController(text: defaultAmount.toStringAsFixed(0));
                                        final dateController = TextEditingController(
                                          text: DateFormat('yyyy-MM-dd').format(DateTime.now())
                                        );
                                        final receiptController = TextEditingController();
                                        
                                        final shouldRecord = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: Text('Record Payment for ${fee.studentName}'),
                                            content: SingleChildScrollView(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  TextField(
                                                    controller: amountController,
                                                    decoration: const InputDecoration(
                                                      labelText: 'Payment Amount (₹)',
                                                      hintText: 'Enter amount to pay',
                                                    ),
                                                    keyboardType: TextInputType.number,
                                                  ),
                                                  const SizedBox(height: 16),
                                                  InkWell(
                                                    onTap: () async {
                                                      final date = await showDatePicker(
                                                        context: context,
                                                        initialDate: DateTime.now(),
                                                        firstDate: DateTime(2020),
                                                        lastDate: DateTime(2100),
                                                      );
                                                      if (date != null) {
                                                        dateController.text = DateFormat('yyyy-MM-dd').format(date);
                                                      }
                                                    },
                                                    child: InputDecorator(
                                                      decoration: const InputDecoration(
                                                        labelText: 'Payment Date',
                                                        suffixIcon: Icon(Icons.calendar_today),
                                                      ),
                                                      child: Text(dateController.text),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 16),
                                                  TextField(
                                                    controller: receiptController,
                                                    textCapitalization: TextCapitalization.characters,
                                                    inputFormatters: [UpperCaseTextFormatter()],
                                                    decoration: const InputDecoration(
                                                      labelText: 'Receipt Number *',
                                                      hintText: 'Enter receipt number',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(context, false),
                                                child: const Text('Cancel'),
                                              ),
                                              ElevatedButton(
                                                onPressed: () {
                                                  final paymentAmount = double.tryParse(amountController.text);
                                                  if (paymentAmount == null || paymentAmount <= 0) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(
                                                        content: Text('Please enter a valid payment amount'),
                                                        backgroundColor: Colors.red,
                                                      ),
                                                    );
                                                    return;
                                                  }
                                                  
                                                  if (paymentAmount > fee.dueAmount && fee.dueAmount > 0) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(
                                                        content: Text('Payment amount (₹${paymentAmount.toStringAsFixed(2)}) cannot exceed due amount (₹${fee.dueAmount.toStringAsFixed(2)})'),
                                                        backgroundColor: Colors.orange,
                                                      ),
                                                    );
                                                    return;
                                                  }
                                                  
                                                  if (receiptController.text.trim().isEmpty) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(
                                                        content: Text('Please enter receipt number'),
                                                        backgroundColor: Colors.red,
                                                      ),
                                                    );
                                                    return;
                                                  }
                                                  
                                                  Navigator.pop(context, true);
                                                },
                                                child: const Text('Record Payment'),
                                              ),
                                            ],
                                          ),
                                        );
                                        
                                        if (shouldRecord != true) return;
                                        
                                        try {
                                        setState(() {
                                            _isLoadingSummary = true;
                                          });
                                          
                                          final paymentAmount = double.parse(amountController.text);
                                          
                                          // Record payment via API with receipt number
                                          final paymentUrl = '${Endpoints.fees}${fee.id}/record-payment/';
                                          final response = await _apiService.post(
                                            paymentUrl,
                                            body: {
                                              'payment_amount': paymentAmount.toString(),
                                              'payment_date': dateController.text,
                                              'receipt_number': receiptController.text.trim(),
                                              'notes': 'Payment recorded from stat card',
                                            },
                                          );
                                          
                                          if (response.success) {
                                            // Reload student fee summary immediately
                                            if (_selectedStudentIdForView != null) {
                                              await _loadStudentFeeSummary(_selectedStudentIdForView!);
                                            }
                                            
                                            // Also reload all fees to update the list
                                            await _loadFees();
                                            
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('Payment of ₹${paymentAmount.toStringAsFixed(2)} recorded successfully with receipt number: ${receiptController.text.trim()}. If you upload a receipt with the same receipt number, it will be automatically linked.'),
                                                  backgroundColor: Colors.green,
                                                  duration: const Duration(seconds: 4),
                                                ),
                                              );
                                            }
                                          } else {
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('Failed to record payment: ${response.error ?? "Unknown error"}'),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          }
                                        } catch (e) {
                                          if (mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Error recording payment: ${e.toString()}'),
                                                backgroundColor: Colors.red,
                                              ),
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                        setState(() {
                                              _isLoadingSummary = false;
                                            });
                                          }
                                        }
                                      },
                                      onUploadReceipt: (feeId) async {
                                        // Find the fee from student summary
                                        final feesByType = _studentFeeSummary!['fees_by_type'] as Map<String, dynamic>;
                                        Map<String, dynamic>? feeData;
                                        for (var feeList in feesByType.values) {
                                          for (var fee in feeList as List) {
                                            if (fee['id'] == feeId) {
                                              feeData = fee as Map<String, dynamic>;
                                              break;
                                            }
                                          }
                                          if (feeData != null) break;
                                        }
                                        
                                        if (feeData == null) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Fee not found')),
                                          );
                                          return;
                                        }
                                        
                                        // Show upload receipt dialog (same as teacher profile photo)
                                        final receiptNumberController = TextEditingController();
                                        Uint8List? receiptBytes;
                                        
                                        final result = await showDialog<Map<String, dynamic>>(
                                          context: context,
                                          builder: (dialogContext) => StatefulBuilder(
                                            builder: (context, setDialogState) => AlertDialog(
                                              title: const Text('Upload Receipt'),
                                              content: SingleChildScrollView(
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    TextField(
                                                      controller: receiptNumberController,
                                                      textCapitalization: TextCapitalization.characters,
                                                      inputFormatters: [UpperCaseTextFormatter()],
                                                      decoration: const InputDecoration(
                                                        labelText: 'Receipt Number *',
                                                        hintText: 'Enter receipt number',
                                                        border: OutlineInputBorder(),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    // Receipt preview/upload area (same style as teacher photo)
                                                    GestureDetector(
                                                      onTap: () async {
                                                        final picker = ImagePicker();
                                                        final picked = await picker.pickImage(
                                                          source: ImageSource.gallery,
                                                        );
                                                        if (picked != null) {
                                                          final bytes = await picked.readAsBytes();
                                                          setDialogState(() {
                                                            receiptBytes = bytes;
                                                          });
                                                        }
                                                      },
                                                      child: Container(
                                                        padding: const EdgeInsets.all(24),
                                                        decoration: BoxDecoration(
                                                          borderRadius: BorderRadius.circular(10),
                                                          border: Border.all(
                                                            color: const Color(0xFF667EEA),
                                                            width: 2,
                                                          ),
                                                          color: const Color(0x1A667EEA),
                                                        ),
                                                        child: Column(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const Icon(Icons.receipt, size: 48, color: Color(0xFF667EEA)),
                                                            const SizedBox(height: 10),
                                                            const Text(
                                                              'Click to upload receipt or drag and drop',
                                                              textAlign: TextAlign.center,
                                                              style: TextStyle(color: Color(0xFF666666)),
                                                            ),
                                                            if (receiptBytes != null) ...[
                                                              const SizedBox(height: 16),
                                                              Image.memory(
                                                                receiptBytes!,
                                                                height: 100,
                                                                fit: BoxFit.contain,
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(context),
                                                  child: const Text('Cancel'),
                                                ),
                                                ElevatedButton(
                                                  onPressed: () {
                                                    if (receiptNumberController.text.trim().isEmpty) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(
                                                          content: Text('Please enter receipt number'),
                                                          backgroundColor: Colors.red,
                                                        ),
                                                      );
                                                      return;
                                                    }
                                                    if (receiptBytes == null) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(
                                                          content: Text('Please select a receipt file'),
                                                          backgroundColor: Colors.red,
                                                        ),
                                                      );
                                                      return;
                                                    }
                                                    Navigator.pop(context, {
                                                      'receipt_number': receiptNumberController.text.trim(),
                                                      'receipt_bytes': receiptBytes,
                                                    });
                                                  },
                                                  child: const Text('Upload'),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                        
                                        if (result != null && result['receipt_bytes'] != null) {
                                          try {
                                        setState(() {
                                              _isLoadingSummary = true;
                                            });
                                            
                                            // Upload receipt via API using multipart/form-data (same as teacher profile)
                                            final uploadUrl = '${Endpoints.fees}${feeId}/upload-receipt/';
                                            final receiptNumber = result['receipt_number'] as String;
                                            final receiptBytes = result['receipt_bytes'] as Uint8List;
                                            
                                            // Prepare additional fields
                                            final additionalFields = <String, String>{
                                              'receipt_number': receiptNumber,
                                            };
                                            
                                            // Upload file using uploadFile method (same as teacher profile photo)
                                            final response = await _apiService.uploadFile(
                                              uploadUrl,
                                              fileBytes: receiptBytes,
                                              fileName: 'receipt_${receiptNumber}_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                              fieldName: 'receipt_file',
                                              additionalFields: additionalFields,
                                            );
                                            
                                            if (response.success) {
                                              // Reload student fee summary
                                              if (_selectedStudentIdForView != null) {
                                                await _loadStudentFeeSummary(_selectedStudentIdForView!);
                                              }
                                              
                                              if (mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Receipt uploaded successfully. If you mark as paid with receipt number "$receiptNumber", the receipt will be automatically linked.'),
                                                    backgroundColor: Colors.green,
                                                    duration: const Duration(seconds: 4),
                                                  ),
                                                );
                                              }
                                            } else {
                                              if (mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Failed to upload receipt: ${response.error ?? "Unknown error"}'),
                                                    backgroundColor: Colors.red,
                                                  ),
                                                );
                                              }
                                            }
                                          } catch (e) {
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text('Error uploading receipt: ${e.toString()}'),
                                                  backgroundColor: Colors.red,
                                                ),
                                              );
                                            }
                                          } finally {
                                            if (mounted) {
                                              setState(() {
                                                _isLoadingSummary = false;
                                              });
                                            }
                                          }
                                        }
                                      },
                                      isLoadingSummary: _isLoadingSummary,
                                      onFeeUpdated: (updatedFeeData) {
                                        print('=== Parent onFeeUpdated callback called ===');
                                        print('Updated fee data received: $updatedFeeData');
                                        
                                        final updatedFee = _parseFeeFromJson(updatedFeeData);
                                        if (updatedFee != null) {
                                          print('Parent updating fee:');
                                          print('  - Fee ID: ${updatedFee.id}');
                                          print('  - Paid Amount: ${updatedFee.paidAmount}');
                                          print('  - Due Amount: ${updatedFee.dueAmount}');
                                          print('  - Payment History Count: ${updatedFee.paymentHistory.length}');
                                          
                                          setState(() {
                                            final index = _allFees.indexWhere((f) => f.id == updatedFee.id);
                                            if (index != -1) {
                                              print('Updating fee at index $index');
                                              print('  - Old paidAmount: ${_allFees[index].paidAmount}');
                                              print('  - Old dueAmount: ${_allFees[index].dueAmount}');
                                              _allFees[index] = updatedFee;
                                              print('  - New paidAmount: ${_allFees[index].paidAmount}');
                                              print('  - New dueAmount: ${_allFees[index].dueAmount}');
                                              _filterFees();
                                            } else {
                                              print('Fee not found in list, adding it');
                                              _allFees.add(updatedFee);
                                              _filterFees();
                                            }
                                          });
                                          
                                          // Force multiple rebuilds to ensure UI updates
                                          Future.microtask(() {
                                            if (mounted) {
                                              setState(() {
                                                print('Force rebuild triggered');
                                              });
                                            }
                                          });
                                          
                                          // Additional rebuild after a short delay
                                          Future.delayed(const Duration(milliseconds: 100), () {
                                            if (mounted) {
                                              setState(() {
                                                print('Delayed rebuild triggered');
                                              });
                                            }
                                          });
                                        } else {
                                          print('Failed to parse updated fee from parent callback');
                                          print('Raw data: $updatedFeeData');
                                        }
                                      },
                                      isLoading: _isLoading,
                                      onEditFee: _handleEditFee,
                                      onDeleteFee: _handleDeleteFee,
                                      onViewFee: _handleViewFee,
                                    ),
                                  ),
                                ],
                              );
                            },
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

  void _handleViewFee(Map<String, dynamic> fee) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.visibility, color: Colors.blue.shade700),
            const SizedBox(width: 10),
            const Text('Fee Details'),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDetailRow('ID', '#${fee['id']}'),
                _buildDetailRow('Fee Type', fee['fee_type']?.toString().replaceAll('-', ' ').toUpperCase() ?? 'N/A'),
                _buildDetailRow('Total Amount', '₹${fee['total_amount']}'),
                _buildDetailRow('Paid Amount', '₹${fee['paid_amount']}'),
                _buildDetailRow('Due Amount', '₹${fee['due_amount']}', color: Colors.orange.shade700),
                _buildDetailRow('Frequency', fee['frequency']?.toString().toUpperCase() ?? 'N/A'),
                _buildDetailRow('Due Date', fee['due_date'] ?? 'N/A'),
                _buildDetailRow('Status', fee['status']?.toString().toUpperCase() ?? 'N/A'),
                _buildDetailRow('Late Fee', '₹${fee['late_fee']}'),
                if (fee['description'] != null && fee['description'].toString().isNotEmpty)
                  _buildDetailRow('Description', fee['description'].toString()),
                const Divider(height: 30),
                _buildDetailRow('Created At', fee['created_at'] != null ? DateFormat('MMM dd, yyyy HH:mm').format(DateTime.parse(fee['created_at'])) : 'N/A'),
                if (fee['updated_at'] != null)
                  _buildDetailRow('Last Updated', DateFormat('MMM dd, yyyy HH:mm').format(DateTime.parse(fee['updated_at']))),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: color != null ? FontWeight.bold : FontWeight.normal,
                color: color ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleEditFee(Map<String, dynamic> fee) async {
    final amountController = TextEditingController(text: fee['total_amount']?.toString());
    final lateFeeController = TextEditingController(text: fee['late_fee']?.toString());
    final descriptionController = TextEditingController(text: fee['description']?.toString());
    String? currentFrequency = fee['frequency'];
    DateTime currentDate = DateTime.tryParse(fee['due_date'] ?? '') ?? DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Fee Record'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(labelText: 'Total Amount (₹)'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: currentFrequency,
                  decoration: const InputDecoration(labelText: 'Frequency'),
                  items: const [
                    DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                    DropdownMenuItem(value: 'quarterly', child: Text('Quarterly')),
                    DropdownMenuItem(value: 'half-yearly', child: Text('Half Yearly')),
                    DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                    DropdownMenuItem(value: 'one-time', child: Text('One Time')),
                  ],
                  onChanged: (val) => setDialogState(() => currentFrequency = val),
                ),
                const SizedBox(height: 10),
                ListTile(
                  title: const Text('Due Date'),
                  subtitle: Text(DateFormat('yyyy-MM-dd').format(currentDate)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: currentDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setDialogState(() => currentDate = picked);
                    }
                  },
                ),
                TextField(
                  controller: lateFeeController,
                  decoration: const InputDecoration(labelText: 'Late Fee (₹)'),
                  keyboardType: TextInputType.number,
                ),
                TextFormField(
                  controller: descriptionController,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [CapitalizeFirstLetterFormatter()],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      setState(() => _isLoading = true);
      try {
        final updateData = {
          'total_amount': amountController.text,
          'late_fee': lateFeeController.text,
          'description': descriptionController.text,
          'frequency': currentFrequency,
          'due_date': DateFormat('yyyy-MM-dd').format(currentDate),
        };

        final response = await _apiService.patch(
          '${Endpoints.fees}${fee['id']}/',
          body: updateData,
        );

        if (response.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fee updated successfully'), backgroundColor: Colors.green),
          );
          _loadFees();
          if (_selectedStudentIdForView != null) {
            _loadStudentFeeSummary(_selectedStudentIdForView!);
          }
        } else {
          throw Exception(response.error ?? 'Failed to update fee');
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleDeleteFee(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Fee Record'),
        content: const Text('Are you sure you want to delete this fee record? This action cannot be undone.'),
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

    if (confirmed == true) {
      setState(() => _isLoading = true);
      try {
        final response = await _apiService.delete('${Endpoints.fees}$id/');
        if (response.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fee record deleted'), backgroundColor: Colors.green),
          );
          _loadFees();
          if (_selectedStudentIdForView != null) {
            _loadStudentFeeSummary(_selectedStudentIdForView!);
          }
        } else {
          throw Exception(response.error ?? 'Failed to delete fee');
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }
}

// Stats Overview Cards
class _StatsOverview extends StatelessWidget {
  final List<FeeRecord> fees;

  const _StatsOverview({required this.fees});

  @override
  Widget build(BuildContext context) {
    // Calculate totals across all fees
    double totalFees = 0.0;
    double totalPaid = 0.0;
    double totalPending = 0.0;
    double collectionRate = 0.0;

    for (var fee in fees) {
      totalFees += fee.totalAmount;
      totalPaid += fee.paidAmount;
      totalPending += fee.dueAmount;
    }

    // Calculate collection rate (percentage of paid vs total)
    if (totalFees > 0) {
      collectionRate = (totalPaid / totalFees) * 100;
    }

    final formatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
    final stats = [
      _StatCard(icon: Icons.account_balance_wallet, iconColor: Colors.amber, label: 'Total Fees', value: formatter.format(totalFees), valueColor: Colors.black87),
      _StatCard(icon: Icons.check_circle, iconColor: Colors.green, label: 'Paid', value: formatter.format(totalPaid), valueColor: Colors.green),
      _StatCard(icon: Icons.pending, iconColor: Colors.red, label: 'Pending', value: formatter.format(totalPending), valueColor: Colors.red),
      _StatCard(icon: Icons.bar_chart, iconColor: Colors.blue, label: 'Collection Rate', value: '${collectionRate.toStringAsFixed(1)}%', valueColor: Colors.blue),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final crossAxisCount = w < 400 ? 1 : w < 600 ? 2 : w < 900 ? 3 : 4;
        final childAspectRatio = w < 400 ? 2.2 : w < 600 ? 1.5 : 1.35;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: w < 400 ? 12 : 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: childAspectRatio,
            children: stats,
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;

  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pad = constraints.maxWidth < 120 ? 6.0 : (constraints.maxWidth < 200 ? 10.0 : 16.0);
        return Container(
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(height: 8),
              if (value.isNotEmpty)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: valueColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (value.isNotEmpty) const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatefulWidget {
  final bool showMenuButton;
  final VoidCallback? onMenuTap;
  final VoidCallback onBackToDashboard;
  final VoidCallback? onLogout;

  const _Header({
    required this.showMenuButton,
    this.onMenuTap,
    required this.onBackToDashboard,
    this.onLogout,
  });

  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  String? _userName;
  String? _userRole;
  String? _userEmail;
  String? _mobile;
  String? _address;
  String? _dob;
  String? _gender;
  String? _profilePhotoUrl;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userRole = prefs.getString('user_role');
      _userEmail = prefs.getString('user_email');
      _mobile = prefs.getString('mobile');
      _address = prefs.getString('address');
      _dob = prefs.getString('date_of_birth');
      _gender = prefs.getString('gender');
      _profilePhotoUrl = prefs.getString('profile_photo_url');
      
      // Construct name from first/last or username
      final firstName = prefs.getString('first_name');
      final lastName = prefs.getString('last_name');
      final username = prefs.getString('username');
      
      if (firstName != null && firstName.isNotEmpty) {
        _userName = '$firstName ${lastName ?? ''}'.trim();
      } else if (username != null && username.isNotEmpty) {
        _userName = username;
      } else if (_userRole == 'financial') {
        _userName = 'Financial Staff';
      }
    });
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    
    if (image != null) {
      // Check file size (5MB limit)
      final bytes = await image.readAsBytes();
      final fileSizeInMB = bytes.length / (1024 * 1024);
      
      if (fileSizeInMB > 5) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.error, color: Colors.orange, size: 28),
                  SizedBox(width: 10),
                  Text('File Too Large'),
                ],
              ),
              content: Text(
                'The selected image is ${fileSizeInMB.toStringAsFixed(2)} MB.\n\n'
                'Please select an image smaller than 5 MB.',
                style: const TextStyle(fontSize: 16),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
        return;
      }
      
      await _uploadImage(image);
    }
  }

  Future<void> _uploadImage(XFile image) async {
    setState(() {
      _isUploading = true;
    });

    try {
      final bytes = await image.readAsBytes();
      final apiService = ApiService();
      
      final response = await apiService.uploadFile(
        '/auth/profile/update/', 
        fileBytes: bytes, 
        fileName: image.name,
        fieldName: 'profile_photo',
        method: 'PUT'
      );

      if (response.success && response.data != null) {
        final profilePhotoUrl = response.data['user']['profile_photo_url'];
        
        if (profilePhotoUrl != null) {
          // Cache the new URL
          final prefs = await SharedPreferences.getInstance();
          
          // Helper to handle relative URLs
          String fullUrl = profilePhotoUrl;
          if (!fullUrl.startsWith('http')) {
             // Basic check, assume it's relative to baseUrl if not absolute
             // In a real app, use Environments or ApiService.baseUrl
             fullUrl = 'http://127.0.0.1:8000$profilePhotoUrl';
          }

          await prefs.setString('profile_photo_url', fullUrl);

          setState(() {
            _profilePhotoUrl = fullUrl;
          });
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Profile photo updated successfully')),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to upload: ${response.error ?? "Unknown error"}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error uploading photo: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  void _showProfileDetails() {
    // Format date of birth if available
    String formattedDob = 'Not provided';
    if (_dob != null && _dob!.isNotEmpty) {
      try {
        final date = DateTime.parse(_dob!);
        formattedDob = DateFormat('MMMM dd, yyyy').format(date);
      } catch (e) {
        formattedDob = _dob!;
      }
    }
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 450,
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                 // Avatar with Camera Icon (Visual Placeholder for "Add Photo")

              Stack(
                children: [
                   GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _profilePhotoUrl == null ? const LinearGradient(
                          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ) : null,
                        image: _profilePhotoUrl != null ? DecorationImage(
                          image: NetworkImage(_profilePhotoUrl!),
                          fit: BoxFit.cover,
                        ) : null,
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 10,
                            offset: Offset(0, 5),
                          )
                        ]
                      ),
                      child: Center(
                        child: _isUploading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : (_profilePhotoUrl == null 
                              ? Text(
                                  _userName?.isNotEmpty == true ? _userName![0].toUpperCase() : 'F',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 40,
                                  ),
                                )
                              : null),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)]
                        ),
                        child: const Icon(Icons.camera_alt, color: Color(0xFF667EEA), size: 18),
                      ),
                    ),
                  ),
                ],
              ),
                const SizedBox(height: 20),
                
                // Name
                Text(
                  _userName ?? 'Financial Staff',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                  ),
                ),
                const SizedBox(height: 8),
                
                // Role Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E7FF),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: const Text(
                    'Financial Manager',
                    style: TextStyle(
                      color: Color(0xFF4F46E5),
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                
                // Details Grid
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Column(
                    children: [
                      _buildDetailItem(Icons.email_outlined, 'Email', _userEmail ?? 'Not available'),
                      const Divider(height: 24),
                      if (_mobile != null && _mobile!.isNotEmpty) ...[
                        _buildDetailItem(Icons.phone_outlined, 'Phone', _mobile!),
                        const Divider(height: 24),
                      ],
                      _buildDetailItem(Icons.cake_outlined, 'Date of Birth', formattedDob),
                      const Divider(height: 24),
                      if (_gender != null && _gender!.isNotEmpty) ...[
                        _buildDetailItem(
                          _gender!.toLowerCase() == 'male' ? Icons.male : 
                          _gender!.toLowerCase() == 'female' ? Icons.female : Icons.person_outline,
                          'Gender',
                          _gender!.toUpperCase(),
                        ),
                        const Divider(height: 24),
                      ],
                      if (_address != null && _address!.isNotEmpty) ...[
                        _buildDetailItem(Icons.location_on_outlined, 'Address', _address!),
                        const Divider(height: 24),
                      ],
                       _buildDetailItem(Icons.admin_panel_settings_outlined, 'Access Level', 'Financial Portal'),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // Change Password Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _showChangePasswordDialog,
                    icon: const Icon(Icons.lock, size: 20),
                    label: const Text('Change Password', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667EEA),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                      shadowColor: const Color(0xFF667EEA).withValues(alpha: 0.4),
                    ),
                  ),
                ),
                
                const SizedBox(height: 12),
                
                // Close Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF667EEA),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      side: const BorderSide(color: Color(0xFF667EEA), width: 2),
                    ),
                    child: const Text('Close', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _validatePasswordStrength(String password) {
    if (password.length < 8) {
      return 'Password must be at least 8 characters long';
    }
    if (!password.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter (A-Z)';
    }
    if (!password.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter (a-z)';
    }
    if (!password.contains(RegExp(r'[0-9]'))) {
      return 'Password must contain at least one number (0-9)';
    }
    if (!password.contains(RegExp(r'[@#$%&*!^()_+=\-\[\]{}|;:,.<>?/~`]'))) {
      return 'Password must contain at least one special character (@, #, \$, %, &, etc.)';
    }
    return null;
  }

  void _showChangePasswordDialog() {
    final oldPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (sbContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Change Password',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter your current password and choose a new one',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: oldPasswordController,
                  obscureText: obscureOld,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(obscureOld ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureOld = !obscureOld),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPasswordController,
                  obscureText: obscureNew,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirm,
                  enabled: !isLoading,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(
                      icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      if (oldPasswordController.text.isEmpty) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('Please enter your current password'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      
                      // Password strength validation
                      final passwordError = _validatePasswordStrength(newPasswordController.text);
                      if (passwordError != null) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Weak Password'),
                            content: Text(passwordError),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      
                      if (newPasswordController.text != confirmPasswordController.text) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('Passwords do not match'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }

                      if (oldPasswordController.text == newPasswordController.text) {
                        if (!mounted) return;
                        showDialog(
                          context: sbContext,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Validation Error'),
                            content: const Text('New password must be different from current password.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isLoading = true);

                      final authService = AuthService();
                      final result = await authService.changePassword(
                        oldPassword: oldPasswordController.text,
                        newPassword: newPasswordController.text,
                      );

                      setDialogState(() => isLoading = false);

                      if (sbContext.mounted) {
                        Navigator.pop(sbContext);
                        if (result['success']) {
                          // Close profile dialog first
                          if (this.context.mounted) {
                            Navigator.pop(this.context);
                          }
                          
                          // Show success message
                          if (this.context.mounted) {
                            showDialog(
                              context: this.context,
                              barrierDismissible: false,
                              builder: (successCtx) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.check_circle, color: Colors.green, size: 60),
                                    const SizedBox(height: 20),
                                    const Text(
                                      'Success',
                                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('Password changed successfully! Logging out...'),
                                  ],
                                ),
                              ),
                            );
                            
                            // Capture root navigator before delay (context invalid after async gap)
                            final rootNav = Navigator.of(this.context, rootNavigator: true);
                            Future.delayed(const Duration(seconds: 2), () async {
                              await AuthService().logout();
                              rootNav.pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const main_login.LoginScreen(),
                                ),
                                (_) => false,
                              );
                            });
                          }
                        } else {
                          if (!mounted) return;
                          showDialog(
                            context: this.context,
                            builder: (ctx) => AlertDialog(
                              title: const Row(
                                children: [
                                  Icon(Icons.error, color: Colors.red, size: 28),
                                  SizedBox(width: 10),
                                  Text('Error'),
                                ],
                              ),
                              content: Text(result['message'] ?? 'Failed to change password'),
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
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667EEA),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(120, 45),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text('Change Password'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [BoxShadow(color: Colors.grey.withValues(alpha: 0.1), blurRadius: 4, offset:const Offset(0, 2))],
          ),
          child: Icon(icon, color: const Color(0xFF667EEA), size: 22),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF333333),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isFinancial = _userRole == 'financial';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Builder(
        builder: (context) {
          final narrow = MediaQuery.sizeOf(context).width < 500;
          return Row(
            children: [
              if (widget.showMenuButton)
                IconButton(
                  onPressed: widget.onMenuTap,
                  icon: const Icon(Icons.menu, color: Colors.black87),
                ),
              Expanded(
                child: Text(
                  'Fees',
                  style: TextStyle(
                    fontSize: narrow ? 20 : 28,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (narrow)
                    SchoolProfileHeader(apiService: ApiService(), compact: true)
                  else
                    SchoolProfileHeader(apiService: ApiService()),
                  if (narrow) const SizedBox(width: 4),
                  if (narrow) ...[
                    IconButton(
                      onPressed: widget.onLogout,
                      icon: const Icon(Icons.logout, color: Color(0xFFDC3545)),
                      tooltip: 'Logout',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFDC3545).withValues(alpha: 0.15),
                      ),
                    ),
                    if (!isFinancial) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: widget.onBackToDashboard,
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Back to Dashboard',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF6C757D).withValues(alpha: 0.15),
                        ),
                      ),
                    ],
                  ] else ...[
                    const SizedBox(width: 15),
                    ElevatedButton(
                      onPressed: widget.onLogout,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC3545),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 2,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.logout, color: Colors.white),
                          SizedBox(width: 8),
                          Text('Logout'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 15),
                    if (isFinancial)
                      _buildUserProfile()
                    else
                      ElevatedButton(
                        onPressed: widget.onBackToDashboard,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6C757D),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 2,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_back, color: Colors.white),
                            SizedBox(width: 8),
                            Text('Back to Dashboard'),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildUserProfile() {
    final initials = _userName?.isNotEmpty == true ? _userName![0].toUpperCase() : 'F';
    
    return InkWell(
      onTap: _showProfileDetails,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: _profilePhotoUrl == null ? const LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ) : null,
                image: _profilePhotoUrl != null ? DecorationImage(
                  image: NetworkImage(_profilePhotoUrl!),
                  fit: BoxFit.cover,
                ) : null,
              ),
              child: _profilePhotoUrl == null ? Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ) : null,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _userName ?? 'Financial Staff',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
                 const Text(
                  'Financial Portal',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

class _AddFeeSection extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController studentIdController;
  final TextEditingController studentNameController;
  final TextEditingController classController;
  final TextEditingController sectionController;
  final String? selectedSection;
  final ValueChanged<String?> onSectionChanged;
  final bool studentDataFetched; // when true, name/class/section are read-only
  final TextEditingController totalAmountController;
  final TextEditingController lateFeeController;
  final TextEditingController descriptionController;
  final VoidCallback onStudentIdChanged;
  final String? feeType;
  final ValueChanged<String?> onFeeTypeChanged;
  final String? frequency;
  final ValueChanged<String?> onFrequencyChanged;
  final DateTime? dueDate;
  final VoidCallback onPickDueDate;
  final Future<void> Function() onSubmit;
  final bool isSubmitting;

  const _AddFeeSection({
    required this.formKey,
    required this.studentIdController,
    required this.studentNameController,
    required this.classController,
    required this.sectionController,
    required this.selectedSection,
    required this.onSectionChanged,
    required this.studentDataFetched,
    required this.totalAmountController,
    required this.lateFeeController,
    required this.descriptionController,
    required this.onStudentIdChanged,
    required this.feeType,
    required this.onFeeTypeChanged,
    required this.frequency,
    required this.onFrequencyChanged,
    required this.dueDate,
    required this.onPickDueDate,
    required this.onSubmit,
    required this.isSubmitting,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(15),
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
                  'Add Fee Structure',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: studentIdController,
                    decoration: InputDecoration(
                      labelText: 'Student ID *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.badge),
                      suffixIcon: Container(
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF667EEA),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.search, color: Colors.white, size: 20),
                        onPressed: onStudentIdChanged,
                          tooltip: 'Search Student',
                      ),
                    ),
                    ),
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [UpperCaseTextFormatter()],
                    // Removed auto-fetch - only search on button click
                    validator: (value) =>
                        value?.isEmpty ?? true ? 'Please enter student ID' : null,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: TextFormField(
                    controller: studentNameController,
                    decoration: InputDecoration(
                      labelText: 'Student Name *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.person),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                    ),
                    readOnly: true,
                    validator: (value) => 
                        value == null || value.trim().isEmpty ? 'Please search for a student first' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: classController.text.isEmpty ? null : [
                      'Nursery', 'LKG', 'UKG',
                      'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
                      'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
                      'Class 11', 'Class 12'
                    ].contains(classController.text) ? classController.text : null,
                    decoration: InputDecoration(
                      labelText: 'Class *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.class_),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                    ),
                    items: [
                      'Nursery', 'LKG', 'UKG',
                      'Class 1', 'Class 2', 'Class 3', 'Class 4', 'Class 5',
                      'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
                      'Class 11', 'Class 12'
                    ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: studentDataFetched ? null : (v) => classController.text = v ?? '',
                    validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: sectionController,
              decoration: InputDecoration(
                labelText: 'Section *',
                hintText: 'e.g. A, B, LOTUS',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.class_outlined),
                filled: true,
                fillColor: studentDataFetched ? Colors.grey.shade100 : Colors.grey.shade50,
              ),
              readOnly: studentDataFetched,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                UpperCaseTextFormatter(),
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
              ],
              onChanged: studentDataFetched ? null : (v) => onSectionChanged(v.trim().toUpperCase()),
              validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: feeType,
                    decoration: InputDecoration(
                      labelText: 'Fee Type *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'tuition', child: Text('Tuition')),
                      DropdownMenuItem(value: 'transport', child: Text('Transport')),
                      DropdownMenuItem(value: 'library', child: Text('Library')),
                      DropdownMenuItem(value: 'laboratory', child: Text('Laboratory')),
                      DropdownMenuItem(value: 'sports', child: Text('Sports')),
                      DropdownMenuItem(value: 'examination', child: Text('Examination')),
                      DropdownMenuItem(value: 'hostel', child: Text('Hostel')),
                      DropdownMenuItem(value: 'uniform', child: Text('Uniform')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: onFeeTypeChanged,
                    validator: (value) =>
                        value == null ? 'Please select fee type' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: totalAmountController,
                    decoration: InputDecoration(
                      labelText: 'Total Amount (₹) *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.account_balance_wallet),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter total amount';
                      }
                      final amount = double.tryParse(value);
                      if (amount == null || amount <= 0) {
                        return 'Enter a valid positive amount';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: frequency,
                    decoration: InputDecoration(
                      labelText: 'Frequency *',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                      DropdownMenuItem(value: 'quarterly', child: Text('Quarterly')),
                      DropdownMenuItem(value: 'half-yearly', child: Text('Half Yearly')),
                      DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                      DropdownMenuItem(value: 'one-time', child: Text('One Time')),
                    ],
                    onChanged: onFrequencyChanged,
                    validator: (value) =>
                        value == null ? 'Please select frequency' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: FormField<DateTime>(
                    key: ValueKey(dueDate),
                    initialValue: dueDate,
                    validator: (value) => value == null ? 'Select due date' : null,
                    builder: (FormFieldState<DateTime> state) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () async {
                              onPickDueDate();
                              // Since onPickDueDate is a callback that updates state in parent,
                              // we need to wait for it or just let the build cycle handle it.
                              // Actually, the FormField needs to be notified.
                              // Since this is a stateless widget, it relies on the parent's 'dueDate' passing down.
                              // But FormFieldState has its own internal state.
                            },
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Due Date *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: state.hasError ? Colors.red : Colors.grey.shade400,
                                  ),
                                ),
                                suffixIcon: const Icon(Icons.calendar_today),
                                errorText: state.errorText,
                              ),
                              child: Text(
                                dueDate == null
                                    ? 'Select date'
                                    : DateFormat('yyyy-MM-dd').format(dueDate!),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: TextFormField(
                    controller: lateFeeController,
                    decoration: InputDecoration(
                      labelText: 'Late Fee (₹)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value != null && value.isNotEmpty) {
                        final amount = double.tryParse(value);
                        if (amount == null || amount < 0) {
                          return 'Enter a valid amount';
                        }
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [CapitalizeFirstLetterFormatter()],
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
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Add Fee Structure'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Content below search: loading, one summary card, one-per-student list, or empty message.
class _SearchResultContent extends StatelessWidget {
  final bool isLoadingSummary;
  final Map<String, dynamic>? studentFeeSummary;
  final List<FeeRecord> fees;
  final Map<String, bool> expandedFeeTypes;
  final Function(String) onToggleFeeType;
  final Function(int) onMarkAsPaid;
  final Function(int) onUploadReceipt;
  final Function(Map<String, dynamic>) onEditFee;
  final Function(int) onDeleteFee;
  final Function(Map<String, dynamic>) onViewFee;
  final ValueChanged<String> onSearchChanged;

  const _SearchResultContent({
    required this.isLoadingSummary,
    this.studentFeeSummary,
    required this.fees,
    required this.expandedFeeTypes,
    required this.onToggleFeeType,
    required this.onMarkAsPaid,
    required this.onUploadReceipt,
    required this.onEditFee,
    required this.onDeleteFee,
    required this.onViewFee,
    required this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoadingSummary) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (studentFeeSummary != null) {
      return Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: (MediaQuery.of(context).size.width - 200) * 0.75,
          child: _StudentFeeDetailCard(
            summary: studentFeeSummary!,
            expandedFeeTypes: expandedFeeTypes,
            onToggleFeeType: onToggleFeeType,
            onMarkAsPaid: onMarkAsPaid,
            onUploadReceipt: onUploadReceipt,
            onEditFee: onEditFee,
            onDeleteFee: onDeleteFee,
            onViewFee: onViewFee,
          ),
        ),
      );
    }
    if (fees.isNotEmpty) {
      return _buildOneCardPerStudent(context, fees, onSearchChanged);
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'No student data found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your filters',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Builds one stat card per student (groups fee records by student so the same student is not shown twice).
/// Uses a single key per student: name + class + section (normalized) so we always get exactly one card per student.
Widget _buildOneCardPerStudent(
  BuildContext context,
  List<FeeRecord> fees,
  ValueChanged<String> onSearchChanged,
) {
  final Map<String, List<FeeRecord>> byStudent = {};
  for (final fee in fees) {
    // Single key per student so count is always one per student (same name+class+section = one card)
    final key = '${(fee.studentName).trim().toLowerCase()}|${(fee.applyingClass).trim().toLowerCase()}|${(fee.section).trim().toLowerCase()}';
    byStudent.putIfAbsent(key, () => []).add(fee);
  }
  final entries = byStudent.entries.toList();
  return Container(
    constraints: const BoxConstraints(maxHeight: 600),
    child: ListView.builder(
      shrinkWrap: true,
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final list = entries[index].value;
        final first = list.first;
        final totalDue = list.fold<double>(0, (s, f) => s + f.dueAmount);
        final isPaid = totalDue == 0;
        return Card(
          elevation: 2,
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            horizontalTitleGap: 16,
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF667EEA).withValues(alpha: 0.1),
              child: Text(
                first.studentName.isNotEmpty ? first.studentName[0].toUpperCase() : '?',
                style: const TextStyle(color: Color(0xFF667EEA), fontWeight: FontWeight.bold),
              ),
            ),
            title: Text(
              first.studentName,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.class_, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        '${first.applyingClass}  •  Section ${first.section}',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.attach_money, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'Due: ₹${totalDue.toStringAsFixed(0)}',
                        style: TextStyle(
                          color: totalDue > 0 ? Colors.red[700] : Colors.green[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isPaid
                    ? Colors.green.withValues(alpha: 0.1)
                    : Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isPaid
                      ? Colors.green.withValues(alpha: 0.5)
                      : Colors.orange.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                isPaid ? 'PAID' : 'PENDING',
                style: TextStyle(
                  color: isPaid ? Colors.green : Colors.orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            onTap: () {
              onSearchChanged(first.studentId ?? first.studentName);
            },
          ),
        );
      },
    ),
  );
}

class _SearchFilterSection extends StatelessWidget {
  final String searchQuery;
  final TextEditingController searchController;
  final String? selectedClass;
  final String? selectedSection;
  final List<String> classOptions;
  final List<String> sectionOptions;
  final ValueChanged<String?> onClassChanged;
  final ValueChanged<String?> onSectionChanged;
  final ValueChanged<String> onSearchChanged;
  final List<FeeRecord> fees;
  final ValueChanged<FeeRecord> onMarkPaid;
  final Function(Map<String, dynamic>) onFeeUpdated;
  final bool isLoading;
  // New parameters for stat card
  final Map<String, dynamic>? studentFeeSummary;
  final Map<String, bool> expandedFeeTypes;
  final Function(String) onToggleFeeType;
  final Function(int) onMarkAsPaid;
  final Function(int) onUploadReceipt;
  final bool isLoadingSummary;
  final Function(Map<String, dynamic>) onEditFee;
  final Function(int) onDeleteFee;
  final Function(Map<String, dynamic>) onViewFee;

  const _SearchFilterSection({
    required this.searchQuery,
    required this.searchController,
    required this.selectedClass,
    required this.selectedSection,
    required this.classOptions,
    required this.sectionOptions,
    required this.onClassChanged,
    required this.onSectionChanged,
    required this.onSearchChanged,
    required this.fees,
    required this.onMarkPaid,
    required this.onFeeUpdated,
    required this.isLoading,
    this.studentFeeSummary,
    required this.expandedFeeTypes,
    required this.onToggleFeeType,
    required this.onMarkAsPaid,
    required this.onUploadReceipt,
    required this.isLoadingSummary,
    required this.onEditFee,
    required this.onDeleteFee,
    required this.onViewFee,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(15),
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
                'Search',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 500;
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by name or student ID...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        final query = searchController.text.trim();
                        if (query.isNotEmpty) {
                          onSearchChanged(query);
                        } else {
                          onSearchChanged('');
                        }
                      },
                      icon: const Icon(Icons.search),
                      label: const Text('Search'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF667EEA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by name or student ID...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      final query = searchController.text.trim();
                      if (query.isNotEmpty) {
                        onSearchChanged(query);
                      } else {
                        onSearchChanged('');
                      }
                    },
                    icon: const Icon(Icons.search),
                    label: const Text('Search'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667EEA),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedClass,
                  decoration: InputDecoration(
                    labelText: 'Filter by Class',
                    prefixIcon: const Icon(Icons.class_),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  items: [
                    const DropdownMenuItem<String>(value: null, child: Text('All Classes')),
                    ...classOptions.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: onClassChanged,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedSection,
                  decoration: InputDecoration(
                    labelText: 'Filter by Section',
                    prefixIcon: const Icon(Icons.group),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  items: [
                    const DropdownMenuItem<String>(value: null, child: Text('All Sections')),
                    ...sectionOptions.map((s) => DropdownMenuItem(value: s, child: Text(s))),
                  ],
                  onChanged: onSectionChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Show stat card if student summary is available, otherwise show fee list (one card per student)
          _SearchResultContent(
            isLoadingSummary: isLoadingSummary,
            studentFeeSummary: studentFeeSummary,
            fees: fees,
            expandedFeeTypes: expandedFeeTypes,
            onToggleFeeType: onToggleFeeType,
            onMarkAsPaid: onMarkAsPaid,
            onUploadReceipt: onUploadReceipt,
            onEditFee: onEditFee,
            onDeleteFee: onDeleteFee,
            onViewFee: onViewFee,
            onSearchChanged: onSearchChanged,
          ),
        ],
      ),
    );
  }
}

// Removed _FeeCard and _FeeCardState classes - using only _StudentFeeDetailCard now

// New widget for student search
class _StudentSearchSection extends StatelessWidget {
  final TextEditingController studentIdController;
  final Function(String) onSearch;

  const _StudentSearchSection({
    required this.studentIdController,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: studentIdController,
              decoration: InputDecoration(
                labelText: 'Enter Student ID',
                hintText: 'e.g., STUD-001',
                prefixIcon: const Icon(Icons.badge),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 15),
          ElevatedButton.icon(
            onPressed: () => onSearch(studentIdController.text.trim()),
            icon: const Icon(Icons.search),
            label: const Text('Search'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF667EEA),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// New widget for student fee detail card (matches image design)
class _StudentFeeDetailCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  final Map<String, bool> expandedFeeTypes;
  final Function(String) onToggleFeeType;
  final Function(int) onMarkAsPaid;
  final Function(int) onUploadReceipt;
  final Function(Map<String, dynamic>) onEditFee;
  final Function(int) onDeleteFee;
  final Function(Map<String, dynamic>) onViewFee;

  const _StudentFeeDetailCard({
    required this.summary,
    required this.expandedFeeTypes,
    required this.onToggleFeeType,
    required this.onMarkAsPaid,
    required this.onUploadReceipt,
    required this.onEditFee,
    required this.onDeleteFee,
    required this.onViewFee,
  });

  Color _getPaymentStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'FULLY PAID':
        return Colors.green;
      case 'PARTIALLY PAID':
        return Colors.orange;
      case 'NOT PAID':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = summary['student'] as Map<String, dynamic>;
    final summaryData = summary['summary'] as Map<String, dynamic>;
    final feesByType = summary['fees_by_type'] as Map<String, dynamic>;
    final paymentHistory = summary['payment_history'] as List<dynamic>;

    final paymentStatus = summaryData['payment_status'] as String;
    final statusColor = _getPaymentStatusColor(paymentStatus);

    final maxH = MediaQuery.of(context).size.height * 0.85;
    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StudentHeaderSection(
            student: student,
            paymentStatus: paymentStatus,
            statusColor: statusColor,
          ),
          const SizedBox(height: 20),
          
          // Summary Boxes (Fixed - not scrollable)
          _SummaryBoxesSection(summary: summaryData),
          const SizedBox(height: 20),
          
          // Scrollable Fee Types Section
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Fee Types (Collapsible sections)
                  ...feesByType.entries.map((entry) {
                    final feeType = entry.key;
                    final fees = entry.value as List<dynamic>;
                    final isExpanded = expandedFeeTypes[feeType] ?? true;
                    
                    return _FeeTypeSection(
                      feeType: feeType,
                      fees: fees,
                      isExpanded: isExpanded,
                      onToggle: () => onToggleFeeType(feeType),
                      onMarkAsPaid: onMarkAsPaid,
                      onUploadReceipt: onUploadReceipt,
                      onEditFee: onEditFee,
                      onDeleteFee: onDeleteFee,
                      onViewFee: onViewFee,
                    );
                  }).toList(),
                  
                  const SizedBox(height: 20),
                  
                  // Payment History Table
                  _PaymentHistoryTable(paymentHistory: paymentHistory),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Student Header Section (Fixed)
class _StudentHeaderSection extends StatelessWidget {
  final Map<String, dynamic> student;
  final String paymentStatus;
  final Color statusColor;

  const _StudentHeaderSection({
    required this.student,
    required this.paymentStatus,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 500;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    student['student_name'] ?? 'Unknown',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _InfoChip(
                        icon: Icons.badge,
                        label: 'ID: ${student['student_id'] ?? 'N/A'}',
                      ),
                      _InfoChip(
                        icon: Icons.class_,
                        label: 'Class: ${student['applying_class'] ?? 'N/A'}',
                      ),
                      _InfoChip(
                        icon: Icons.grade,
                        label: 'Section: ${student['section'] ?? 'N/A'}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!narrow) const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                paymentStatus,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SourceChip extends StatelessWidget {
  final String source;

  const _SourceChip({required this.source});

  @override
  Widget build(BuildContext context) {
    final isPortal = source == 'portal';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isPortal ? Colors.purple.withValues(alpha: 0.1) : Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isPortal ? Colors.purple.withValues(alpha: 0.3) : Colors.blue.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        source.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isPortal ? Colors.purple : Colors.blue,
        ),
      ),
    );
  }
}

// Summary Boxes Section
class _SummaryBoxesSection extends StatelessWidget {
  final Map<String, dynamic> summary;

  const _SummaryBoxesSection({required this.summary});

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
    final nextDueDate = summary['next_due_date'] != null
        ? DateFormat('MMMM dd, yyyy').format(DateTime.parse(summary['next_due_date']))
        : 'N/A';

    // Parse values safely - handle both string and num types
    double parseAmount(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) {
        return double.tryParse(value) ?? 0.0;
      }
      return 0.0;
    }

    final totalPayable = parseAmount(summary['total_payable']);
    final totalPaid = parseAmount(summary['total_paid']);
    final totalDue = parseAmount(summary['total_due']);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w < 600) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SummaryBox(
                      label: 'Total Payable',
                      value: formatter.format(totalPayable),
                      color: Colors.green,
                      icon: Icons.account_balance_wallet,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryBox(
                      label: 'Total Paid',
                      value: formatter.format(totalPaid),
                      color: Colors.green,
                      icon: Icons.check_circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SummaryBox(
                      label: 'Due',
                      value: formatter.format(totalDue),
                      color: Colors.orange,
                      icon: Icons.pending,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryBox(
                      label: 'Next Due Date',
                      value: nextDueDate,
                      color: Colors.blue,
                      icon: Icons.calendar_today,
                    ),
                  ),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: _SummaryBox(
                label: 'Total Payable',
                value: formatter.format(totalPayable),
                color: Colors.green,
                icon: Icons.account_balance_wallet,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryBox(
                label: 'Total Paid',
                value: formatter.format(totalPaid),
                color: Colors.green,
                icon: Icons.check_circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryBox(
                label: 'Due',
                value: formatter.format(totalDue),
                color: Colors.orange,
                icon: Icons.pending,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SummaryBox(
                label: 'Next Due Date',
                value: nextDueDate,
                color: Colors.blue,
                icon: Icons.calendar_today,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _SummaryBox({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// Fee Type Section (Collapsible)
class _FeeTypeSection extends StatelessWidget {
  final String feeType;
  final List<dynamic> fees;
  final bool isExpanded;
  final VoidCallback onToggle;
  final Function(int) onMarkAsPaid;
  final Function(int) onUploadReceipt;
  final Function(Map<String, dynamic>) onEditFee;
  final Function(int) onDeleteFee;
  final Function(Map<String, dynamic>) onViewFee;

  const _FeeTypeSection({
    required this.feeType,
    required this.fees,
    required this.isExpanded,
    required this.onToggle,
    required this.onMarkAsPaid,
    required this.onUploadReceipt,
    required this.onEditFee,
    required this.onDeleteFee,
    required this.onViewFee,
  });

  Color _getFeeTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'examination':
        return Colors.blue;
      case 'transport':
        return Colors.orange;
      case 'tuition':
        return Colors.green;
      case 'library':
        return Colors.purple;
      case 'laboratory':
        return Colors.red;
      case 'sports':
        return Colors.amber;
      case 'hostel':
        return Colors.brown;
      case 'uniform':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  IconData _getFeeTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'examination':
        return Icons.assignment;
      case 'transport':
        return Icons.directions_bus;
      case 'tuition':
        return Icons.school;
      case 'library':
        return Icons.library_books;
      case 'laboratory':
        return Icons.science;
      case 'sports':
        return Icons.sports;
      case 'hostel':
        return Icons.home;
      case 'uniform':
        return Icons.checkroom;
      default:
        return Icons.receipt;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (fees.isEmpty) return const SizedBox.shrink();
    
    final fee = fees.first as Map<String, dynamic>;
    
    // Safe parsing for amounts - handle both string and num types
    double parseAmount(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) {
        return double.tryParse(value) ?? 0.0;
      }
      return 0.0;
    }
    
    final totalAmount = parseAmount(fee['total_amount']);
    final paidAmount = parseAmount(fee['paid_amount']);
    final dueAmount = parseAmount(fee['due_amount']);
    final status = fee['status'] as String? ?? 'pending';
    final isPaid = status == 'paid' || dueAmount == 0;
    
    final feeTypeColor = _getFeeTypeColor(feeType);
    final feeTypeIcon = _getFeeTypeIcon(feeType);
    final feeTypeLabel = feeType.replaceAll('-', ' ').toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Header (always visible) - collapsible
          InkWell(
            onTap: onToggle,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: feeTypeColor.withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  Icon(feeTypeIcon, color: feeTypeColor, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          feeTypeLabel,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: feeTypeColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SourceChip(source: fee['source'] ?? 'management'),
                      ],
                    ),
                  ),
                  // Show summary in header: Total: ₹X Paid: ₹Y Due: ₹Z (with proper spacing and clear headings)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Total: ₹${totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        'Paid: ₹${paidAmount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: paidAmount > 0 ? Colors.green.shade700 : Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        'Due: ₹${dueAmount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: dueAmount > 0 ? Colors.orange.shade700 : Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  if (isPaid)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'PAID',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
          ),
          // Content (expandable)
          if (isExpanded)
            Builder(
              builder: (context) {
                // Safe parsing for late_fee
                final lateFee = parseAmount(fee['late_fee']);
                final lateFeeValue = lateFee > 0
                    ? '₹${lateFee.toStringAsFixed(0)}'
                    : (isPaid ? 'Paid' : '₹0');
                
                return Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FeeDetailRow(label: 'Total:', value: '₹${totalAmount.toStringAsFixed(2)}'),
                      _FeeDetailRow(label: 'Paid:', value: '₹${paidAmount.toStringAsFixed(2)}'),
                      _FeeDetailRow(
                        label: 'Due:',
                        value: '₹${dueAmount.toStringAsFixed(2)}',
                        valueColor: dueAmount > 0 ? Colors.orange : Colors.grey,
                      ),
                      _FeeDetailRow(
                        label: 'Due Date:',
                        value: fee['due_date'] != null
                            ? DateFormat('MMMM dd, yyyy').format(DateTime.parse(fee['due_date']))
                            : 'N/A',
                      ),
                      _FeeDetailRow(
                        label: 'Frequency:',
                        value: (fee['frequency'] as String? ?? '').replaceAll('-', ' ').toUpperCase(),
                      ),
                      _FeeDetailRow(
                        label: 'Late Fee:',
                        value: lateFeeValue,
                      ),
                      if (fee['description'] != null && fee['description'].toString().isNotEmpty)
                        _FeeDetailRow(
                          label: 'Description:',
                          value: fee['description'].toString(),
                        ),
                      _FeeDetailRow(
                        label: 'Source:',
                        value: fee['source'] == 'portal' ? 'Student Portal Fee' : 'Management Allocated',
                        valueColor: fee['source'] == 'portal' ? Colors.purple : Colors.blue,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: fee['source'] == 'portal' ? null : () => onUploadReceipt(fee['id'] as int),
                              icon: const Icon(Icons.cloud_upload),
                              label: const Text('Upload Receipt'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.blue,
                                side: const BorderSide(color: Colors.blue),
                                disabledForegroundColor: Colors.grey.shade400,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: (isPaid || fee['source'] == 'portal') ? null : () => onMarkAsPaid(fee['id'] as int),
                              icon: Icon(isPaid ? Icons.check_circle : Icons.payment),
                              label: Text(isPaid ? 'Paid' : 'Mark as Paid'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: Colors.grey.shade300,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            icon: const Icon(Icons.visibility, color: Colors.blue),
                            onPressed: () => onViewFee(fee),
                            tooltip: 'View Details',
                          ),
                          IconButton(
                            icon: Icon(Icons.edit, color: fee['source'] == 'portal' ? Colors.grey : Colors.orange),
                            onPressed: fee['source'] == 'portal' ? null : () => onEditFee(fee),
                            tooltip: fee['source'] == 'portal' ? 'Portal fees cannot be edited here' : 'Edit Fee',
                          ),
                          IconButton(
                            icon: Icon(Icons.delete, color: fee['source'] == 'portal' ? Colors.grey : Colors.red),
                            onPressed: fee['source'] == 'portal' ? null : () => onDeleteFee(fee['id'] as int),
                            tooltip: fee['source'] == 'portal' ? 'Portal fees cannot be deleted here' : 'Delete Fee',
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FeeDetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _FeeDetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: valueColor ?? Colors.black87,
                fontWeight: valueColor != null ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Payment History Table
class _PaymentHistoryTable extends StatelessWidget {
  final List<dynamic> paymentHistory;

  const _PaymentHistoryTable({required this.paymentHistory});

  @override
  Widget build(BuildContext context) {
    if (paymentHistory.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Complete Payment History',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(1.5),
              1: FlexColumnWidth(1.5),
              2: FlexColumnWidth(1.2),
              3: FlexColumnWidth(1.2),
              4: FlexColumnWidth(1.2),
              5: FlexColumnWidth(1),
              6: FlexColumnWidth(1),
            },
            children: [
              // Header row
              TableRow(
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                ),
                children: const [
                  _TableHeaderCell('Date'),
                  _TableHeaderCell('Fee Type'),
                  _TableHeaderCell('Amount'),
                  _TableHeaderCell('Receipt No.'),
                  _TableHeaderCell('View Receipt'),
                  _TableHeaderCell('Source'),
                  _TableHeaderCell('Status'),
                ],
              ),
              // Data rows
              ...paymentHistory.map((payment) {
                final date = payment['payment_date'] != null
                    ? DateFormat('MMM dd, yyyy').format(DateTime.parse(payment['payment_date']))
                    : 'N/A';
                final feeType = (payment['fee_type'] as String? ?? '').replaceAll('-', ' ').toUpperCase();
                // Safe parsing for payment_amount
                double parseAmount(dynamic value) {
                  if (value == null) return 0.0;
                  if (value is num) return value.toDouble();
                  if (value is String) {
                    return double.tryParse(value) ?? 0.0;
                  }
                  return 0.0;
                }
                final amount = '₹${parseAmount(payment['payment_amount']).toStringAsFixed(2)}';
                final receiptNo = payment['receipt_number']?.toString() ?? 'N/A';
                final uploadReceipt = payment['upload_receipt']?.toString();

                return TableRow(
                  children: [
                    _TableCell(date),
                    _TableCell(feeType),
                    _TableCell(amount),
                    _TableCell(receiptNo),
                    _TableCell(
                      (receiptNo != 'N/A' && uploadReceipt != null && uploadReceipt.isNotEmpty) 
                        ? 'View Receipt' 
                        : '-',
                      isLink: (receiptNo != 'N/A' && uploadReceipt != null && uploadReceipt.isNotEmpty),
                      receiptPath: uploadReceipt,
                      receiptNumber: receiptNo,
                    ),
                    _TableCell(
                      payment['source'] == 'portal' ? 'Portal' : 'Mgmt',
                      statusColor: payment['source'] == 'portal' ? Colors.purple : Colors.blue,
                    ),
                    _TableCell(
                      'Paid',
                      statusColor: Colors.green,
                    ),
                  ],
                );
              }).toList(),
            ],
          ),
        ),
      ],
    );
  }
}

class _TableHeaderCell extends StatelessWidget {
  final String text;

  const _TableHeaderCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
      ),
    );
  }
}

// Helper function to convert relative media path to full URL
String _buildReceiptImageUrl(String? receiptPath) {
  if (receiptPath == null || receiptPath.isEmpty) {
    return '';
  }
  
  // If already a full URL, return as is
  if (receiptPath.startsWith('http://') || receiptPath.startsWith('https://')) {
    return receiptPath;
  }
  
  // If it's a relative path starting with /media/, construct full URL
  if (receiptPath.startsWith('/media/')) {
    // Extract base URL from Endpoints.baseUrl (e.g., 'http://localhost:8000' from 'http://localhost:8000/api')
    final baseUrlParts = Endpoints.baseUrl.split('/api');
    final baseDomain = baseUrlParts[0]; // Gets 'http://localhost:8000'
    return '$baseDomain$receiptPath';
  }
  
  // If it doesn't start with /, assume it's relative and prepend /media/
  if (!receiptPath.startsWith('/')) {
    final baseUrlParts = Endpoints.baseUrl.split('/api');
    final baseDomain = baseUrlParts[0];
    return '$baseDomain/media/$receiptPath';
  }
  
  // Otherwise, try to construct URL from base domain
  final baseUrlParts = Endpoints.baseUrl.split('/api');
  final baseDomain = baseUrlParts[0];
  return '$baseDomain$receiptPath';
}

class _TableCell extends StatelessWidget {
  final String text;
  final bool isLink;
  final Color? statusColor;
  final String? receiptPath;
  final String? receiptNumber;

  const _TableCell(
    this.text, {
    this.isLink = false,
    this.statusColor,
    this.receiptPath,
    this.receiptNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: isLink
          ? InkWell(
              onTap: () {
                // Show receipt dialog
                if (receiptPath != null && receiptPath!.isNotEmpty) {
                  showDialog(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text('Receipt - ${receiptNumber ?? "N/A"}'),
                      content: SizedBox(
                        width: 600,
                        height: 700,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Show receipt image (URL from backend)
                              receiptPath!.endsWith('.pdf') || receiptPath!.endsWith('.PDF')
                                ? Column(
                                    children: [
                                      const Icon(Icons.picture_as_pdf, size: 64, color: Colors.red),
                                      const SizedBox(height: 16),
                                      Text('PDF Receipt: ${receiptPath!.split('/').last}'),
                                      if (receiptPath!.startsWith('http://') || receiptPath!.startsWith('https://'))
                                        const SizedBox(height: 16),
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            // Open PDF URL in new tab/browser
                                          },
                                          icon: const Icon(Icons.open_in_new),
                                          label: const Text('Open PDF'),
                                        ),
                                    ],
                                  )
                                : SizedBox(
                                    width: 580,
                                    child: Image.network(
                                      _buildReceiptImageUrl(receiptPath),
                                      fit: BoxFit.contain,
                                      headers: ApiService().authToken != null 
                                          ? {'Authorization': 'Bearer ${ApiService().authToken}'}
                                          : null,
                                      errorBuilder: (context, error, stackTrace) {
                                        final fullUrl = _buildReceiptImageUrl(receiptPath);
                                        return Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.error, size: 48, color: Colors.red),
                                            const SizedBox(height: 8),
                                            const Text('Could not load receipt image'),
                                            const SizedBox(height: 8),
                                            if (fullUrl.startsWith('http://') || fullUrl.startsWith('https://'))
                                              ElevatedButton.icon(
                                                onPressed: () {
                                                  // Open receipt URL in new tab
                                                },
                                                icon: const Icon(Icons.open_in_new),
                                                label: const Text('Open Receipt'),
                                              )
                                            else
                                              SelectableText(
                                                receiptPath!,
                                                style: const TextStyle(fontSize: 10, color: Colors.grey),
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Receipt not available'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              },
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.blue,
                  decoration: TextDecoration.underline,
                ),
              ),
            )
          : Container(
              padding: statusColor != null
                  ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                  : EdgeInsets.zero,
              decoration: statusColor != null
                  ? BoxDecoration(
                      color: statusColor!.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    )
                  : null,
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  color: statusColor ?? Colors.black87,
                  fontWeight: statusColor != null ? FontWeight.bold : FontWeight.normal,
                ),
              ),
      ),
    );
  }
}

