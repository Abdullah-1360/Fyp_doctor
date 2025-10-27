import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:doctor/services/auth_service.dart';
import 'package:doctor/helper/global_variables.dart';

class WebSocketService {
  static IO.Socket? _socket;
  static const String _serverUrl = GlobalVariable.baseUrl; // Backend server base URL
  static String? _currentRoomId;
  static final StreamController<Map<String, dynamic>> _messageController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _typingController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _userStatusController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get messageStream => _messageController.stream;
  static Stream<Map<String, dynamic>> get typingStream => _typingController.stream;
  static Stream<Map<String, dynamic>> get userStatusStream => _userStatusController.stream;

  static bool get isConnected => _socket?.connected ?? false;

  static Future<void> connect() async {
    if (_socket?.connected == true) {
      print('WebSocket already connected');
      return;
    }

    try {
      final token = await AuthService.getToken();
      if (token == null) {
        throw Exception('No authentication token found');
      }

      // Connect to the private namespace for doctor-patient chat
      _socket = IO.io('${_serverUrl}private', {
        'transports': ['websocket'],
        'autoConnect': false,
        'auth': {'token': token},
      });

      // Create a completer to wait for connection
      final Completer<void> connectionCompleter = Completer<void>();

      _socket!.onConnect((_) {
        print('Connected to WebSocket server');
        if (!connectionCompleter.isCompleted) {
          connectionCompleter.complete();
        }
      });

      _socket!.onConnectError((error) {
        print('WebSocket connection error: $error');
        if (!connectionCompleter.isCompleted) {
          connectionCompleter.completeError(error);
        }
      });

      _socket!.connect();
      
      // Wait for connection to be established
      await connectionCompleter.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('WebSocket connection timeout');
        },
      );

      _socket!.onDisconnect((_) {
        print('Disconnected from WebSocket server');
      });

      _socket!.onConnectError((error) {
        print('WebSocket connection error: $error');
      });

      _socket!.onError((error) {
        print('WebSocket error: $error');
      });

      // Listen for private messages
      _socket!.on('privateMessage', (data) {
        print('Received private message: $data');
        _messageController.add({
          'type': 'message',
          'data': {
            'senderId': data['senderId'] ?? data['user'],
            'message': data['message'],
            'timestamp': data['timestamp'],
            '_id': data['_id'],
          },
        });
      });

      // Listen for typing indicators
      _socket!.on('typing', (data) {
        _typingController.add({
          'type': 'typing',
          'userId': data['userId'],
          'username': data['username'],
        });
      });

      _socket!.on('stopTyping', (data) {
        _typingController.add({
          'type': 'stopTyping',
          'userId': data['userId'],
          'username': data['username'],
        });
      });

      // Listen for user status updates
      _socket!.on('userOnline', (data) {
        _userStatusController.add({
          'type': 'online',
          'userId': data['userId'],
        });
      });

      _socket!.on('userOffline', (data) {
        _userStatusController.add({
          'type': 'offline',
          'userId': data['userId'],
        });
      });

      // Listen for room user count updates
      _socket!.on('roomUsers', (data) {
        print('Room users update: $data');
      });

      // Listen for message read receipts
      _socket!.on('messageRead', (data) {
        _messageController.add({
          'type': 'messageRead',
          'messageId': data['messageId'],
          'userId': data['userId'],
        });
      });

    } catch (e) {
      print('Error connecting to WebSocket: $e');
      throw e;
    }
  }

  static void joinPrivateRoom(String patientId, String doctorId) {
    if (_socket?.connected != true) {
      print('WebSocket not connected, cannot join room');
      return;
    }

    // Create room ID using sorted patient and doctor IDs (same logic as patient app)
    final ids = [patientId, doctorId]..sort();
    _currentRoomId = ids.join('_');
    print('Joining private room: $_currentRoomId');
    
    _socket!.emit('joinPrivateRoom', _currentRoomId);
  }

  static void sendMessage(String patientId, String message) async {
    if (_socket?.connected != true) {
      print('WebSocket not connected, cannot send message');
      return;
    }

    if (_currentRoomId == null) {
      print('No room joined, cannot send message');
      return;
    }

    final doctorId = await AuthService.getDoctorId();
    if (doctorId == null) {
      print('No doctor ID found, cannot send message');
      return;
    }

    _socket!.emit('privateMessage', {
      'senderId': doctorId,
      'receiverId': patientId,
      'message': message,
      'roomId': _currentRoomId,
    });
  }

  static void sendTyping(String roomId) {
    if (_socket?.connected == true && roomId.isNotEmpty) {
      _socket!.emit('typing', roomId);
    }
  }

  static void sendStopTyping(String roomId) {
    if (_socket?.connected == true && roomId.isNotEmpty) {
      _socket!.emit('stopTyping', roomId);
    }
  }

  static void markMessageRead(String messageId) {
    if (_socket?.connected == true) {
      _socket!.emit('messageRead', {'messageId': messageId});
    }
  }

  static void leaveRoom() {
    if (_currentRoomId != null) {
      print('Leaving room: $_currentRoomId');
      _currentRoomId = null;
    }
  }

  static void disconnect() {
    print('Disconnecting WebSocket');
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _currentRoomId = null;
  }

  static void dispose() {
    disconnect();
    _messageController.close();
    _typingController.close();
    _userStatusController.close();
  }
}