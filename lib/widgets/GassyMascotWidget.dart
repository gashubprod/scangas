class GassyMascotWidget extends StatelessWidget {
  const GassyMascotWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/gassy.png',
          width: 120,
          height: 120,
        ),
      ],
    );
  }
}
