import 'package:supabase_flutter/supabase_flutter.dart';

class AuthServices {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Sign Up (simplified: no email confirmation/redirect needed)
  Future<AuthResponse> signUp(String email, String password) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      throw Exception('Sign up failed: $e');
    }
  }

  // Email/Password Login
  Future<AuthResponse> login(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      throw Exception('Login failed: $e');
    }
  }

  // Sign Out
  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      throw Exception('Sign out failed: $e');
    }
  }

  // Get user role and permitted status - USED BY BOTH AuthWrapper AND main.dart notification handler
  Future<Map<String, dynamic>> getUserRole(String userId) async {
    try {
      final response = await _supabase
          .from('user_roles')
          .select('role, permitted')
          .eq('user_id', userId)
          .single();
      return {
        'role': response['role'],
        'permitted': response['permitted'],
      };
    } catch (e) {
      throw Exception('Failed to get user role: $e');
    }
  }

  // Register NGO
  Future<void> registerNgo({
    required String name,
    required String phone,
    required String license,
    required String email,
    required String password,
    required String city,
    required String missionVision,
  }) async {
    try {
      // Sign up
      final authResponse = await signUp(email, password);
      final userId = authResponse.user?.id;
      if (userId == null) throw Exception('Signup failed');
      // Insert user role (permitted=false for pending)
      await _supabase.from('user_roles').insert({
        'user_id': userId,
        'role': 'ngo',
        'permitted': false,
      });
      // Insert shared profile fields
      await _supabase.from('user_profiles').insert({
        'user_id': userId,
        'phone': phone,
        'city': city,
        'profile_pic_url': '', // Add upload later
        'background_pic_url': '',
      });
      // Insert NGO-specific details
      await _supabase.from('ngo_profiles').insert({
        'user_id': userId,
        'name': name,
        'license': license,
        'mission_vision': missionVision,
      });
    } catch (e) {
      // If insert fails (e.g., duplicate), sign out the user
      await signOut();
      rethrow;
    }
  }

  // Register Restaurant
  Future<void> registerRestaurant({
    required String displayName,
    required String legalName,
    required String licenseNumber,
    required String phone,
    required String city,
    required String address,
    required String email,
    required String password,
  }) async {
    try {
      // Sign up
      final authResponse = await signUp(email, password);
      final userId = authResponse.user?.id;
      if (userId == null) throw Exception('Signup failed');
      // Insert user role (permitted=false for pending)
      await _supabase.from('user_roles').insert({
        'user_id': userId,
        'role': 'restaurant',
        'permitted': false,
      });
      // Insert shared profile fields
      await _supabase.from('user_profiles').insert({
        'user_id': userId,
        'phone': phone,
        'city': city,
        'profile_pic_url': '', // Add upload later
        'background_pic_url': '',
      });
      // Insert restaurant-specific details
      await _supabase.from('restaurant_profiles').insert({
        'user_id': userId,
        'display_name': displayName,
        'legal_name': legalName,
        'license_number': licenseNumber,
        'address': address,
      });
    } catch (e) {
      // If insert fails (e.g., duplicate), sign out the user
      await signOut();
      rethrow;
    }
  }

  Future<void> deleteUser(String userId) async {
    try {
      // Delete from user_roles (this will remove from pending_users_view)
      await _supabase
          .from('user_roles')
          .delete()
          .eq('user_id', userId);

      // Delete from user_profiles
      await _supabase
          .from('user_profiles')
          .delete()
          .eq('user_id', userId);

      // Delete from role-specific tables
      await _supabase
          .from('restaurant_profiles')
          .delete()
          .eq('user_id', userId);

      await _supabase
          .from('ngo_profiles')
          .delete()
          .eq('user_id', userId);

    } catch (e) {
      throw Exception('Failed to delete user: $e');
    }
  }

  Future<void> approveUser(String userId) async {
    try {
      await _supabase
          .from('user_roles')
          .update({'permitted': true})
          .eq('user_id', userId);

    } catch (e) {
      throw Exception('Failed to approve user: $e');
    }
  }
}