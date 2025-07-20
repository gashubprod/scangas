class PlaceFreshOrderButton extends StatelessWidget {
  const PlaceFreshOrderButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () {
        // Implement fresh order logic here
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.orangeAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
      ),
      child: const Text(
        "Place a Fresh Order",
        style: TextStyle(fontSize: 16, color: Colors.white),
      ),
    );
  }
}
