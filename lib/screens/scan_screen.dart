import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Core imports
import '../core/constants/app_constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/error_handler.dart';
import '../core/utils/responsive_helper.dart';
import '../core/services/auth_service.dart';
import '../core/services/api_service.dart';
import '../core/services/order_service.dart';

// Widget imports
import '../core/widgets/mascot_widget.dart';
import '../core/widgets/premium_button.dart';
import '../core/widgets/premium_container.dart';

// Screen imports
import 'fresh_order_screen.dart';
import 'order_history_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> 
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  int _selectedTabIndex = 0;
  String? _userName;
  List<Map<String, dynamic>> _orderHistory = [];
  bool _isLoadingOrders = false;
  int _mascotTapCount = 0;
  
  final AuthService _authService = AuthService();
  final OrderService _orderService = OrderService();

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadUserData();
    _loadOrderHistory();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: AppConstants.longAnimationDuration,
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    _fadeController.forward();
    _scaleController.forward();
  }
  
  void _loadUserData() async {
    try {
      print('🔍 Loading user data...');
      print('🔐 Is authenticated: ${_authService.isAuthenticated}');
      final apiService = ApiService();
      print('🎫 Auth token: ${apiService.authToken?.substring(0, 20)}...');
      
      // Check if we have authentication
      if (_authService.isAuthenticated) {
        print('📞 Making API call to get current user...');
        final user = await _authService.getCurrentUser();
        print('👤 User received: $user');
        print('👤 User name: ${user?.name}');
        
        if (mounted && user != null && user.name.isNotEmpty) {
          print('✅ Setting user name: ${user.name}');
          setState(() {
            _userName = user.name;
          });
        } else if (mounted) {
          print('⚠️ User data incomplete, using generic message');
          setState(() {
            _userName = null; // Will use generic welcome message
          });
        }
      } else {
        print('❌ Not authenticated - using generic message');
        if (mounted) {
          setState(() {
            _userName = null;
          });
        }
      }
    } catch (e) {
      print('💥 Error loading user data: $e');
      // API call failed - show generic message for better UX
      if (mounted) {
        setState(() {
          _userName = null; // Will use generic welcome message
        });
      }
    }
  }
  
  void _loadOrderHistory() async {
    if (!_authService.isAuthenticated) {
      setState(() {
        _orderHistory = [];
      });
      return;
    }

    setState(() {
      _isLoadingOrders = true;
    });

    try {
      final orders = await _orderService.getOrderHistory();
      if (mounted) {
        setState(() {
          _orderHistory = orders.map((order) => order.toUiFormat()).toList();
          _isLoadingOrders = false;
        });
      }
    } catch (e) {
      print('💥 Error loading order history: $e');
      // No hardcoded fallback - show empty state for better UX
      if (mounted) {
        setState(() {
          _orderHistory = [];
          _isLoadingOrders = false;
        });
      }
    }
  }

  void _navigateToFreshOrder() {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PlaceFreshOrderScreen()),
    );
  }

  void _navigateToOrderHistory() {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OrderHistoryScreen()),
    );
  }

  void _quickReorder() {
    HapticFeedback.mediumImpact();
    
    if (_orderHistory.isEmpty) {
      // No order history - redirect to new order page
      _navigateToFreshOrder();
    } else {
      // Reorder the most recent order
      final lastOrder = _orderHistory.first;
      _reorderSpecificItem(lastOrder);
    }
  }

  void _reorderLastItem() {
    HapticFeedback.mediumImpact();
    
    if (_orderHistory.isNotEmpty) {
      final lastOrder = _orderHistory.first;
      _reorderSpecificItem(lastOrder);
    }
  }
  
  void _reorderSpecificItem(Map<String, dynamic> order) async {
    ErrorHandler.showSuccess(
      context, 
      'Reordering ${order['gasType']} ${order['gasWeight']}...'
    );
    
    try {
      // Create a new order with the same details
      final response = await _orderService.createOrder(
        gasType: order['gasType'],
        gasWeight: order['gasWeight'],
        price: order['price'],
        deliveryFee: order['deliveryFee'] ?? 150.0,
        deliveryAddress: order['location'],
        notes: 'Reorder of ${order['id']}',
      );
      
      if (response.success) {
        ErrorHandler.showSuccess(
          context,
          'Order placed successfully! You can track it in your order history.'
        );
        // Refresh order history to show the new order
        _loadOrderHistory();
      } else {
        ErrorHandler.showError(
          context,
          response.message ?? 'Failed to place order. Please try again.'
        );
      }
    } catch (e) {
      ErrorHandler.showError(
        context,
        'Failed to place order. Please try again later.'
      );
    }
  }
  
  String _getWelcomeMessage() {
    if (_userName != null && _userName!.isNotEmpty) {
      return AppConstants.welcomeMessageWithName.replaceAll('{nickname}', _userName!);
    }
    // Use generic message when no user name available
    return AppConstants.welcomeMessage;
  }

  void _onTabSelected(int index) {
    setState(() {
      _selectedTabIndex = index;
    });
    HapticFeedback.lightImpact();
    
    if (index == 1) { // Orders tab
      _navigateToOrderHistory();
    } else if (index == 2) { // Account tab
      ErrorHandler.showInfo(context, 'Account screen coming soon!');
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: Column(
              children: [
                // Main content - fixed height to prevent scrolling
                Expanded(
                  child: PremiumContainer.main(
                    child: Column(
                      children: [
                        // Mascot and greeting in horizontal row - optimal height for UX
                        Container(
                          height: ResponsiveHelper.isSmallScreen(context) ? 100 : 120,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Mascot on the left - tap 5 times to logout for testing
                              GestureDetector(
                                onTap: () async {
                                  _mascotTapCount++;
                                  if (_mascotTapCount >= 5) {
                                    _mascotTapCount = 0;
                                    await _authService.logout();
                                    if (mounted) {
                                      Navigator.of(context).pushNamedAndRemoveUntil(
                                        AppConstants.signUpRoute,
                                        (route) => false,
                                      );
                                    }
                                  }
                                },
                                child: MascotWidget.gasBuddy(
                                  maxWidth: ResponsiveHelper.isSmallScreen(context) ? 90 : 110,
                                  maxHeight: ResponsiveHelper.isSmallScreen(context) ? 90 : 110,
                                ),
                              ),
                              SizedBox(width: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 16, smallScreenSpacing: 12)),
                              // Greeting text on the right
                              Expanded(
                                child: Text(
                                  _getWelcomeMessage(),
                                  style: AppTypography.h2(context).copyWith(
                                    fontSize: ResponsiveHelper.isSmallScreen(context) ? 18 : 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.left,
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 2, smallScreenSpacing: 1)),

                        Text(
                          AppConstants.readyToOrderMessage,
                          style: AppTypography.bodyMedium(context).copyWith(
                            height: 1.2,
                            fontSize: ResponsiveHelper.isSmallScreen(context) ? 13 : 14,
                          ),
                          textAlign: TextAlign.center,
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 8)),

                        // Quick Actions section - with better emphasis
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 4, smallScreenSpacing: 2),
                            horizontal: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 8, smallScreenSpacing: 6),
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Quick Actions',
                            style: AppTypography.h3(context).copyWith(
                              fontSize: ResponsiveHelper.isSmallScreen(context) ? 16 : 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 8, smallScreenSpacing: 6)),

                        // Action buttons - compact
                        PremiumButton.primary(
                          text: 'Place New Order',
                          onPressed: _navigateToFreshOrder,
                        ),

                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 6, smallScreenSpacing: 4)),

                        Container(
                          width: double.infinity,
                          height: ResponsiveHelper.getResponsiveButtonHeight(context),
                          child: ElevatedButton(
                            onPressed: _quickReorder,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.warning,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
                              ),
                              elevation: 2,
                            ),
                            child: Text(
                              'Quick Reorder',
                              style: AppTypography.buttonMedium(context).copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),

                        // Flexible spacer to push Last Order section up
                        SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 8)),

                        // Last Order section - takes remaining space
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(
                                  vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 4, smallScreenSpacing: 2),
                                  horizontal: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 8, smallScreenSpacing: 6),
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Last Order',
                                  style: AppTypography.h3(context).copyWith(
                                    fontSize: ResponsiveHelper.isSmallScreen(context) ? 16 : 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 6, smallScreenSpacing: 4)),
                              Expanded(
                                child: _orderHistory.isEmpty 
                                    ? _buildEmptyOrderState()
                                    : _buildLastOrderItem(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom navigation - fixed at bottom
                _buildBottomNavigation(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLastOrderItem() {
    final lastOrder = _orderHistory.first;
    final formattedPrice = 'KES ${lastOrder['price'].toStringAsFixed(0)}';
    
    return Container(
      padding: EdgeInsets.all(ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 18)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.surface.withOpacity(0.9),
            AppColors.surface.withOpacity(0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppConstants.largeRadius),
        border: Border.all(
          color: AppColors.border.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Row(
        children: [
          // Gas cylinder icon - improved size for better visual hierarchy
          Container(
            width: ResponsiveHelper.isSmallScreen(context) ? 56 : 64,
            height: ResponsiveHelper.isSmallScreen(context) ? 56 : 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withOpacity(0.2),
                  AppColors.primary.withOpacity(0.1),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(ResponsiveHelper.isSmallScreen(context) ? 16 : 18),
              border: Border.all(
                color: AppColors.primary.withOpacity(0.3),
                width: 1.5,
              ),
            ),
            child: Icon(
              Icons.propane_tank_outlined,
              color: AppColors.primary,
              size: ResponsiveHelper.isSmallScreen(context) ? 28 : 32,
            ),
          ),
          
          SizedBox(width: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 16, smallScreenSpacing: 14)),
          
          // Order details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${lastOrder['gasType']} - ${lastOrder['gasWeight']}',
                  style: AppTypography.bodyLarge(context).copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: ResponsiveHelper.isSmallScreen(context) ? 16 : 18,
                  ),
                ),
                SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 6, smallScreenSpacing: 4)),
                Text(
                  '$formattedPrice — Delivered to\n${lastOrder['location']}',
                  style: AppTypography.caption(context).copyWith(
                    height: 1.4,
                    fontSize: ResponsiveHelper.isSmallScreen(context) ? 13 : 14,
                    color: AppColors.textSecondary.withOpacity(0.85),
                  ),
                ),
              ],
            ),
          ),
          
          // Reorder button - improved sizing and psychology
          GestureDetector(
            onTap: _reorderLastItem,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 18),
                vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 10),
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.success,
                    AppColors.success.withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 16, smallScreenSpacing: 14)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                'Reorder',
                style: AppTypography.caption(context).copyWith(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontSize: ResponsiveHelper.isSmallScreen(context) ? 13 : 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildEmptyOrderState() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 8, smallScreenSpacing: 6)),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.5),
        borderRadius: BorderRadius.circular(AppConstants.defaultRadius),
        border: Border.all(
          color: AppColors.border.withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.shopping_bag_outlined,
            size: ResponsiveHelper.isSmallScreen(context) ? 28 : 32,
            color: AppColors.textSecondary.withOpacity(0.6),
          ),
          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 6, smallScreenSpacing: 4)),
          Text(
            'No order history yet',
            style: AppTypography.bodyMedium(context).copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 3, smallScreenSpacing: 2)),
          Text(
            'Ready to make your first order?\nClick the buttons above to get started!',
            style: AppTypography.caption(context).copyWith(
              height: 1.2,
              color: AppColors.textSecondary.withOpacity(0.8),
              fontSize: ResponsiveHelper.isSmallScreen(context) ? 11 : 12,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: AppConstants.defaultPadding,
        vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 20, smallScreenSpacing: 16),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppConstants.defaultPadding),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildBottomNavItem(0, Icons.home, 'Home'),
          _buildBottomNavItem(1, Icons.receipt_long, 'Orders'),
          _buildBottomNavItem(2, Icons.person, 'Account'),
        ],
      ),
    );
  }

  Widget _buildBottomNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedTabIndex == index;
    
    return GestureDetector(
      onTap: () => _onTabSelected(index),
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: ResponsiveHelper.getResponsiveSpacing(context, defaultSpacing: 12, smallScreenSpacing: 10),
          horizontal: AppConstants.defaultPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.success : AppColors.textSecondary,
              size: ResponsiveHelper.getResponsiveIconSize(context, defaultSize: 24),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTypography.caption(context).copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? AppColors.success : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}