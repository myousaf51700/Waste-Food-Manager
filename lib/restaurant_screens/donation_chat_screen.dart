import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class DonationChatScreen extends StatefulWidget {
  final String donationId;
  final String donationName;
  final String partnerName;
  final String partnerUserId;
  final String userType; // 'restaurant' or 'ngo'
  final String quantity;
  final String expiresAt;

  const DonationChatScreen({
    super.key,
    required this.donationId,
    required this.donationName,
    required this.partnerName,
    required this.partnerUserId,
    required this.userType,
    required this.quantity,
    required this.expiresAt,
  });

  @override
  State<DonationChatScreen> createState() => _DonationChatScreenState();
}

class _DonationChatScreenState extends State<DonationChatScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  Timer? _timer;
  Duration _remainingTime = Duration.zero;
  late SharedPreferences _prefs;
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSubscription;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    _updateRemainingTime();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _updateRemainingTime();
        });
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _timer?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeChat() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadCachedMessages();
    await _loadMessages();
    _setupRealtimeSubscription();
    _markMessagesAsRead();
  }

  Future<void> _markMessagesAsRead() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      await _supabase.rpc(
          'mark_messages_as_read',
          params: {
            'p_donation_id': widget.donationId,
            'p_user_id': user.id
          }
      );
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }

  Future<void> _loadCachedMessages() async {
    try {
      final cachedMessagesKey = 'chat_messages_${widget.donationId}';
      final cachedMessagesJson = _prefs.getString(cachedMessagesKey);

      if (cachedMessagesJson != null && cachedMessagesJson.isNotEmpty) {
        final List<dynamic> messagesList = json.decode(cachedMessagesJson);
        setState(() {
          _messages = messagesList.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      print('Error loading cached messages: $e');
    }
  }

  Future<void> _saveMessagesToCache() async {
    try {
      final cachedMessagesKey = 'chat_messages_${widget.donationId}';
      await _prefs.setString(cachedMessagesKey, json.encode(_messages));
    } catch (e) {
      print('Error saving messages to cache: $e');
    }
  }

  void _updateRemainingTime() {
    try {
      final expires = DateTime.parse(widget.expiresAt).toUtc();
      final now = DateTime.now().toUtc();
      final difference = expires.difference(now);
      _remainingTime = difference.isNegative ? Duration.zero : difference;
    } catch (e) {
      _remainingTime = Duration.zero;
    }
  }

  String formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return "${twoDigits(d.inHours)}:${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}";
  }

  Future<void> _loadMessages() async {
    try {
      final response = await _supabase.rpc(
          'get_donation_chat_messages',
          params: {'donation_uuid': widget.donationId}
      );

      if (mounted) {
        // Sort messages by created_at in ascending order (oldest first)
        final List<Map<String, dynamic>> loadedMessages = (response as List).cast<Map<String, dynamic>>();
        loadedMessages.sort((a, b) {
          final timeA = DateTime.parse(a['created_at'] ?? '');
          final timeB = DateTime.parse(b['created_at'] ?? '');
          return timeA.compareTo(timeB);
        });

        setState(() {
          _messages = loadedMessages;
          _isLoading = false;
        });
        await _saveMessagesToCache();
        _scrollToBottom();
      }
    } catch (e) {
      print('Error loading messages: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _setupRealtimeSubscription() {
    _messagesSubscription = _supabase
        .from('donation_messages')
        .stream(primaryKey: ['id'])
        .eq('donation_id', widget.donationId)
        .order('created_at')
        .listen((List<Map<String, dynamic>> newMessages) async {
      if (mounted) {
        // Sort messages by created_at in ascending order (oldest first)
        newMessages.sort((a, b) {
          final timeA = DateTime.parse(a['created_at'] ?? '');
          final timeB = DateTime.parse(b['created_at'] ?? '');
          return timeA.compareTo(timeB);
        });

        setState(() {
          _messages = newMessages;
        });
        await _saveMessagesToCache();
        _scrollToBottom();

        // Mark new messages as read when they arrive
        await _markMessagesAsRead();
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
    });

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      await _supabase.from('donation_messages').insert({
        'donation_id': widget.donationId,
        'sender_id': user.id,
        'message_text': _messageController.text.trim(),
      });

      _messageController.clear();
    } catch (e) {
      print('Error sending message: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send message: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  String _formatMessageTime(String dateTimeStr) {
    try {
      final dateTime = DateTime.parse(dateTimeStr).toLocal();
      final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour < 12 ? 'AM' : 'PM';
      return '$hour:$minute $period';
    } catch (e) {
      return 'Unknown';
    }
  }

  bool _shouldShowTime(int index) {
    if (index == 0) return true;

    final currentMessage = _messages[index];
    final previousMessage = _messages[index - 1];

    final currentTime = DateTime.parse(currentMessage['created_at'] ?? '');
    final previousTime = DateTime.parse(previousMessage['created_at'] ?? '');

    // Show time if difference is more than 5 minutes
    return currentTime.difference(previousTime).inMinutes > 5;
  }

  Widget _buildMessageBubble(Map<String, dynamic> message, int index) {
    final isMe = message['sender_id'] == _supabase.auth.currentUser?.id;
    final messageTime = _formatMessageTime(message['created_at'] ?? '');
    final showTime = _shouldShowTime(index);

    return Column(
      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (showTime)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  messageTime,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.grey,
                  ),
                ),
              ),
            ),
          ),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) ...[
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.grey[300],
                  child: Text(
                    widget.partnerName[0].toUpperCase(),
                    style: const TextStyle(fontSize: 12, color: Colors.black),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Column(
                  crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: isMe ? Colors.blue : Colors.grey[200],
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message['message_text'] ?? '',
                            style: TextStyle(
                              color: isMe ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            messageTime,
                            style: TextStyle(
                              fontSize: 10,
                              color: isMe ? Colors.white.withOpacity(0.7) : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (isMe) ...[
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.blue[200],
                  child: const Icon(Icons.person, size: 16, color: Colors.white),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.donationName),
            Text(
              '${widget.partnerName} • ${widget.quantity} kg',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Timer section
          Container(
            padding: const EdgeInsets.all(12),
            color: _remainingTime.inSeconds > 0 ? Colors.orange[100] : Colors.red[100],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.access_time,
                  color: _remainingTime.inSeconds > 0 ? Colors.orange : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  _remainingTime.inSeconds > 0
                      ? 'Expires in: ${formatDuration(_remainingTime)}'
                      : 'EXPIRED',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _remainingTime.inSeconds > 0 ? Colors.orange : Colors.red,
                  ),
                ),
              ],
            ),
          ),

          // Messages section
          Expanded(
            child: _isLoading
                ? Center(
              child: Lottie.asset(
                'assets/images/loading.json',
                width: 100,
                height: 100,
                fit: BoxFit.contain,
              ),
            )
                : _messages.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.chat,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No messages yet',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start the conversation!',
                    style: TextStyle(
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
                : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return _buildMessageBubble(_messages[index], index);
              },
            ),
          ),

          // Input section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[100],
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: _sendMessage,
                    icon: _isSending
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                        : const Icon(Icons.send, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}