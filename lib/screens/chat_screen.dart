import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../services/chat_service.dart';
import '../services/websocket_service.dart';
import '../services/auth_service.dart';

class ChatScreen extends StatefulWidget {
  final String patientId;
  final String patientName;

  const ChatScreen({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<types.Message> _messages = [];
  late types.User _doctor;
  late types.User _patient;
  bool _isLoading = true;
  bool _isSending = false;
  StreamSubscription? _messageSubscription;
  StreamSubscription? _typingSubscription;

  @override
  void initState() {
    super.initState();
    _initializeUsers();
    _initializeWebSocket();
    _loadMessages();
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _typingSubscription?.cancel();
    WebSocketService.leaveRoom();
    super.dispose();
  }

  Future<void> _initializeWebSocket() async {
    try {
      await WebSocketService.connect();
      
      // Get doctor info to create room ID
      final doctorInfo = await AuthService.getDoctorInfo();
      final doctorId = doctorInfo['id'] ?? '';
      
      // Join the private room for this doctor-patient conversation
      WebSocketService.joinPrivateRoom(widget.patientId, doctorId);
      
      // Listen for real-time messages
      _messageSubscription = WebSocketService.messageStream.listen((data) {
        if (data['type'] == 'message') {
          _handleWebSocketMessage(data['data']);
        } else if (data['type'] == 'messageRead') {
          // Handle read receipts if needed
          print('Message read: ${data['messageId']}');
        }
      });
      
      // Listen for typing indicators
      _typingSubscription = WebSocketService.typingStream.listen((data) {
        // Handle typing indicators if needed
        print('Typing event: ${data['type']} from ${data['username']}');
      });
      
    } catch (e) {
      print('Failed to initialize WebSocket: $e');
      _showErrorSnackBar('Failed to connect to chat server');
    }
  }

  void _handleWebSocketMessage(Map<String, dynamic> messageData) {
    try {
      // Determine the author based on senderId
      final senderId = messageData['senderId'];
      final isFromDoctor = senderId == _doctor.id;
      
      final message = types.TextMessage(
        author: isFromDoctor ? _doctor : _patient,
        createdAt: messageData['timestamp'] is int 
            ? messageData['timestamp']
            : DateTime.tryParse(messageData['timestamp'] ?? '')?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
        id: messageData['_id'] ?? const Uuid().v4(),
        text: messageData['message'] ?? '',
      );
      
      setState(() {
        // Add message to the beginning of the list (newest first)
        _messages.insert(0, message);
      });
    } catch (e) {
      print('Error handling WebSocket message: $e');
    }
  }

  Future<void> _initializeUsers() async {
    final doctorInfo = await AuthService.getDoctorInfo();
    final patientInfo = await ChatService.getUserInfo(widget.patientId);
    
    setState(() {
      _doctor = types.User(
        id: doctorInfo['id'] ?? '',
        firstName: doctorInfo['name'] ?? 'Doctor',
      );
      
      _patient = types.User(
        id: widget.patientId,
        firstName: patientInfo?['name'] ?? widget.patientName,
      );
    });
  }

  Future<void> _loadMessages() async {
    setState(() {
      _isLoading = true;
    });

    final messages = await ChatService.getChatMessages(widget.patientId);
    final chatMessages = messages.map((msg) => _convertToMessage(msg)).toList();
    
    setState(() {
      _messages = chatMessages.reversed.toList(); // flutter_chat_ui expects newest first
      _isLoading = false;
    });
  }

  types.Message _convertToMessage(Map<String, dynamic> msg) {
    final isDoctor = msg['senderId'] == _doctor.id;
    final author = isDoctor ? _doctor : _patient;
    
    if (msg['fileUrl'] != null && msg['fileType'] == 'image') {
      // Handle image messages only
      return types.ImageMessage(
        author: author,
        createdAt: DateTime.parse(msg['timestamp']).millisecondsSinceEpoch,
        id: msg['_id'] ?? const Uuid().v4(),
        name: 'image',
        size: 0,
        uri: msg['fileUrl'],
      );
    } else {
      // Handle text messages
      return types.TextMessage(
        author: author,
        createdAt: DateTime.parse(msg['timestamp']).millisecondsSinceEpoch,
        id: msg['_id'] ?? const Uuid().v4(),
        text: msg['message'] ?? '',
      );
    }
  }

  void _handleSendPressed(types.PartialText message) async {
    if (_isSending) return; // Prevent multiple simultaneous sends
    
    setState(() {
      _isSending = true;
    });
    
    try {
      // Create a temporary message for immediate UI feedback
      final tempMessage = types.TextMessage(
        author: _doctor,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: message.text,
      );
      
      // Add message to UI immediately for better UX
      setState(() {
        _messages.insert(0, tempMessage);
      });
      
      // Send message via WebSocket for real-time delivery
      WebSocketService.sendMessage(widget.patientId, message.text);
      
    } catch (e) {
      _showErrorSnackBar('Error sending message: $e');
      // Remove the temporary message if sending failed
      setState(() {
        _messages.removeAt(0);
      });
    } finally {
      setState(() {
        _isSending = false;
      });
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _handleAttachmentPressed() {
    _handleImageSelection();
  }

  void _handleImageSelection() async {
    final picker = ImagePicker();
    final result = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1440,
    );

    if (result != null) {
      final file = File(result.path);
      await _uploadAndSendImage(file);
    }
  }

  Future<void> _uploadAndSendImage(File imageFile) async {
    // Show loading indicator
    _showLoadingSnackBar('Uploading image...');

    final fileUrl = await ChatService.uploadFile(imageFile.path);
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    if (fileUrl != null) {
      final success = await ChatService.sendMessage(
        patientId: widget.patientId,
        message: '',
        fileUrl: fileUrl,
        fileType: 'image',
      );

      if (success) {
        // Add image message to local list
        final message = types.ImageMessage(
          author: _doctor,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          id: const Uuid().v4(),
          name: imageFile.path.split('/').last,
          size: await imageFile.length(),
          uri: fileUrl,
        );

        setState(() {
          _messages.insert(0, message);
        });
      } else {
        _showErrorSnackBar('Failed to send image');
      }
    } else {
      _showErrorSnackBar('Failed to upload image');
    }
  }

 

  void _showLoadingSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const SizedBox(width: 16),
            Text(message),
          ],
        ),
        duration: const Duration(minutes: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.patientName,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const Text(
              'Patient',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.blue.shade600,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              setState(() {
                _isLoading = true;
              });
              await _loadMessages();
            },
            tooltip: 'Refresh messages',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_isSending)
                  Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.blue.shade50,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Sending message...',
                          style: TextStyle(
                            color: Colors.blue.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Chat(
                    messages: _messages,
                    onAttachmentPressed: _handleAttachmentPressed,
                    onSendPressed: _handleSendPressed,
                    user: _doctor,
                    theme: DefaultChatTheme(
                      primaryColor: Colors.blue.shade600,
                      secondaryColor: Colors.grey.shade100,
                      inputBackgroundColor: Colors.white,
                      inputTextColor: Colors.black87,
                      inputBorderRadius: BorderRadius.circular(24),
                    ),
                    showUserAvatars: true,
                    showUserNames: false,
                  ),
                ),
              ],
            ),
    );
  }
}