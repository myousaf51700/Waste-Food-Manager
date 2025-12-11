import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart'; // <-- Add this import

class ComplaintsBox extends StatefulWidget {
  const ComplaintsBox({super.key});

  @override
  State<ComplaintsBox> createState() => _ComplaintsBoxState();
}

class _ComplaintsBoxState extends State<ComplaintsBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _complaints = [];
  bool _isLoading = true;
  Map<String, dynamic>? _selectedComplaint;

  @override
  void initState() {
    super.initState();
    _fetchComplaints();
  }

  Future<void> _fetchComplaints() async {
    try {
      final response = await _supabase
          .from('notifications')
          .select('*')
          .eq('notification_type', 'Complaint')
          .order('created_at', ascending: false);

      setState(() {
        _complaints = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading complaints: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showComplaintDetails(Map<String, dynamic> complaint) {
    setState(() {
      _selectedComplaint = complaint;
    });
  }

  void _hideComplaintDetails() {
    setState(() {
      _selectedComplaint = null;
    });
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString).toLocal();
      return '${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Unknown date';
    }
  }

  String _getTimeAgo(String dateString) {
    try {
      final date = DateTime.parse(dateString).toLocal();
      final now = DateTime.now().toLocal();
      final difference = now.difference(date);

      if (difference.inMinutes < 1) return 'Just now';
      if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
      if (difference.inHours < 24) return '${difference.inHours}h ago';
      if (difference.inDays < 7) return '${difference.inDays}d ago';
      if (difference.inDays < 30) return '${(difference.inDays / 7).floor()}w ago';
      return '${(difference.inDays / 30).floor()}mo ago';
    } catch (e) {
      return 'Recently';
    }
  }

  Color _getStatusColor(int index) {
    final colors = [
      Color(0xff8FE1D7),
      Color(0xffFFB6C1),
      Color(0xffFFD700),
      Color(0xff98FB98),
      Color(0xffDDA0DD),
    ];
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xffF8FAFD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xff0662aa)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Complaints',
          style: TextStyle(
            color: Colors.black,
            fontFamily: 'RubikRegular',
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: Color(0xff0662aa)),
            onPressed: _fetchComplaints,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background Pattern
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xffF8FAFD),
                  Color(0xffE8F4F8),
                ],
              ),
            ),
          ),

          // Main Content
          _isLoading
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Lottie Animation instead of CircularProgressIndicator
                Lottie.asset(
                  'assets/images/loading.json',
                  width: 70,
                  height: 70,
                  fit: BoxFit.contain,
                ),
                SizedBox(height: 24),
                Text(
                  'Loading complaints...',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontFamily: 'RubikRegular',
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          )
              : _complaints.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.report_problem_outlined,
                  size: 80,
                  color: Colors.grey[400],
                ),
                SizedBox(height: 16),
                Text(
                  'No Complaints Found',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontFamily: 'RubikRegular',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'All complaints will appear here',
                  style: TextStyle(
                    color: Colors.grey[500],
                    fontFamily: 'RubikRegular',
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          )
              : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Info
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Color(0xff0662aa).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.feedback_outlined,
                          color: Color(0xff0662aa),
                          size: 24,
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Customer Feedback',
                              style: TextStyle(
                                color: Colors.black,
                                fontFamily: 'RubikRegular',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '${_complaints.length} complaint${_complaints.length != 1 ? 's' : ''} received',
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontFamily: 'RubikRegular',
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 20),

                // Complaints List
                Expanded(
                  child: ListView.builder(
                    itemCount: _complaints.length,
                    itemBuilder: (context, index) {
                      final complaint = _complaints[index];
                      return _buildComplaintCard(complaint, index);
                    },
                  ),
                ),
              ],
            ),
          ),

          // Complaint Detail Overlay
          if (_selectedComplaint != null) _buildComplaintDetailOverlay(),
        ],
      ),
    );
  }
  Widget _buildComplaintCard(Map<String, dynamic> complaint, int index) {
    final title = complaint['notification_title']?.toString() ?? 'No Title';
    final userName = complaint['restaurant_name']?.toString() ?? 'Unknown User';
    final timeAgo = _getTimeAgo(complaint['created_at']?.toString() ?? '');

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showComplaintDetails(complaint),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
              border: Border.all(
                color: _getStatusColor(index).withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 8,
                  height: 60,
                  decoration: BoxDecoration(
                    color: _getStatusColor(index),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                color: Colors.black,
                                fontFamily: 'RubikRegular',
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            timeAgo,
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontFamily: 'RubikRegular',
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.person_outline, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 4),
                          Text(
                            userName,
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontFamily: 'RubikRegular',
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Text(
                        complaint['message']?.toString() ?? 'No description',
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontFamily: 'RubikRegular',
                          fontSize: 14,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComplaintDetailOverlay() {
    // ... (unchanged – same as your original code)
    return Container(
      color: Colors.black54,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: Material(
            borderRadius: BorderRadius.circular(24),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: 500),
              padding: EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Color(0xff0662aa).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.report_problem_outlined, color: Color(0xff0662aa), size: 24),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: Colors.grey[600]),
                        onPressed: _hideComplaintDetails,
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Complaint Details',
                    style: TextStyle(
                      color: Colors.black,
                      fontFamily: 'RubikRegular',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 8),
                  Divider(color: Colors.grey[300]),
                  SizedBox(height: 20),
                  _buildDetailSection(
                    icon: Icons.person_outline,
                    title: 'Submitted By',
                    content: _selectedComplaint!['restaurant_name']?.toString() ?? 'Unknown User',
                  ),
                  SizedBox(height: 20),
                  _buildDetailSection(
                    icon: Icons.title,
                    title: 'Complaint Title',
                    content: _selectedComplaint!['notification_title']?.toString() ?? 'No Title',
                  ),
                  SizedBox(height: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.description_outlined, color: Color(0xff0662aa), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Description',
                            style: TextStyle(
                              color: Colors.black,
                              fontFamily: 'RubikRegular',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Color(0xffF8FAFD),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Text(
                          _selectedComplaint!['message']?.toString() ?? 'No description provided',
                          style: TextStyle(
                            color: Colors.grey[800],
                            fontFamily: 'RubikRegular',
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20),
                  _buildDetailSection(
                    icon: Icons.calendar_today_outlined,
                    title: 'Submitted On',
                    content: _formatDate(_selectedComplaint!['created_at']?.toString() ?? ''),
                  ),
                  SizedBox(height: 30),
                  Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Color(0xff0662aa),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xff0662aa).withOpacity(0.3),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextButton(
                      onPressed: _hideComplaintDetails,
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      ),
                      child: Text(
                        'Close Details',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'RubikRegular',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection({required IconData icon, required String title, required String content}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Color(0xff0662aa), size: 20),
            SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                color: Colors.black,
                fontFamily: 'RubikRegular',
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color(0xffF8FAFD),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            content,
            style: TextStyle(
              color: Colors.grey[800],
              fontFamily: 'RubikRegular',
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }
}