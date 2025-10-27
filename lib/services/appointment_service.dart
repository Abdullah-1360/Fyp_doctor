import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:doctor/helper/global_variables.dart';
import 'package:doctor/models/appointment.dart';
import 'package:doctor/services/auth_service.dart';

class AppointmentService {
  static const String baseUrl = '${GlobalVariable.baseUrl}api/appointments';

  static Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService.getToken();
    
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${token ?? ''}',
    };
  }

  // Get doctor's appointments
  static Future<List<Appointment>> getDoctorAppointments(String doctorId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        throw Exception('No authentication token found. Please login again.');
      }
      
      final response = await http.get(
        Uri.parse('${GlobalVariable.baseUrl}api/appointments/doctor/$doctorId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map((item) => Appointment.fromJson(item)).toList();
      } else {
        throw Exception('Failed to load appointments: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching appointments: $e');
    }
  }

  // Get doctor's appointments as raw data (for appointment management screen)
  static Future<List<Map<String, dynamic>>> getDoctorAppointmentsRaw(String doctorId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        throw Exception('No authentication token found. Please login again.');
      }
      
      final response = await http.get(
        Uri.parse('${GlobalVariable.baseUrl}api/appointments/doctor/$doctorId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception('Failed to load appointments: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching appointments: $e');
    }
  }

  // Update appointment status
  static Future<bool> updateAppointmentStatus(String appointmentId, String status) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        throw Exception('No authentication token found. Please login again.');
      }
      
      final response = await http.patch(
        Uri.parse('${GlobalVariable.baseUrl}api/appointments/$appointmentId/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'status': status,
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        throw Exception('Failed to update appointment status: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error updating appointment status: ${e.toString()}');
    }
  }

  // Get appointment by ID
  static Future<Map<String, dynamic>> getAppointmentById(String appointmentId) async {
    try {
      final headers = await _getHeaders();
      
      final response = await http.get(
        Uri.parse('$baseUrl/$appointmentId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        throw Exception('Failed to load appointment: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching appointment: $e');
    }
  }

  // Helper method to format appointment status
  static String getStatusDisplayText(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'cancelled':
        return 'Cancelled';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  // Helper method to get status color
  static int getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 0xFFFF9800; // Orange
      case 'confirmed':
        return 0xFF4CAF50; // Green
      case 'cancelled':
        return 0xFFF44336; // Red
      case 'completed':
        return 0xFF2196F3; // Blue
      default:
        return 0xFF9E9E9E; // Grey
    }
  }



}