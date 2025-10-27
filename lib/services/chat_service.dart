import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:doctor/helper/global_variables.dart';

class ChatService {
  static const String baseUrl = GlobalVariable.baseUrl; // Update with your backend URL

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<List<Map<String, dynamic>>> getDoctorConversations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doctorId = prefs.getString('doctor_id');
      
      if (doctorId == null) {
        return [];
      }

      final response = await http.get(
        Uri.parse('${baseUrl}api/chat/doctor/$doctorId/conversations'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        print('Failed to load conversations: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error loading conversations: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getChatMessages(String patientId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doctorId = prefs.getString('doctor_id');
      
      if (doctorId == null) {
        return [];
      }

      final response = await http.get(
        Uri.parse('${baseUrl}api/chat/messages/$patientId/$doctorId'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.cast<Map<String, dynamic>>();
      } else {
        print('Failed to load messages: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error loading messages: $e');
      return [];
    }
  }

  static Future<bool> sendMessage({
    required String patientId,
    required String message,
    String? fileUrl,
    String? fileType,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final doctorId = prefs.getString('doctor_id');
      
      if (doctorId == null) {
        return false;
      }

      final body = {
        'senderId': doctorId,
        'receiverId': patientId,
        'receiverModel': 'User',
        'message': message,
        'chatType': 'doctor',
      };

      if (fileUrl != null) {
        body['fileUrl'] = fileUrl;
      }
      if (fileType != null) {
        body['fileType'] = fileType;
      }

      final response = await http.post(
        Uri.parse('${baseUrl}api/chat/send'),
        headers: await _getHeaders(),
        body: json.encode(body),
      );

      return response.statusCode == 201;
    } catch (e) {
      print('Error sending message: $e');
      return false;
    }
  }

  static Future<String?> uploadFile(String filePath) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${baseUrl}api/chat/upload-doctor'),
      );
      
      // Add authentication headers
      final headers = await _getHeaders();
      request.headers.addAll(headers);
      
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      
      final response = await request.send();
      
      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        final data = json.decode(responseData);
        return data['url'];
      }
      
      return null;
    } catch (e) {
      print('Error uploading file: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getUserInfo(String userId) async {
    try {
      final response = await http.get(
        Uri.parse('${baseUrl}api/users/$userId'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      
      return null;
    } catch (e) {
      print('Error getting user info: $e');
      return null;
    }
  }
}