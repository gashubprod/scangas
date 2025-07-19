import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _selectedPayment = 'M-Pesa';

  void _confirmPayment() {
    debugPrint('Payment Method: $_selectedPayment');
    Navigator.pushNamed(context, '/receipt');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.deepOrange,
        title: const Text("Payment"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Image.asset(
                'assets/mascot.png',
                height: 100,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Order Summary",
              style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            _infoRow("Gas Cylinder", "Total 13kg"),
            _infoRow("Location", "Lat: -1.29, Lng: 36.81"),
            _infoRow("Total Amount", "KES 2,500"),
            const SizedBox(height: 24),
            Text(
              "Select Payment Method",
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            RadioListTile<String>(
              value: 'M-Pesa',
              groupValue: _selectedPayment,
              onChanged: (val) => setState(() => _selectedPayment = val!),
              title: const Text("M-Pesa"),
            ),
            RadioListTile<String>(
              value: 'Cash on Delivery',
              groupValue: _selectedPayment,
              onChanged: (val) => setState(() => _selectedPayment = val!),
              title: const Text("Cash on Delivery"),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _confirmPayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "CONFIRM & PAY",
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String title, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: GoogleFonts.poppins()),
            Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}
