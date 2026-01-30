import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import '../core/theme/app_colors.dart';
import '../core/utils/snackbar_helper.dart';
import '../core/services/order_tracking_service.dart';
import '../core/services/api_service.dart';
import '../core/config/api_config.dart';
import 'driver_tracking_screen.dart';

/// Order status screen that shows order progression until driver accepts
class OrderStatusScreen extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const OrderStatusScreen({
    Key? key,
    required this.orderData,
  }) : super(key: key);

  @override
  State<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends State<OrderStatusScreen>
    with TickerProviderStateMixin {
  
  // Animation controllers
  late AnimationController _pulseController;
  late AnimationController _progressController;
  late AnimationController _fadeController;
  
  // Animations
  late Animation<double> _pulseAnimation;
  late Animation<double> _progressAnimation;
  late Animation<double> _fadeAnimation;
  
  // Status management
  String _currentStatus = 'Order Placed';
  String _statusDescription = 'We\'re processing your order...';
  int _currentStep = 0;
  bool _driverAssigned = false;
  bool _driverAccepted = false;
  late DateTime _orderStartTime;
  
  // Timers and services
  Timer? _statusTimer;
  Timer? _simulationTimer;
  final OrderTrackingService _trackingService = OrderTrackingService.instance;
  
  // Stream subscriptions
  StreamSubscription? _orderStatusSubscription;
  StreamSubscription? _driverUpdateSubscription;
  
  // Order progression steps
  final List<OrderStep> _orderSteps = [
    OrderStep(
      title: 'Order Placed',
      description: 'Your order has been confirmed',
      icon: Icons.receipt_long,
      duration: Duration(seconds: 2),
    ),
    OrderStep(
      title: 'Vendor Notified',
      description: 'Gas vendor has been notified',
      icon: Icons.store,
      duration: Duration(seconds: 3),
    ),
    OrderStep(
      title: 'Finding Driver',
      description: 'Looking for the best driver for you',
      icon: Icons.search,
      duration: Duration(seconds: 8),
    ),
    OrderStep(
      title: 'Driver Found',
      description: 'A driver has been assigned to your order',
      icon: Icons.person_pin_circle,
      duration: Duration(seconds: 2),
    ),
    OrderStep(
      title: 'Driver Accepted',
      description: 'Your driver is on the way!',
      icon: Icons.check_circle,
      duration: Duration(seconds: 1),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _orderStartTime = DateTime.now(); // FIX: Initialize order start time
    _setupAnimations();
    _setupRealTimeTracking();
    _startOrderProgression();
    _startPollingForDriverAcceptance();
  }

  void _startPollingForDriverAcceptance() {
    // Poll the backend every 5 seconds to check if order was accepted
    Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted || _driverAccepted) {
        timer.cancel();
        return;
      }
      _checkOrderStatus();
    });
  }

  Future<void> _checkOrderStatus() async {
    try {
      final orderId = widget.orderData['id']?.toString();
      if (orderId == null) return;

      print('📡 Polling check for order: $orderId');

      // REAL BACKEND INTEGRATION: Check order status via DIRECT ORDER SERVICE
      final authToken = await _getAuthToken();
      if (authToken.isEmpty) {
        print('📡 No auth token available, skipping polling check');
        return;
      }

      // Use customer order status endpoint - auth required for /v1 routes
      final url = '${ApiConfig.dispatchServiceUrl}/v1/order-status/$orderId';
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $authToken',
      };
      print('📡 Making request to: $url');
      print('📡 With Authorization header: Bearer ${authToken.substring(0, 20)}...');

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      print('📡 API Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('📡 API Response body: $data');

        // NEW: Handle direct order status response format
        if (data['success'] == true && data['order_id'] == orderId) {
          final orderStatus = data['status']?.toString() ?? '';
          final driverAccepted = data['driver_accepted'] == true;

          print('📡 Order status: $orderStatus, Driver accepted: $driverAccepted');

          // Check if driver accepted the order
          if (driverAccepted && !_driverAccepted) {
            print('✅ REAL DRIVER ACCEPTANCE DETECTED! Order status: $orderStatus');

            // Extract driver info if available
            final driverInfo = data['driver_info'] as Map<String, dynamic>?;
            final driverId = driverInfo?['driver_id']?.toString();
            final driverName = driverInfo?['driver_name']?.toString();
            final driverPhone = driverInfo?['driver_phone']?.toString();

            print('🔍 Driver info from API: id=$driverId, name=$driverName, phone=$driverPhone');

            // Use driver details from order-status API if available
            if (driverId != null && driverName != null && driverName.isNotEmpty) {
              // Store driver details in orderData to pass to tracking screen
              widget.orderData['driver_id'] = driverId;
              widget.orderData['driver_name'] = driverName;
              widget.orderData['driver_phone'] = driverPhone;

              print('✅ Using driver details from order-status API: $driverName');
              _onDriverAccepted(
                'Driver $driverName has accepted your order!',
                driverName: driverName,
              );
            } else if (driverId != null) {
              // Fallback: Fetch full driver details from profile service
              print('⚠️ Driver name not in order-status response, fetching from profile service');
              await _fetchDriverDetailsAndNavigate(driverId);
            } else {
              _onDriverAccepted(
                'Driver has accepted your order!',
                driverName: 'Your Driver'
              );
            }
          } else {
            print('📡 Order status: $orderStatus (not accepted yet)');
          }
        } else {
          print('📡 Order not found in response');
        }
      } else {
        print('📡 API request failed with status: ${response.statusCode}');
        print('📡 Response body: ${response.body}');
      }

    } catch (e) {
      print('📡 Polling check failed: $e');
    }
  }

  Future<String> _getAuthToken() async {
    try {
      // Initialize ApiService if needed and get current auth token
      final apiService = ApiService();
      await apiService.initialize();

      final token = apiService.authToken;
      print('🔑 Auth token status: ${token != null ? "Token available (${token.substring(0, 20)}...)" : "No token found"}');

      if (token == null || token.isEmpty) {
        print('❌ No auth token available - user may need to re-login');
        // Try to reload token from storage
        await apiService.initialize();
        final reloadedToken = apiService.authToken;
        if (reloadedToken != null && reloadedToken.isNotEmpty) {
          print('✅ Reloaded token from storage');
          return reloadedToken;
        }
        return '';
      }

      return token;
    } catch (e) {
      print('❌ Error getting auth token: $e');
      return '';
    }
  }

  void _setupRealTimeTracking() {
    // Start real-time tracking for this order
    final orderId = widget.orderData['id']?.toString();
    if (orderId != null) {
      _trackingService.startTracking(orderId);
      
      // Listen for order status updates
      _orderStatusSubscription = _trackingService.orderStatusUpdates.listen((update) {
        _handleOrderStatusUpdate(update);
      });
      
      // Listen for driver updates
      _driverUpdateSubscription = _trackingService.driverUpdates.listen((driverUpdate) {
        _handleDriverUpdate(driverUpdate);
      });
      
      print('🔄 Started real-time tracking for order: $orderId');
    }
  }

  void _setupAnimations() {
    // Pulse animation for status indicator
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));
    _pulseController.repeat(reverse: true);

    // Progress animation
    _progressController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOut,
    ));

    // Fade animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    ));

    _fadeController.forward();
  }

  void _startOrderProgression() {
    _progressToNextStep();
  }

  void _progressToNextStep() {
    if (_currentStep < _orderSteps.length) {
      final currentOrderStep = _orderSteps[_currentStep];
      
      setState(() {
        _currentStatus = currentOrderStep.title;
        _statusDescription = currentOrderStep.description;
      });

      // Animate progress
      _progressController.forward();

      // Special handling for different steps
      if (_currentStep == 2) { // Finding Driver step
        _simulateDriverSearch();
      }

      // Only auto-progress for the first 3 steps, then wait for driver acceptance
      if (_currentStep < 3) {
        _statusTimer = Timer(currentOrderStep.duration, () {
          if (mounted) {
            _currentStep++;
            
            if (_currentStep == 3) { // Driver Found - now wait for manual acceptance
              _driverAssigned = true;
              _waitForDriverAcceptance();
            } else {
              _progressController.reset();
              _progressToNextStep();
            }
          }
        });
      }

      // Haptic feedback for important steps
      if (_currentStep == 0 || _currentStep == 3 || _currentStep == 4) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    }
  }

  /// Wait for actual driver acceptance from backend via WebSocket
  void _waitForDriverAcceptance() {
    setState(() {
      _currentStatus = 'Driver Found';
      _statusDescription = 'Waiting for driver to accept your order...';
    });

    // Real WebSocket connection is already listening for driver_accepted events
    // Show periodic status updates to keep user engaged while waiting
    _showDriverAcceptanceUpdates();
    
    print('⏳ Waiting for real driver acceptance via WebSocket...');
  }

  /// Show periodic updates while waiting for driver acceptance
  void _showDriverAcceptanceUpdates() {
    const updateMessages = [
      'Driver is reviewing your order...',
      'Checking driver availability...',
      'Driver is en route to accept...',
      'Almost ready to start delivery...',
    ];

    int messageIndex = 0;
    Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted && _currentStep == 3 && !_driverAccepted) {
        if (messageIndex < updateMessages.length) {
          setState(() {
            _statusDescription = updateMessages[messageIndex];
          });
          messageIndex++;
        } else {
          setState(() {
            _statusDescription = 'Still waiting for driver acceptance...';
          });
        }
      } else {
        timer.cancel();
      }
    });
  }

  /// Handle real-time order status updates from WebSocket
  void _handleOrderStatusUpdate(OrderStatusUpdate update) {
    print('📨 Received order status update: ${update.status} - ${update.message}');
    
    switch (update.status) {
      case 'driver_assigned':
        if (_currentStep < 3) {
          setState(() {
            _currentStep = 3;
            _driverAssigned = true;
            _currentStatus = 'Driver Found';
            _statusDescription = update.message;
          });
          _progressController.reset();
          _progressController.forward();
          _waitForDriverAcceptance();
        }
        break;
        
      case 'driver_accepted':
        _onDriverAccepted(update.message, driverName: update.driverInfo?.driverName);
        break;
        
      case 'picked_up':
      case 'enroute':
      case 'delivered':
        // These will be handled in the tracking screen
        break;
        
      case 'cancelled':
        _showOrderCancelled(update.message);
        break;
    }
  }

  /// Handle driver information updates
  void _handleDriverUpdate(DriverUpdate driverUpdate) {
    print('🚗 Received driver update: ${driverUpdate.driverName}');
    
    if (_driverAssigned && !_driverAccepted) {
      setState(() {
        _statusDescription = 'Driver ${driverUpdate.driverName} is reviewing your order...';
      });
    }
  }

  /// Fetch full driver details from profile service and navigate
  Future<void> _fetchDriverDetailsAndNavigate(String driverId) async {
    try {
      print('🔍 Fetching driver details for: $driverId');

      final authToken = await _getAuthToken();
      if (authToken.isEmpty) {
        _onDriverAccepted('Driver has accepted your order!', driverName: 'Your Driver');
        return;
      }

      // Fetch driver profile from profile service
      final url = '${ApiConfig.profileServiceUrl}/v1/users/$driverId';
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final driverName = data['full_name']?.toString() ?? data['name']?.toString() ?? 'Your Driver';
        final driverPhone = data['phone']?.toString();

        print('✅ Got driver details: $driverName, $driverPhone');

        // Store driver details in orderData to pass to tracking screen
        widget.orderData['driver_name'] = driverName;
        widget.orderData['driver_phone'] = driverPhone;
        widget.orderData['driver_id'] = driverId;

        _onDriverAccepted(
          'Driver $driverName has accepted your order!',
          driverName: driverName,
        );
      } else {
        print('⚠️ Failed to fetch driver details: ${response.statusCode}');
        widget.orderData['driver_id'] = driverId;
        _onDriverAccepted('Driver has accepted your order!', driverName: 'Your Driver');
      }
    } catch (e) {
      print('❌ Error fetching driver details: $e');
      widget.orderData['driver_id'] = driverId;
      _onDriverAccepted('Driver has accepted your order!', driverName: 'Your Driver');
    }
  }

  /// Handle driver acceptance event (called from WebSocket)
  void _onDriverAccepted(String message, {String? driverName}) {
    if (!_driverAccepted) { // Prevent multiple calls
      setState(() {
        _currentStep = 4;
        _driverAccepted = true;
        _currentStatus = 'Driver Accepted';
        _statusDescription = driverName != null 
            ? 'Driver $driverName has accepted your order!'
            : 'Your driver has accepted the order!';
      });

      _progressController.reset();
      _progressController.forward();
      
      HapticFeedback.mediumImpact();
      
      // Stop any pending timers since we got real acceptance
      _statusTimer?.cancel();
      _simulationTimer?.cancel();
      
      // Navigate to tracking after brief delay
      Timer(const Duration(seconds: 2), () {
        if (mounted) {
          _navigateToTracking();
        }
      });
      
      print('✅ REAL DRIVER ACCEPTANCE RECEIVED: ${driverName ?? 'Unknown Driver'}');
    }
  }

  /// Show order cancellation
  void _showOrderCancelled(String reason) {
    setState(() {
      _currentStatus = 'Order Cancelled';
      _statusDescription = reason;
    });
    
    // Show cancellation dialog
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Order Cancelled'),
            content: Text(reason),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop(); // Return to previous screen
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    });
  }

  void _simulateDriverSearch() {
    // Add some randomization to make it feel more realistic
    final random = Random();
    const searchMessages = [
      'Checking nearby drivers...',
      'Found 3 drivers in your area...',
      'Selecting best driver for you...',
      'Driver is reviewing your order...',
    ];

    int messageIndex = 0;
    _simulationTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted && messageIndex < searchMessages.length && _currentStep == 2) {
        setState(() {
          _statusDescription = searchMessages[messageIndex];
        });
        messageIndex++;
        
        if (messageIndex >= searchMessages.length) {
          timer.cancel();
        }
      } else {
        timer.cancel();
      }
    });
  }

  void _navigateToTracking() {
    // Small delay for better UX
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => 
                DriverTrackingScreen(orderData: widget.orderData),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              const begin = Offset(1.0, 0.0);
              const end = Offset.zero;
              const curve = Curves.ease;

              var tween = Tween(begin: begin, end: end).chain(
                CurveTween(curve: curve),
              );

              return SlideTransition(
                position: animation.drive(tween),
                child: child,
              );
            },
            transitionDuration: const Duration(milliseconds: 400),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: FadeTransition(
          opacity: _fadeAnimation,
          child: SafeArea(
            child: Column(
              children: [
                // Custom App Bar
                _buildAppBar(screenHeight, screenWidth),
                
                // Main Content - Use ListView to prevent overflow completely
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.06,
                      vertical: screenHeight * 0.02,
                    ),
                    children: [
                      // Order Summary Card
                      _buildOrderSummaryCard(screenHeight, screenWidth),
                      
                      SizedBox(height: screenHeight * 0.02), // Further reduced
                      
                      // Status Indicator
                      _buildStatusIndicator(screenHeight),
                      
                      SizedBox(height: screenHeight * 0.015), // Further reduced
                      
                      // Status Text
                      _buildStatusText(screenHeight),
                      
                      SizedBox(height: screenHeight * 0.02), // Further reduced
                      
                      // Progress Steps
                      _buildProgressSteps(screenHeight, screenWidth),
                      
                      // Flexible spacer that adapts to content
                      SizedBox(height: screenHeight * 0.02), // Further reduced
                      
                      // Bottom Actions
                      _buildBottomActions(screenHeight, screenWidth),
                      
                      // Add bottom padding for safety
                      SizedBox(height: screenHeight * 0.03), // Extra padding at bottom
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(double screenHeight, double screenWidth) {
    return Container(
      height: screenHeight * 0.08,
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Row(
        children: [
          Container(
            width: screenHeight * 0.05,
            height: screenHeight * 0.05,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(screenHeight * 0.025),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: screenHeight * 0.018,
                  offset: Offset(0, screenHeight * 0.006),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(screenHeight * 0.025),
                onTap: () => _showCancelDialog(),
                child: Icon(
                  Icons.close,
                  color: const Color(0xFF1B4B66),
                  size: screenHeight * 0.025,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                'Order Status',
                style: TextStyle(
                  fontSize: screenHeight * 0.025,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1B4B66),
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
          SizedBox(width: screenHeight * 0.05),
        ],
      ),
    );
  }

  Widget _buildOrderSummaryCard(double screenHeight, double screenWidth) {
    return Container(
      padding: EdgeInsets.all(screenHeight * 0.02),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          // Gas cylinder icon
          Container(
            width: screenHeight * 0.06,
            height: screenHeight * 0.06,
            decoration: BoxDecoration(
              color: AppColors.primaryGreen.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.propane_tank_outlined,
              color: AppColors.primaryGreen,
              size: screenHeight * 0.03,
            ),
          ),
          
          SizedBox(width: screenWidth * 0.04),
          
          // Order details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.orderData['gasType'] ?? 'Gas Cylinder',
                  style: TextStyle(
                    fontSize: screenHeight * 0.018,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1B4B66),
                  ),
                ),
                SizedBox(height: screenHeight * 0.005),
                Text(
                  'KES ${(widget.orderData['price'] ?? 0.0).toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: screenHeight * 0.016,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF636E72),
                  ),
                ),
              ],
            ),
          ),
          
          // Order ID
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.03,
              vertical: screenHeight * 0.008,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
            child: Text(
              '#${widget.orderData['id'].toString().substring(widget.orderData['id'].toString().length - 6)}',
              style: TextStyle(
                fontSize: screenHeight * 0.014,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF636E72),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator(double screenHeight) {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            width: screenHeight * 0.08,
            height: screenHeight * 0.08,
            decoration: BoxDecoration(
              color: AppColors.primaryGreen,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryGreen.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              _currentStep < _orderSteps.length 
                  ? _orderSteps[_currentStep].icon 
                  : Icons.check_circle,
              color: Colors.white,
              size: screenHeight * 0.04,
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusText(double screenHeight) {
    return Column(
      children: [
        Text(
          _currentStatus,
          style: TextStyle(
            fontSize: screenHeight * 0.024,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B4B66),
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: screenHeight * 0.008),
        Text(
          _statusDescription,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: screenHeight * 0.016,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF636E72),
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressSteps(double screenHeight, double screenWidth) {
    return Container(
      padding: EdgeInsets.all(screenHeight * 0.025),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: _orderSteps.asMap().entries.map((entry) {
          final index = entry.key;
          final step = entry.value;
          final isCompleted = index < _currentStep;
          final isCurrent = index == _currentStep;
          final isLast = index == _orderSteps.length - 1;
          
          return Column(
            children: [
              Row(
                children: [
                  // Step indicator
                  Container(
                    width: screenHeight * 0.025,
                    height: screenHeight * 0.025,
                    decoration: BoxDecoration(
                      color: isCompleted || isCurrent 
                          ? AppColors.primaryGreen 
                          : const Color(0xFFE2E8F0),
                      shape: BoxShape.circle,
                    ),
                    child: isCompleted
                        ? Icon(
                            Icons.check,
                            color: Colors.white,
                            size: screenHeight * 0.015,
                          )
                        : isCurrent
                            ? Container(
                                width: screenHeight * 0.01,
                                height: screenHeight * 0.01,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              )
                            : null,
                  ),
                  
                  SizedBox(width: screenWidth * 0.04),
                  
                  // Step text
                  Expanded(
                    child: Text(
                      step.title,
                      style: TextStyle(
                        fontSize: screenHeight * 0.016,
                        fontWeight: isCompleted || isCurrent 
                            ? FontWeight.w600 
                            : FontWeight.w500,
                        color: isCompleted || isCurrent 
                            ? const Color(0xFF1B4B66) 
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                  ),
                ],
              ),
              
              if (!isLast) ...[
                SizedBox(height: screenHeight * 0.008),
                Container(
                  margin: EdgeInsets.only(left: screenHeight * 0.0125),
                  width: 2,
                  height: screenHeight * 0.025,
                  color: isCompleted 
                      ? AppColors.primaryGreen 
                      : const Color(0xFFE2E8F0),
                ),
                SizedBox(height: screenHeight * 0.008),
              ],
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBottomActions(double screenHeight, double screenWidth) {
    // Make buttons more compact on smaller screens
    final buttonHeight = (screenHeight * 0.05).clamp(44.0, 56.0); // Ensure minimum touch target
    final spacingHeight = (screenHeight * 0.01).clamp(8.0, 16.0);
    
    return Column(
      mainAxisSize: MainAxisSize.min, // Use minimum space needed
      children: [
        // Contact Support Button
        SizedBox(
          width: double.infinity,
          height: buttonHeight,
          child: OutlinedButton.icon(
            onPressed: _contactSupport,
            icon: Icon(
              Icons.support_agent,
              size: (screenHeight * 0.02).clamp(18.0, 24.0),
            ),
            label: Text(
              'Contact Support',
              style: TextStyle(
                fontSize: (screenHeight * 0.015).clamp(12.0, 16.0),
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF636E72),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12), // Reduced from 16
              ),
            ),
          ),
        ),
        
        SizedBox(height: spacingHeight),
        
        // Cancel Order Button
        SizedBox(
          width: double.infinity,
          height: buttonHeight,
          child: TextButton(
            onPressed: _showCancelDialog,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFD63031),
            ),
            child: Text(
              'Cancel Order',
              style: TextStyle(
                fontSize: (screenHeight * 0.014).clamp(11.0, 15.0),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _contactSupport() {
    SnackBarHelper.showCustom(
      context,
      'Support will contact you shortly',
      backgroundColor: AppColors.primaryGreen,
      icon: Icons.phone,
    );
  }

  Future<bool> _onWillPop() async {
    return await _showCancelDialog() ?? false;
  }

  Future<bool?> _showCancelDialog() async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Cancel Order?',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF1B4B66),
            ),
          ),
          content: const Text(
            'Are you sure you want to cancel this order? This action cannot be undone.',
            style: TextStyle(
              color: Color(0xFF636E72),
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Keep Order',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
                Navigator.of(context).pop(); // Go back to previous screen
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD63031),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Cancel Order',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    // Clean up animations
    _pulseController.dispose();
    _progressController.dispose();
    _fadeController.dispose();

    // Clean up timers
    _statusTimer?.cancel();
    _simulationTimer?.cancel();

    // Clean up tracking service subscriptions (but don't stop tracking if navigating to driver screen)
    _orderStatusSubscription?.cancel();
    _driverUpdateSubscription?.cancel();
    // Only stop tracking if we're not navigating to driver tracking screen (driver was accepted)
    if (!_driverAccepted) {
      _trackingService.stopTracking();
    }
    // If driver was accepted, DriverTrackingScreen will handle the tracking

    super.dispose();
  }
}

/// Order step model
class OrderStep {
  final String title;
  final String description;
  final IconData icon;
  final Duration duration;

  const OrderStep({
    required this.title,
    required this.description,
    required this.icon,
    required this.duration,
  });
}