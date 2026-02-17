import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';

class AdminApiService {
  final ApiService _apiService = ApiService();

  // Fetch Schools
  Future<List<dynamic>> fetchSchools() async {
    try {
      final response = await _apiService.get(Endpoints.adminSchools);
      if (response.success && response.data != null) {
        if (response.data is List) {
          return response.data;
        } else if (response.data is Map && response.data.containsKey('results')) {
           return response.data['results'];
        }
      }
    } catch (e) {
      print('Error fetching schools: $e');
    }
    return [];
  }

  // Fetch Revenue Data
  Future<Map<String, dynamic>?> fetchRevenue({String period = 'monthly'}) async {
    try {
      // Use the new revenue endpoint from super_admin app
      final endpoint = '${Endpoints.adminSchools}revenue/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching revenue data: $e');
    }
    return null;
  }

  // Fetch License Status Data
  Future<Map<String, dynamic>?> fetchLicenseStatus() async {
    try {
      final endpoint = '${Endpoints.adminSchools}license-status/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching license status: $e');
    }
    return null;
  }

  // Fetch Dashboard Stats (Aggregated or Dedicated)
  Future<Map<String, dynamic>> fetchDashboardStats() async {
    // Since there isn't a dedicated aggregated stats endpoint yet,
    // we will fetch schools and revenue separately and construct the stats.
    
    final schools = await fetchSchools();
    Map<String, dynamic>? revenueData;
    
    // Try to fetch revenue, but don't block if it fails (e.g., 404)
    try {
      revenueData = await fetchRevenue(period: 'Annually'); 
    } catch (e) {
      print("Failed to fetch revenue, falling back to calculation: $e");
    }
    
    int totalSchools = schools.length;
    int totalStudents = 0;
    int totalTeachers = 0;
    int totalBuses = 0;
    int activeLicenses = 0; 

    // Calculate totals from schools list
    int calculatedRevenue = 0;
    
    for (var school in schools) {
      if (school is Map) {
         final stats = school['stats'] as Map<String, dynamic>?;
         if (stats != null) {
           totalStudents += (stats['total_students'] as int? ?? 0);
           totalTeachers += (stats['total_teachers'] as int? ?? 0);
           totalBuses += (stats['total_buses'] as int? ?? 0);
         }
         
         // Count active licenses
         final status = school['status'] as String? ?? 'active';
         if (status.toLowerCase() == 'active') {
           activeLicenses++;
         }
         
         // Fallback revenue calculation if endpoint failed
         if (revenueData == null) {
            // Check if revenue is in school object
            // If API doesn't provide it, use a mock calculation or 0
            // For now, let's assume 'revenue' field exists or use 0
            calculatedRevenue += (school['revenue'] as int? ?? 0);
         }
      }
    }
    
    // Use fetched revenue if available, otherwise use calculated
    int totalRevenue = 0;
    if (revenueData != null && revenueData.containsKey('total_revenue')) {
      totalRevenue = revenueData['total_revenue']; 
    } else {
      totalRevenue = calculatedRevenue;
    }

    return {
      'schools': totalSchools,
      'students': totalStudents,
      'teachers': totalTeachers,
      'buses': totalBuses,
      'revenue': totalRevenue,
      'licenses': activeLicenses,
    };
  }

  // Fetch Students for a specific school
  Future<Map<String, dynamic>?> fetchSchoolStudents(String schoolId) async {
    try {
      final endpoint = '${Endpoints.adminSchools}$schoolId/students/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching school students: $e');
    }
    return null;
  }

  // Fetch Teachers for a specific school
  Future<Map<String, dynamic>?> fetchSchoolTeachers(String schoolId) async {
    try {
      final endpoint = '${Endpoints.adminSchools}$schoolId/teachers/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching school teachers: $e');
    }
    return null;
  }

  // Fetch Buses for a specific school
  Future<Map<String, dynamic>?> fetchSchoolBuses(String schoolId) async {
    try {
      final endpoint = '${Endpoints.adminSchools}$schoolId/buses/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching school buses: $e');
    }
    return null;
  }

  // Fetch detailed information for a specific school
  Future<Map<String, dynamic>?> fetchSchoolDetails(String schoolId) async {
    try {
      final endpoint = '${Endpoints.adminSchools}$schoolId/';
      final response = await _apiService.get(endpoint);
      
      if (response.success && response.data != null) {
        return response.data as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error fetching school details: $e');
    }
    return null;
  }
}
