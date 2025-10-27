class User {
  final String id;
  final String username;
  final String email;
  final String role;
  final int loyaltyPoints;
  final bool isBlocked;
  final DateTime createdAt;
  final DateTime updatedAt;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.loyaltyPoints,
    required this.isBlocked,
    required this.createdAt,
    required this.updatedAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['_id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'user',
      loyaltyPoints: json['loyaltyPoints'] ?? 0,
      isBlocked: json['isBlocked'] ?? false,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'].toString()) 
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null 
          ? DateTime.parse(json['updatedAt'].toString()) 
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'username': username,
      'email': email,
      'role': role,
      'loyaltyPoints': loyaltyPoints,
      'isBlocked': isBlocked,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class Appointment {
  final String id;
  final String doctorId;
  final String userId;
  final User? user; // Populated user data
  final DateTime appointmentDate;
  final String status;
  final String notes;
  final DateTime createdAt;

  Appointment({
    required this.id,
    required this.doctorId,
    required this.userId,
    this.user,
    required this.appointmentDate,
    required this.status,
    required this.notes,
    required this.createdAt,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: json['_id']?.toString() ?? '',
      doctorId: json['doctorId'] is Map<String, dynamic> 
          ? json['doctorId']['_id']?.toString() ?? ''
          : json['doctorId']?.toString() ?? '',
      userId: json['userId'] is Map<String, dynamic> 
          ? json['userId']['_id']?.toString() ?? ''
          : json['userId']?.toString() ?? '',
      user: json['userId'] is Map<String, dynamic> 
          ? User.fromJson(json['userId'])
          : null,
      appointmentDate: json['appointmentDate'] != null 
          ? DateTime.parse(json['appointmentDate'].toString()) 
          : DateTime.now(),
      status: json['status']?.toString() ?? 'pending',
      notes: json['notes']?.toString() ?? '',
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'].toString()) 
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'doctorId': doctorId,
      'userId': userId,
      'appointmentDate': appointmentDate.toIso8601String(),
      'status': status,
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  // Helper method to get formatted date
  String get formattedDate {
    return '${appointmentDate.day}/${appointmentDate.month}/${appointmentDate.year}';
  }

  // Helper method to get formatted time
  String get formattedTime {
    final hour = appointmentDate.hour.toString().padLeft(2, '0');
    final minute = appointmentDate.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  // Helper method to check if appointment is today
  bool get isToday {
    final now = DateTime.now();
    return appointmentDate.year == now.year &&
           appointmentDate.month == now.month &&
           appointmentDate.day == now.day;
  }

  // Helper method to get status color
  String get statusColor {
    switch (status.toLowerCase()) {
      case 'pending':
        return '#FFA500'; // Orange
      case 'confirmed':
        return '#4CAF50'; // Green
      case 'cancelled':
        return '#F44336'; // Red
      case 'completed':
        return '#2196F3'; // Blue
      default:
        return '#9E9E9E'; // Grey
    }
  }
}