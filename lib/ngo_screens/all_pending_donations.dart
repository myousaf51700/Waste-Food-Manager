// lib/ngo_screens/all_pending_donations.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AllPendingDonations extends StatelessWidget {
  const AllPendingDonations({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase
          .from('donations')
          .stream(primaryKey: ['id'])
          .eq('status', 'pending')
          .order('created_at', ascending: false),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('No pending donations available'));
        }
        final donations = snapshot.data!;
        return RefreshIndicator(
          onRefresh: () async {
            // Refresh stream will auto-update, but can add explicit refresh if needed
          },
          child: ListView.builder(
            itemCount: donations.length,
            itemBuilder: (context, index) {
              final donation = donations[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  title: Text(donation['food_name'] ?? 'Unknown Food'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quantity: ${donation['quantity_kg']} kg'),
                      Text('Location: ${donation['pickup_location']}'),
                      Text('Duration: ${donation['available_duration_hours']} hours'),
                    ],
                  ),
                  trailing: donation['food_image_url'] != null
                      ? const Icon(Icons.image)
                      : null,
                  onTap: () {
                    // Navigate to donation details if needed
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}