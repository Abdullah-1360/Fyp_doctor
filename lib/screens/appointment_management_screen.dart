import 'package:flutter/material.dart';
import '../services/appointment_service.dart';
import '../services/auth_service.dart';

class AppointmentManagementScreen extends StatefulWidget {
  const AppointmentManagementScreen({Key? key}) : super(key: key);

  @override
  State<AppointmentManagementScreen> createState() => _AppointmentManagementScreenState();
}

class _AppointmentManagementScreenState extends State<AppointmentManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> appointments = [];
  List<Map<String, dynamic>> filteredAppointments = [];
  bool isLoading = true;
  String? error;
  String selectedStatus = 'all';
  String searchQuery = '';
  Map<String, dynamic>? doctorInfo;

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      setState(() {
        isLoading = true;
        error = null;
      });

      // Load doctor info and appointments
      final doctorData = await AuthService.getDoctorInfo();
      final doctorId = doctorData['id']?.toString() ?? '';
      if (doctorId.isEmpty) {
        throw Exception('Doctor ID not found');
      }
      final appointmentsList = await AppointmentService.getDoctorAppointments(doctorId);

      setState(() {
        doctorInfo = doctorData;
        appointments = appointmentsList.map((appointment) => {
          'id': appointment.id,
          'userId': appointment.userId,
          'user': appointment.user?.toJson(),
          'appointmentDate': appointment.appointmentDate.toIso8601String(),
          'status': appointment.status,
          'notes': appointment.notes,
          'createdAt': appointment.createdAt.toIso8601String(),
        }).toList();
        _filterAppointments();
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to load appointments: $e';
        isLoading = false;
      });
    }
  }

  void _filterAppointments() {
    filteredAppointments = appointments.where((appointment) {
      final matchesStatus = selectedStatus == 'all' || 
          appointment['status']?.toLowerCase() == selectedStatus;
      final user = appointment['user'] as Map<String, dynamic>?;
      final patientName = user?['name'] ?? '';
      final matchesSearch = searchQuery.isEmpty ||
          patientName.toLowerCase().contains(searchQuery.toLowerCase()) ||
          appointment['notes']?.toLowerCase().contains(searchQuery.toLowerCase()) == true;
      
      return matchesStatus && matchesSearch;
    }).toList();

    // Sort by appointment date
    filteredAppointments.sort((a, b) {
      final dateA = DateTime.tryParse(a['appointmentDate'] ?? '') ?? DateTime.now();
      final dateB = DateTime.tryParse(b['appointmentDate'] ?? '') ?? DateTime.now();
      return dateA.compareTo(dateB);
    });
  }

  Future<void> _updateAppointmentStatus(String appointmentId, String newStatus) async {
    try {
      await AppointmentService.updateAppointmentStatus(appointmentId, newStatus);
      
      setState(() {
        final index = appointments.indexWhere((apt) => apt['_id'] == appointmentId);
        if (index != -1) {
          appointments[index]['status'] = newStatus;
        }
        _filterAppointments();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Appointment status updated to $newStatus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update appointment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.schedule;
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.help_outline;
    }
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appointment) {
    final status = appointment['status'] ?? 'pending';
    final appointmentDateTime = DateTime.tryParse(appointment['appointmentDate'] ?? '') ?? DateTime.now();
    final date = appointmentDateTime;
    final time = '${appointmentDateTime.hour.toString().padLeft(2, '0')}:${appointmentDateTime.minute.toString().padLeft(2, '0')}';
    final user = appointment['user'] as Map<String, dynamic>?;
    final patientName = user?['name'] ?? 'Unknown Patient';
    final reason = appointment['notes'] ?? 'No notes provided';
    final patientPhone = user?['email'] ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _getStatusColor(status).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        patientName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${date.day}/${date.month}/${date.year}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Icon(
                            Icons.access_time,
                            size: 16,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            time,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _getStatusColor(status).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getStatusIcon(status),
                        size: 16,
                        color: _getStatusColor(status),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        status.toUpperCase(),
                        style: TextStyle(
                          color: _getStatusColor(status),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.medical_information,
                        size: 16,
                        color: Colors.blue.shade600,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Reason:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    reason,
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (patientPhone.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.phone,
                          size: 16,
                          color: Colors.green.shade600,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          patientPhone,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (status.toLowerCase() != 'completed' && status.toLowerCase() != 'cancelled') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (status.toLowerCase() == 'pending') ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _updateAppointmentStatus(
                          appointment['_id'],
                          'confirmed',
                        ),
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('Confirm'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue,
                          side: const BorderSide(color: Colors.blue),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (status.toLowerCase() == 'confirmed') ...[
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _updateAppointmentStatus(
                          appointment['_id'],
                          'completed',
                        ),
                        icon: const Icon(Icons.check_circle, size: 16),
                        label: const Text('Complete'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _updateAppointmentStatus(
                        appointment['_id'],
                        'cancelled',
                      ),
                      icon: const Icon(Icons.cancel, size: 16),
                      label: const Text('Cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCard(String title, int count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    final statuses = ['all', 'pending', 'confirmed', 'completed', 'cancelled'];
    
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: statuses.length,
        itemBuilder: (context, index) {
          final status = statuses[index];
          final isSelected = selectedStatus == status;
          
          return Padding(
            padding: EdgeInsets.only(right: index < statuses.length - 1 ? 8 : 0),
            child: FilterChip(
              label: Text(
                status == 'all' ? 'All' : status.toUpperCase(),
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  selectedStatus = status;
                  _filterAppointments();
                });
              },
              backgroundColor: Colors.grey[200],
              selectedColor: Colors.blue.shade600,
              checkmarkColor: Colors.white,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Appointments',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: Colors.blue.shade600,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Appointments',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: Colors.blue.shade600,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.red.shade300,
              ),
              const SizedBox(height: 16),
              Text(
                error!,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.red.shade600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final pendingCount = appointments.where((apt) => apt['status'] == 'pending').length;
    final confirmedCount = appointments.where((apt) => apt['status'] == 'confirmed').length;
    final completedCount = appointments.where((apt) => apt['status'] == 'completed').length;
    final cancelledCount = appointments.where((apt) => apt['status'] == 'cancelled').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Appointments',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.blue.shade600,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
        ],
      ),
      body: Column(
        children: [
          // Stats Cards
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildStatsCard('Pending', pendingCount, Colors.orange, Icons.schedule),
                const SizedBox(width: 8),
                _buildStatsCard('Confirmed', confirmedCount, Colors.blue, Icons.check_circle_outline),
                const SizedBox(width: 8),
                _buildStatsCard('Completed', completedCount, Colors.green, Icons.check_circle),
                const SizedBox(width: 8),
                _buildStatsCard('Cancelled', cancelledCount, Colors.red, Icons.cancel),
              ],
            ),
          ),
          
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by patient name or reason...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                  _filterAppointments();
                });
              },
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildFilterChips(),
          ),
          
          const SizedBox(height: 16),
          
          // Appointments List
          Expanded(
            child: filteredAppointments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.event_busy,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          searchQuery.isNotEmpty || selectedStatus != 'all'
                              ? 'No appointments match your filters'
                              : 'No appointments found',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (searchQuery.isNotEmpty || selectedStatus != 'all') ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                searchQuery = '';
                                selectedStatus = 'all';
                                _searchController.clear();
                                _filterAppointments();
                              });
                            },
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: filteredAppointments.length,
                      itemBuilder: (context, index) {
                        return _buildAppointmentCard(filteredAppointments[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}