/// App-wide constants for the ScanGas application
class AppConstants {
  // App Information
  static const String appName = 'ScanGas';
  static const String tagline = 'Your Gas Buddy!';
  
  // Asset Paths
  static const String mascotPath = 'assets/home_mascot.png';
  static const String signUpMascotPath = 'assets/sign_up_mascot.png';
  static const String otpMascotPath = 'assets/otp_mascot.png';
  static const String proGas6kgPath = 'assets/progas_6kg.png';
  static const String appIconPath = 'assets/icon.png';
  
  // Route Names
  static const String signUpRoute = '/signup';
  static const String otpRoute = '/otp';
  static const String homeRoute = '/home';
  static const String freshOrderRoute = '/fresh_order';
  static const String confirmOrderRoute = '/confirm_order';
  static const String trackingRoute = '/track';
  static const String paymentRoute = '/payment';
  static const String receiptRoute = '/receipt';
  static const String orderHistoryRoute = '/order-history';
  
  // Animation Durations
  static const Duration defaultAnimationDuration = Duration(milliseconds: 300);
  static const Duration longAnimationDuration = Duration(milliseconds: 800);
  static const Duration shortAnimationDuration = Duration(milliseconds: 200);
  
  // UI Constants
  static const double defaultPadding = 20.0;
  static const double smallPadding = 12.0;
  static const double largePadding = 32.0;
  static const double defaultRadius = 16.0;
  static const double largeRadius = 24.0;
  static const double buttonHeight = 56.0;
  static const double smallButtonHeight = 48.0;
  
  // Responsive Breakpoints
  static const double smallScreenHeight = 700.0;
  static const double verySmallScreenHeight = 600.0;
  
  // Sample Data (for MVP)
  static const String sampleGasType = 'ProGas';
  static const String sampleGasWeight = '6kg';
  static const String samplePrice = 'KES 1,300';
  static const String sampleLocation = 'Home, Ngara';
  static const String samplePhoneNumber = '+254 7xx xxx xxx';
  
  // Sample numeric values for calculations
  static const double samplePriceValue = 1300.0;
  static const double sampleDeliveryFee = 150.0;
  static const double sampleTotalPrice = samplePriceValue + sampleDeliveryFee;
  
  // Messages
  static const String welcomeMessage = "Hi, I'm your\nGas Buddy!";
  static const String welcomeMessageWithName = "Hi {nickname},\nI'm your Gas Buddy!";
  static const String readyToOrderMessage = "Ready to order?\nChoose below.";
  static const String termsMessage = "By hitting Continue, you agree with our terms\nand conditions.";
  static const String otpInstructionsMessage = "Enter the 6-digit code sent to\n+254 7xx xxx xxx";
  
  // Timer Settings
  static const int otpTimerDuration = 30; // seconds
  
  // Validation Constants
  static const int otpLength = 6;
  static const int minNameLength = 2;
  static const int minPhoneLength = 10;
}