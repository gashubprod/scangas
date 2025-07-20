class ScanBoxWidget extends StatelessWidget {
  const ScanBoxWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        border: Border.all(
          color: Colors.blueAccent,
          width: 4,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: Text(
          "Scan QR",
          style: TextStyle(
            fontSize: 18,
            color: Colors.blueGrey,
          ),
        ),
      ),
    );
  }
}
