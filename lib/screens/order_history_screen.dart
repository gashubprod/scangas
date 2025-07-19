import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  final List<Map<String, String>> _orders = const [
    {
      'size': '13kg',
      'price': 'KES 2,500',
      'status': 'Delivered',
      'date': 'Jul 12, 2025',
    },
    {
      'size': '6kg',
      'price': 'KES 1,200',
      'status': 'Pending',
      'date': 'Jul 14, 2025',
    },
    {
      'size': '3kg',
      'price': 'KES 700',
      'status': 'Delivered',
      'date': 'Jul 05, 2025',
    },
  ];

  Color _statusColor(String status) => status == 'Delivered' ? Colors.green : Colors.orange;

  IconData _statusIcon(String status) => status == 'Delivered' ? Icons.check_circle : Icons.access_time;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.deepOrange,
        title: const Text("Order History"),
      ),
      body: ListView.builder(
        itemCount: _orders.length,
        padding: const EdgeInsets.all(16),
        itemBuilder: (context, index) {
          final order = _orders[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Icon(
                _statusIcon(order['status']!),
                color: _statusColor(order['status']!),
                size: 32,
              ),
              title: Text(
                '${order['size']} - ${order['price']}',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${order['status']} • ${order['date']}',
                style: GoogleFonts.poppins(),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {}, // future: view details or reorder
            ),
          );
        },
      ),
    );
  }
}