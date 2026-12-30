
import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'inventory_screen.dart';
import 'bookings_screen.dart';
import 'enquiries_screen.dart';
import 'notification_bell.dart';
import 'customer_management_screen.dart';
import 'banking_details_screen.dart';
import 'financial_reports_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _headerFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );

    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _signOut(BuildContext context) async {
    try {
      await SupabaseService.signOut();

      if (!context.mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        '/',
        (route) => false,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to sign out. Please try again.'),
          ),
        );
      }
    }
  }

  void _openInventory(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const InventoryScreen(),
      ),
    );
  }

  void _openEnquiries(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const EnquiriesScreen(),
      ),
    );
  }

  Widget _animatedCard(int index, Widget child) {
    final start = 0.25 + (index * 0.09);
    final end = (start + 0.4).clamp(0.0, 1.0);

    final animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        start.clamp(0.0, 1.0),
        end,
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 25 * (1 - animation.value)),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PHUTHI ADMIN'),
        centerTitle: true,
        actions: [
          const NotificationBell(),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => _signOut(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeTransition(
                opacity: _headerFade,
                child: SlideTransition(
                  position: _headerSlide,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Administrator Dashboard',
                        style: AppTextStyles.heading,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Manage your business operations from one place.',
                        style: AppTextStyles.body,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),

              FadeTransition(
                opacity: _headerFade,
                child: SlideTransition(
                  position: _headerSlide,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.primaryRed,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryRed.withValues(alpha: 0.20),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.admin_panel_settings_rounded,
                          color: AppColors.white,
                          size: 40,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Welcome to PHUTHI Management',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Your business management centre.',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              const Text(
                'Business Management',
                style: AppTextStyles.subheading,
              ),

              const SizedBox(height: 15),

              // INVENTORY
              _animatedCard(
                0,
                _AdminMenuCard(
                  title: 'Inventory Management',
                  description:
                      'Add items, update prices and manage stock quantities.',
                  icon: Icons.inventory_2_outlined,
                  onTap: () => _openInventory(context),
                ),
              ),

              // BOOKINGS
              _animatedCard(
                1,
                _AdminMenuCard(
                  title: 'Bookings',
                  description:
                      'View, approve, reject and manage customer bookings.',
                  icon: Icons.calendar_month_outlined,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BookingsScreen(),
                      ),
                    );
                  },
                ),
              ),

              // ENQUIRIES
              _animatedCard(
                2,
                _AdminMenuCard(
                  title: 'Enquiries',
                  description:
                      'Review customer questions, understand their requests '
                      'and respond to enquiries.',
                  icon: Icons.question_answer_outlined,
                  onTap: () => _openEnquiries(context),
                ),
              ),

              // CUSTOMERS
              _animatedCard(
                3,
                _AdminMenuCard(
                  title: 'Customer Management',
                  description:
                      'View and manage registered customer accounts.',
                  icon: Icons.people_outline,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            const CustomerManagementScreen(),
                      ),
                    );
                  },
                ),
              ),

              // BANKING DETAILS
              _animatedCard(
                4,
                _AdminMenuCard(
                  title: 'Banking Details',
                  description:
                      'Manage the bank details displayed to customers.',
                  icon: Icons.account_balance_outlined,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const BankingDetailsScreen(),
                      ),
                    );
                  },
                ),
              ),

              // FINANCIAL REPORTS
              _animatedCard(
                5,
                _AdminMenuCard(
                  title: 'Financial Reports',
                  description:
                      'View monthly and yearly finances and download PDF reports.',
                  icon: Icons.picture_as_pdf_outlined,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => FinancialReportsScreen(),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 25),

              const Divider(),

              const SizedBox(height: 15),

              const Center(
                child: Text(
                  'PHUTHI TENT AND TOILET HIRE',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              const Center(
                child: Text(
                  'Those who trust in the lord like fowls',
                  style: AppTextStyles.caption,
                ),
              ),

              const SizedBox(height: 16),

              const Center(
                child: Text(
                  'POWERED BY BRAVE ENOUGH',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// REUSABLE ADMIN MENU CARD
class _AdminMenuCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  const _AdminMenuCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 13),
      elevation: 2,
      shadowColor: AppColors.primaryBlue.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        leading: CircleAvatar(
          radius: 25,
          backgroundColor:
              AppColors.primaryBlue.withValues(alpha: 0.1),
          child: Icon(
            icon,
            color: AppColors.primaryBlue,
            size: 25,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            description,
            style: AppTextStyles.caption,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: AppColors.primaryRed,
        ),
        onTap: onTap,
      ),
    );
  }
}
