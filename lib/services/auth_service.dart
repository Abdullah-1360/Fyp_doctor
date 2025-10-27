import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:doctor/helper/global_variables.dart';

class AuthService {
  static const String baseUrl = '${GlobalVariable.baseUrl}'; // Update with your backend URL
  
  static Future<Map<String, dynamic>> loginDoctor(String name) async {
    try {
      final response = await http.post(
        Uri.parse('${baseUrl}api/auth/doctor-login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'name': name}),
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        final doctor = responseData['doctor'];
        final token = responseData['token'];
        
        // Save doctor info and token to local storage
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('doctor_token', token);
        await prefs.setString('doctor_id', doctor['id']);
        await prefs.setString('doctor_name', doctor['name']);
        await prefs.setString('doctor_specialization', doctor['specialization']);
        await prefs.setString('doctor_chat_id', doctor['chatId']);
        
        return {
          'success': true,
          'doctor': doctor,
          'token': token,
          'message': 'Login successful'
        };
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Login failed'
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: ${e.toString()}'
      };
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('doctor_token');
    await prefs.remove('doctor_id');
    await prefs.remove('doctor_name');
    await prefs.remove('doctor_specialization');
    await prefs.remove('doctor_chat_id');
  }

  static Future<Map<String, String?>> getDoctorInfo() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'id': prefs.getString('doctor_id'),
      'name': prefs.getString('doctor_name'),
      'specialization': prefs.getString('doctor_specialization'),
      'chatId': prefs.getString('doctor_chat_id'),
    };
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('doctor_token');
  }

  static Future<String?> getDoctorId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('doctor_id');
  }
}