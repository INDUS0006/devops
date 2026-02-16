import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const _base = 'http://127.0.0.1:8000/api/management-admin';
  static const String baseUrl = 'http://127.0.0.1:8000/api';
  static String get wsBaseUrl => baseUrl.replaceFirst('http', 'ws').replaceFirst('/api', '');
  static const teachersEndpoint = '$_base/teachers/';
  static const studentsEndpoint = '$_base/students/';
  static const teacherBase = 'http://127.0.0.1:8000/api/teacher';

  static Future<http.Response> authenticatedRequest(String endpoint, {String method = 'GET', Map<String, dynamic>? body}) async {
    final headers = await getAuthHeaders();
    // Helper to ensure we don't double slashes or miss them
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final uri = Uri.parse('$baseUrl/$cleanEndpoint');
    
    debugPrint('AuthenticatedRequest: $method $uri');

    if (method == 'GET') {
      return await http.get(uri, headers: headers);
    } else if (method == 'POST') {
      return await http.post(uri, headers: headers, body: jsonEncode(body));
    } else if (method == 'PUT') {
      return await http.put(uri, headers: headers, body: jsonEncode(body));
    } else if (method == 'PATCH') {
       return await http.patch(uri, headers: headers, body: jsonEncode(body));
    } else if (method == 'DELETE') {
      return await http.delete(uri, headers: headers);
    }
    
    throw UnimplementedError('Method $method not implemented');
  }

  /// Get authentication headers with token (private)
  static Future<Map<String, String>> _getAuthHeaders() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('access_token');
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    } catch (e) {
      debugPrint('Error getting auth headers: $e');
    }
    
    return headers;
  }

  /// Get authentication headers with token (public)
  static Future<Map<String, String>> getAuthHeaders() async {
    return await _getAuthHeaders();
  }

  /// Register FCM token for push notifications (call after login)
  static Future<bool> registerFcmToken(String token, String platform) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('$baseUrl/auth/fcm/register/');
      final resp = await http.post(
        uri,
        headers: headers,
        body: jsonEncode({'token': token, 'platform': platform}),
      ).timeout(const Duration(seconds: 15));
      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('Error registering FCM token: $e');
      return false;
    }
  }

  /// Unregister FCM token (e.g. on logout)
  static Future<bool> unregisterFcmToken(String token) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('$baseUrl/auth/fcm/unregister/');
      final resp = await http.post(
        uri,
        headers: headers,
        body: jsonEncode({'token': token}),
      ).timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('Error unregistering FCM token: $e');
      return false;
    }
  }

  /// Fetch my push notifications (for teacher portal) - returns list and unread count
  static Future<Map<String, dynamic>> getMyPushNotifications() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.get(
        Uri.parse('$baseUrl/auth/my-push-notifications/'),
        headers: headers,
      ).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return {
          'notifications': data['notifications'] is List ? List<Map<String, dynamic>>.from(data['notifications'] as List) : <Map<String, dynamic>>[],
          'unread_count': data['unread_count'] is int ? data['unread_count'] as int : 0,
        };
      }
    } catch (e) {
      debugPrint('Error fetching my push notifications: $e');
    }
    return {'notifications': <Map<String, dynamic>>[], 'unread_count': 0};
  }

  /// Mark my push notifications as read (resets unread count)
  static Future<bool> markMyPushNotificationsRead() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.post(
        Uri.parse('$baseUrl/auth/my-push-notifications/mark-read/'),
        headers: headers,
        body: jsonEncode({}),
      ).timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('Error marking push notifications read: $e');
      return false;
    }
  }

  static Future<List<dynamic>> fetchStudents() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse(studentsEndpoint), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      debugPrint('Fetch students status: ${resp.statusCode}');
      final bodyPreview = resp.body.length > 200 ? resp.body.substring(0, 200) : resp.body;
      debugPrint('Fetch students response preview: $bodyPreview');
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) {
          debugPrint('Fetched ${data.length} students');
          return data;
        }
        if (data is Map && data.containsKey('results')) {
          final results = data['results'] as List;
          debugPrint('Fetched ${results.length} students from paginated response');
          return results;
        }
        debugPrint('No students found in response');
        return [];
      }
      throw Exception('Failed to fetch students: ${resp.statusCode}');
    } catch (e) {
      debugPrint('Error fetching students: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> fetchTeachers() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse(teachersEndpoint), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) {
          debugPrint('Fetched ${data.length} teachers');
          return data;
        }
        if (data is Map && data.containsKey('results')) {
          final results = data['results'] as List;
          debugPrint('Fetched ${results.length} teachers from paginated response');
          return results;
        }
        return [];
      }
      throw Exception('Failed to fetch teachers: ${resp.statusCode}');
    } catch (e) {
      debugPrint('Error fetching teachers: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> fetchDepartments() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('$_base/departments/'), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) {
          debugPrint('Fetched ${data.length} departments');
          return data;
        }
        if (data is Map && data.containsKey('results')) {
          final results = data['results'] as List;
          debugPrint('Fetched ${results.length} departments from paginated response');
          return results;
        }
        return [];
      }
      throw Exception('Failed to fetch departments: ${resp.statusCode}');
    } catch (e) {
      debugPrint('Error fetching departments: $e');
      // Return empty list instead of rethrowing to prevent UI crash, 
      // or rethrow if you want to handle it in UI.
      // Given the offline issues, let's return mock if needed or just empty.
      return []; 
    }
  }

  /// For class teachers: fetch dates in the given month when attendance was recorded for their assigned class
  static Future<Map<String, dynamic>> fetchAttendanceCalendarDates(int year, int month) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('$baseUrl/teacher/attendance-calendar-dates/').replace(
        queryParameters: {'year': '$year', 'month': '$month'},
      );
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data;
      }
      return {'is_class_teacher': false, 'dates': []};
    } catch (e) {
      debugPrint('Failed to fetch attendance calendar dates: $e');
      return {'is_class_teacher': false, 'dates': []};
    }
  }

  /// For class teachers: fetch attendance summary (present, absent, late, total, rate) for their assigned class on a date
  static Future<Map<String, dynamic>> fetchAttendanceSummary(String dateYyyyMmDd) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('$baseUrl/teacher/attendance-summary/').replace(
        queryParameters: {'date': dateYyyyMmDd},
      );
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data;
      }
      return {'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0};
    } catch (e) {
      debugPrint('Failed to fetch attendance summary: $e');
      return {'present': 0, 'absent': 0, 'late': 0, 'total': 0, 'attendance_rate': 0};
    }
  }

  /// Fetch current logged-in teacher's profile
  static Future<Map<String, dynamic>?> fetchTeacherProfile() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('$baseUrl/teacher/profile/'), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      debugPrint('Failed to fetch teacher profile: ${resp.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Failed to fetch teacher profile: $e');
      return null;
    }
  }

  /// Update teacher profile photo (same as management: updates Teacher.profile_photo so both see the same).
  /// [imageBytes] and [filename] (e.g. "photo.jpg") are required.
  static Future<Map<String, dynamic>?> updateTeacherProfilePhoto(List<int> imageBytes, String filename) async {
    try {
      final headers = await _getAuthHeaders();
      headers.remove('Content-Type');
      final uri = Uri.parse('$baseUrl/teacher/profile/');
      var request = http.MultipartRequest('PATCH', uri);
      request.headers.addAll(headers);
      request.files.add(http.MultipartFile.fromBytes(
        'profile_photo',
        imageBytes,
        filename: filename,
      ));
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      debugPrint('Failed to update teacher profile photo: ${resp.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Failed to update teacher profile photo: $e');
      return null;
    }
  }

  /// Fetch classes assigned to the current teacher
  static Future<List<dynamic>> fetchTeacherClasses() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/classes/'), headers: headers)
          .timeout(const Duration(seconds: 15));
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        if (data is Map && data.containsKey('results')) return data['results'] as List;
        return [];
      }
      debugPrint('Failed to fetch teacher classes: ${resp.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Error fetching teacher classes: $e');
      return [];
    }
  }

  /// Fetch students by class name and section string, optionally including existing marks
  static Future<List<dynamic>> fetchClassStudentsByName(
    String className, 
    String section, {
    String? subject,
    String? examType,
    String? date,
    int? examId,
  }) async {
    try {
      final headers = await _getAuthHeaders();
      String url = 'http://127.0.0.1:8000/api/teacher/class-students/search/?class_name=${Uri.encodeComponent(className)}&section=${Uri.encodeComponent(section)}';
      
      if (examId != null) url += '&exam_id=$examId';
      if (subject != null) url += '&subject=${Uri.encodeComponent(subject)}';
      if (examType != null) url += '&exam_type=${Uri.encodeComponent(examType)}';
      if (date != null) url += '&exam_date=${Uri.encodeComponent(date)}';

      final resp = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as List<dynamic>;
      }
      debugPrint('Failed to search students: ${resp.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Error searching students by name: $e');
      return [];
    }
  }

  /// Bulk save grades for a class
  static Future<dynamic> bulkSaveGrades(Map<String, dynamic> data) async {
    try {
      final headers = await _getAuthHeaders();
      headers['Content-Type'] = 'application/json';
      
      final resp = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/teacher/grades/bulk_save/'),
        headers: headers,
        body: jsonEncode(data),
      ).timeout(const Duration(seconds: 30));
      
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        return jsonDecode(resp.body);
      } else if (resp.statusCode == 400) {
        return jsonDecode(resp.body); // Return error body for 400
      }
      return null;
    } catch (e) {
      debugPrint('Error bulk saving grades: $e');
      return null;
    }
  }

  /// Fetch students for a specific class ID
  static Future<List<dynamic>> fetchClassStudents(int classId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/class-students/?class_obj=$classId'), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        if (data is Map && data.containsKey('results')) return data['results'] as List;
        return [];
      }
      debugPrint('Failed to fetch class students: ${resp.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Error fetching class students: $e');
      return [];
    }
  }

  /// Fetch class summary: total students, class average attendance, and per-student attendance (monthly, half-yearly, yearly).
  static Future<Map<String, dynamic>?> fetchClassSummary(int classId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/class-students/class_summary/?class_obj=$classId'), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data;
      }
      debugPrint('Failed to fetch class summary: ${resp.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Error fetching class summary: $e');
      return null;
    }
  }

  /// Fetch class summary for the teacher's assigned class (class_teacher_class / class_teacher_section). Use this so "Class Students" shows the right class.
  static Future<Map<String, dynamic>?> fetchMyClassSummary() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/class-students/class_summary/?use_my_class=1'), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data;
      }
      debugPrint('Failed to fetch my class summary: ${resp.statusCode}');
      return null;
    } catch (e) {
      debugPrint('Error fetching my class summary: $e');
      return null;
    }
  }

  /// Fetch all communications for the teacher
  static Future<List<dynamic>> fetchCommunications() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/communications/'), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        return [];
      }
      return [];
    } catch (e) {
      throw Exception('Failed to fetch communications: $e');
    }
  }

  /// Fetch chat messages between two users using ChatMessage API (new WhatsApp/Telegram-like chat)
  /// Uses the new ChatMessage model endpoint for real-time chat history
  static Future<List<dynamic>> fetchChatMessages(String senderUsername, String recipientUsername, {String? otherUserId, String? groupId}) async {
    try {
      final headers = await _getAuthHeaders();
      final query = <String, String>{
        'sender': senderUsername,
        'recipient': recipientUsername,
      };
      if (otherUserId != null) query['other_user_id'] = otherUserId;
      if (groupId != null) query['group_id'] = groupId;
      final uri = Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-messages/').replace(queryParameters: query);
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return List<dynamic>.from(data);
        if (data is Map && data.containsKey('results')) return List<dynamic>.from(data['results'] as List);
        return [];
      }
      debugPrint('Failed to fetch chat messages: ${resp.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Failed to fetch chat messages: $e');
      return [];
    }
  }

  /// Fetch chat history with a specific user
  /// @deprecated Use fetchChatMessages instead for real-time chat. This is kept for backward compatibility.
  static Future<List<dynamic>> fetchChatHistory(String userId) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('http://127.0.0.1:8000/api/teacher/chat-history/').replace(
        queryParameters: {'user_id': userId},
      );
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        return [];
      }
      return [];
    } catch (e) {
      debugPrint('Failed to fetch chat history: $e');
      return [];
    }
  }

  /// Fetch students from teacher's assigned classes via class-students endpoint
  static Future<List<dynamic>> fetchStudentsFromClasses() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/class-students/'), headers: headers)
          .timeout(const Duration(seconds: 15));
      
      debugPrint('Fetch class-students status: ${resp.statusCode}');
      final bodyPreview = resp.body.length > 200 ? resp.body.substring(0, 200) : resp.body;
      debugPrint('Fetch class-students response preview: $bodyPreview');
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        List<dynamic> classStudents = [];
        if (data is List) {
          classStudents = data;
        } else if (data is Map && data.containsKey('results')) {
          classStudents = data['results'] as List;
        }
        
        debugPrint('Fetched ${classStudents.length} class-student records');
        
        // Extract unique students from class-student records
        final studentsMap = <String, dynamic>{};
        for (var cs in classStudents) {
          try {
            final student = cs['student'];
            if (student != null && student is Map) {
              // Try multiple possible ID fields
              final studentId = student['id']?.toString() ?? 
                               student['student_id']?.toString() ?? 
                               student['user']?['user_id']?.toString() ?? '';
              
              if (studentId.isNotEmpty && !studentsMap.containsKey(studentId)) {
                // Ensure the student object has all necessary fields
                // If student comes from class-student, it might need user data merged
                final studentData = Map<String, dynamic>.from(student);
                
                // If student doesn't have 'user' field but has user data directly, structure it
                if (!studentData.containsKey('user') && studentData.containsKey('username')) {
                  studentData['user'] = {
                    'user_id': studentData['user_id'] ?? studentData['id'],
                    'username': studentData['username'],
                    'first_name': studentData['first_name'] ?? '',
                    'last_name': studentData['last_name'] ?? '',
                  };
                }
                
                studentsMap[studentId] = studentData;
              }
            }
          } catch (e) {
            debugPrint('Error processing class-student record: $e');
          }
        }
        
        final uniqueStudents = studentsMap.values.toList();
        debugPrint('Extracted ${uniqueStudents.length} unique students from classes');
        return uniqueStudents;
      } else {
        debugPrint('Failed to fetch class-students: ${resp.statusCode} - ${resp.body}');
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching students from classes: $e');
      return [];
    }
  }

  static Future<List<dynamic>> fetchTeacherExams() async {
    final headers = await _getAuthHeaders();
    final resp = await http.get(Uri.parse('$teacherBase/exams/'), headers: headers);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) {
        return data;
      }
      if (data is Map && data.containsKey('results')) {
        return data['results'] as List<dynamic>;
      }
    }
    return [];
  }

  /// Exams for Grades screen: all exams for class + section + exam_type in the school (all subjects, any teacher).
  static Future<List<dynamic>> fetchExamsForGrades(String className, String section, String examType) async {
    final headers = await _getAuthHeaders();
    final uri = Uri.parse('$teacherBase/exams/for_grades/').replace(
      queryParameters: {
        'class_name': className,
        'section': section,
        'exam_type': examType,
      },
    );
    final resp = await http.get(uri, headers: headers);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) return data;
      if (data is Map && data.containsKey('results')) return data['results'] as List<dynamic>;
    }
    return [];
  }

  static Future<dynamic> createExam(Map<String, dynamic> data) async {
    final headers = await _getAuthHeaders();
    debugPrint('Creating exam: $data');
    final resp = await http.post(
      Uri.parse('$teacherBase/exams/'),
      headers: headers,
      body: jsonEncode(data),
    );
    if (resp.statusCode == 201) {
      return jsonDecode(resp.body); // Success: Return the created object
    }
    debugPrint('Failed to create exam: ${resp.body}');
    return 'Error ${resp.statusCode}: ${resp.body}';
  }
  
  static Future<bool> deleteExam(int id) async {
    final headers = await _getAuthHeaders();
    final resp = await http.delete(Uri.parse('$teacherBase/exams/$id/'), headers: headers);
    return resp.statusCode == 204;
  }

  static Future<dynamic> updateExam(int id, Map<String, dynamic> data) async {
    final headers = await _getAuthHeaders();
    debugPrint('Updating exam $id: $data');
    final resp = await http.patch(
      Uri.parse('$teacherBase/exams/$id/'),
      headers: headers,
      body: jsonEncode(data),
    );
    if (resp.statusCode == 200) {
      return jsonDecode(resp.body);
    }
    debugPrint('Failed to update exam: ${resp.body}');
    return 'Error ${resp.statusCode}: ${resp.body}';
  }

  // --- Assignments ---

  static Future<List<dynamic>> fetchAssignments() async {
    final headers = await _getAuthHeaders();
    final resp = await http.get(Uri.parse('$teacherBase/assignments/'), headers: headers);
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      if (data is List) return data;
      if (data is Map && data.containsKey('results')) return data['results'] as List;
    }
    return [];
  }

  static Future<dynamic> createAssignment(Map<String, dynamic> data) async {
    final headers = await _getAuthHeaders();
    final resp = await http.post(
      Uri.parse('$teacherBase/assignments/'),
      headers: headers,
      body: jsonEncode(data),
    );
    if (resp.statusCode == 201) {
      return jsonDecode(resp.body);
    }
    debugPrint('Failed to create assignment: ${resp.body}');
    return 'Error ${resp.statusCode}: ${resp.body}';
  }

  static Future<dynamic> updateAssignment(int id, Map<String, dynamic> data) async {
    final headers = await _getAuthHeaders();
    final resp = await http.patch(
      Uri.parse('$teacherBase/assignments/$id/'),
      headers: headers,
      body: jsonEncode(data),
    );
     if (resp.statusCode == 200) {
      return jsonDecode(resp.body);
    }
    debugPrint('Failed to update assignment: ${resp.body}');
    return 'Error ${resp.statusCode}: ${resp.body}';
  }

  static Future<bool> deleteAssignment(int id) async {
    final headers = await _getAuthHeaders();
    final resp = await http.delete(Uri.parse('$teacherBase/assignments/$id/'), headers: headers);
    return resp.statusCode == 204;
  }

  /// Fetch timetable for the logged-in teacher
  static Future<List<Map<String, dynamic>>> fetchTimetable() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/teacher/timetable/'), headers: headers)
          .timeout(const Duration(seconds: 30));
      
      debugPrint('Fetch timetable status: ${resp.statusCode}');
      
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) {
          debugPrint('Fetched ${data.length} timetable entries');
          return List<Map<String, dynamic>>.from(data);
        }
        if (data is Map && data.containsKey('results')) {
          final results = data['results'] as List;
          debugPrint('Fetched ${results.length} timetable entries from paginated response');
          return List<Map<String, dynamic>>.from(results);
        }
        debugPrint('No timetable entries found in response');
        return [];
      }
      debugPrint('Failed to fetch timetable: ${resp.statusCode}');
      return [];
    } catch (e) {
      debugPrint('Error fetching timetable: $e');
      return [];
    }
  }

  // ============================================================================
  // MESSAGING & GROUPS (Added to support Teacher_Communication.dart)
  // ============================================================================

  static Future<List<dynamic>> fetchConversations() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/student-parent/conversations/'), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        if (data is Map && data.containsKey('results')) return data['results'] as List;
        return [];
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching conversations: $e');
      return [];
    }
  }

  static Future<List<dynamic>> fetchGroups() async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .get(Uri.parse('http://127.0.0.1:8000/api/student-parent/groups/'), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        if (data is Map && data.containsKey('results')) return data['results'] as List;
        return [];
      }
      return [];
    } catch (e) {
      debugPrint('Error fetching groups: $e');
      return [];
    }
  }

  static Future<bool> markGroupRead(String groupId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .post(Uri.parse('$baseUrl/student-parent/chat-groups/$groupId/mark_read/'), headers: headers)
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Mark 1-to-1 conversation as read (backend expects other_user_id)
  static Future<bool> markConversationRead(String otherUserId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .post(
            Uri.parse('$baseUrl/student-parent/conversations/mark_read/'),
            headers: headers,
            body: jsonEncode({'other_user_id': otherUserId}),
          )
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<dynamic> createGroup(Map<String, dynamic> data) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http
          .post(
            Uri.parse('http://127.0.0.1:8000/api/student-parent/groups/'),
            headers: headers,
            body: jsonEncode(data),
          );
      if (resp.statusCode == 201) return jsonDecode(resp.body);
      return null;
    } catch (e) {
      debugPrint("Error creating group: $e");
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getGroupDetails(String groupId) async {
    try {
      final headers = await _getAuthHeaders();
      final uri = Uri.parse('$baseUrl/student-parent/chat-groups/$groupId/get_members/');
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200 && resp.body.isNotEmpty) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (e) {
      debugPrint('getGroupDetails error: $e');
      return null;
    }
  }

  static Future<bool> deleteGroup(String groupId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.delete(Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-groups/$groupId/'), headers: headers);
      return resp.statusCode == 204 || resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<List<dynamic>> getGroupMembers(String groupId) async {
    try {
      final data = await getGroupDetails(groupId);
      if (data != null && data.containsKey('members')) {
        return data['members'] as List? ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<bool> updateGroupName(String groupId, String name) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.patch(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-groups/$groupId/'),
        headers: headers,
        body: jsonEncode({'name': name}),
      );
      return resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> removeGroupMember(String groupId, String userId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-groups/$groupId/remove_members/'),
        headers: headers,
        body: jsonEncode({'member_ids': [userId]}),
      );
      return resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<List<dynamic>> getAddableGroupMembers(String groupId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.get(Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-groups/$groupId/list_addable_members/'), headers: headers);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data['users'] as List<dynamic>? ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<bool> addGroupMembers(String groupId, List<String> userIds) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-groups/$groupId/add_members/'),
        headers: headers,
        body: jsonEncode({'member_ids': userIds}),
      );
      return resp.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> editMessage(String messageId, String newText) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.patch(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-messages/$messageId/'),
        headers: headers,
        body: jsonEncode({'message_text': newText}),
      );
      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('Error editing message: $e');
      return false;
    }
  }

  static Future<bool> deleteMessage(String messageId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.delete(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-messages/$messageId/'),
        headers: headers,
      );
      return resp.statusCode == 204;
    } catch (e) {
      return false;
    }
  }

  /// Fetch chat history by contact ID (student-parent API)
  static Future<List<dynamic>> fetchChatHistoryByContactId(String contactId) async {
    try {
      final headers = await _getAuthHeaders();
      final resp = await http.get(
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-messages/?other_user_id=$contactId'),
        headers: headers
      );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is List) return data;
        if (data is Map && data.containsKey('results')) return data['results'] as List;
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<Map<String, dynamic>?> sendMessageWithAttachment({
    required String recipient, 
    String? messageText,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
    String? messageType,
    String? groupId,
    String? otherUserId,
    String? repliedTo,
  }) async {
    try {
      debugPrint('=== sendMessageWithAttachment START ===');
      debugPrint('recipient: $recipient');
      debugPrint('messageText: $messageText');
      debugPrint('groupId: $groupId');
      debugPrint('otherUserId: $otherUserId');
      debugPrint('messageType: $messageType');
      
      final headers = await _getAuthHeaders();
      headers.remove('Content-Type'); 
      
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://127.0.0.1:8000/api/student-parent/chat-messages/'),
      );
      
      request.headers.addAll(headers);
      
      // Fields expected by usage
      if (recipient.isNotEmpty) {
        request.fields['recipient'] = recipient;
        debugPrint('Added field: recipient = $recipient');
      }
      request.fields['message_text'] = messageText ?? ''; // Always send (empty for attachment-only)
      debugPrint('Added field: message_text = ${messageText ?? "(empty)"}');
      if (groupId != null && groupId.isNotEmpty) {
        request.fields['group_id'] = groupId;
        debugPrint('Added field: group_id = $groupId');
      }
      if (otherUserId != null && otherUserId.isNotEmpty) {
        request.fields['recipient_id'] = otherUserId;
        debugPrint('Added field: recipient_id = $otherUserId');
      }
      if (repliedTo != null && repliedTo.isNotEmpty) {
        request.fields['replied_to'] = repliedTo;
        debugPrint('Added field: replied_to = $repliedTo');
      }
      
      // Only set message_type to image/file/video if a file is actually attached
      // If no file is attached, force message_type to 'text'
      String finalMessageType = 'text';
      if (fileBytes != null || (filePath != null && filePath.isNotEmpty)) {
        // Auto-detect type from filename if available
        if (fileName != null) {
          final ext = fileName.toLowerCase().split('.').last;
          if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) {
            finalMessageType = 'image';
          } else if (['mp4', 'avi', 'mov', 'mkv'].contains(ext)) {
            finalMessageType = 'video';
          } else {
            finalMessageType = 'file';
          }
        } else {
          finalMessageType = 'file';
        }
      } else {
        // No file attached, must be text message
        finalMessageType = 'text';
      }
      request.fields['message_type'] = finalMessageType;
      debugPrint('Added field: message_type = $finalMessageType');
      
      // Handle File
      if (fileBytes != null && fileName != null) {
        // Web or Bytes
        request.files.add(http.MultipartFile.fromBytes(
          'attachment',
          fileBytes,
          filename: fileName,
        ));
        debugPrint('Added file from bytes: $fileName');
      } else if (filePath != null && filePath.isNotEmpty) {
        // Mobile/Desktop File Path
        request.files.add(await http.MultipartFile.fromPath(
          'attachment',
          filePath,
          filename: fileName,
        ));
        debugPrint('Added file from path: $filePath');
      }
      
      debugPrint('Request files count: ${request.files.length}');

      debugPrint('Sending request to backend...');
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      debugPrint('Response status: ${response.statusCode}');
      debugPrint('Response body: ${response.body}');
      
      if (response.statusCode == 201 || response.statusCode == 200) {
        final result = jsonDecode(response.body);
        debugPrint('=== sendMessageWithAttachment SUCCESS ===');
        return result;
      }
      debugPrint('Failed to send message: ${response.statusCode} - ${response.body}');
      debugPrint('=== sendMessageWithAttachment FAILED ===');
      return null;
    } catch (e) {
      debugPrint("Error sending message: $e");
      return null;
    }
  }
}

