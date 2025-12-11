import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class OneSignalNotificationHelper {
  // ✅ USE YOUR ACTUAL CREDENTIALS
  static const String _onesignalAppId = '864630d5-e19e-4e59-8036-126f9fbdd2cd';
  static const String _onesignalRestApiKey = 'os_v2_app_qzddbvpbtzhftabwcjxz7poszx2k3vn3zifeos5ue54v2kfrbvchiurnt4wsm3fuqsuofzpkxbkizau6ys3fpygdmdbdi77n44ejhia';

  // Send donation notification to ALL users via OneSignal
  static Future<void> sendDonationNotification({
    required String foodName,
    required String restaurantId,
    required String restaurantName,
    required String location,
    required double quantity,
  }) async {
    try {
      await _sendOneSignalNotification(
        title: '🍕 New Food Donation!',
        message: '$restaurantName donated $quantity kg of $foodName',
        data: {
          'type': 'new_donation',
          'food_name': foodName,
          'restaurant_id': restaurantId,
          'restaurant_name': restaurantName,
          'location': location,
          'quantity': quantity.toString(),
          'timestamp': DateTime.now().toIso8601String(),
          'screen': 'notifications', // Add this to redirect to notifications screen
        },
      );

    } catch (e) {
      print('Error sending notification: $e');
    }
  }

  // Core OneSignal notification sending method
  static Future<void> _sendOneSignalNotification({
    required String title,
    required String message,
    required Map<String, dynamic> data,
  }) async {
    try {
      // Prepare the request body
      final Map<String, dynamic> body = {
        'app_id': _onesignalAppId,
        'headings': {'en': title},
        'contents': {'en': message},
        'data': data,
        'included_segments': ['All'], // Send to ALL users
        'priority': 10, // High priority
      };

      // Make HTTP POST request to OneSignal API
      final response = await http.post(
        Uri.parse('https://onesignal.com/api/v1/notifications'),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Basic $_onesignalRestApiKey',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print('Notification sent successfully: ${responseData['id']}');
      } else {
        print('OneSignal API error: ${response.statusCode} - ${response.body}');
        throw Exception('OneSignal API error: ${response.statusCode}');
      }

    } catch (e) {
      print('Exception sending notification: $e');
      throw e;
    }
  }

  // Fetch restaurant name from Supabase
  static Future<String> fetchRestaurantName(String restaurantId) async {
    try {
      final supabase = Supabase.instance.client;

      final response = await supabase
          .from('restaurant_profiles')
          .select('display_name')
          .eq('user_id', restaurantId)
          .single();

      if (response['display_name'] != null) {
        return response['display_name'];
      } else {
        return 'Local Restaurant';
      }
    } catch (e) {
      return 'Local Restaurant';
    }
  }
}