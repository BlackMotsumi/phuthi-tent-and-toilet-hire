
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../services/supabase_service.dart';
import 'customer_bookings_screen.dart';
import 'customer_catalogue_screen.dart';
import 'customer_payments_screen.dart';
import 'notification_bell.dart';

class CustomerHomeScreen extends StatelessWidget {
  const CustomerHomeScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    try {
      await SupabaseService.signOut();

      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/',
          (route) => false,
        );
      }
    } catch (error) {
      debugPrint('PHUTHI SIGN OUT ERROR: $error');

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to sign out. Please try again.'),
          ),
        );
      }
    }
  }

  void _openCatalogue(
    BuildContext context,
    String category,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CustomerCatalogueScreen(
          initialCategory: category,
        ),
      ),
    );
  }

  void _openPayments(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const CustomerPaymentsScreen(),
      ),
    );
  }

  void _openBookings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const CustomerBookingsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        title: const Column(
          children: [
            Text(
              'PHUTHI',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: AppColors.white,
              ),
            ),
            Text(
              'TENT AND TOILET HIRE',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                letterSpacing: 2,
                color: AppColors.white,
              ),
            ),
          ],
        ),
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
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 22,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // WELCOME SECTION
                  _AnimatedEntrance(
                    delay: 0,
                    child: Column(
                      children: [
                        const Text(
                          'Welcome to PHUTHI',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Browse equipment available for your event.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          user?.email ?? 'Customer',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // EQUIPMENT SECTION
                  const _AnimatedEntrance(
                    delay: 100,
                    child: Text(
                      'Explore our equipment',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // PRODUCT GRID
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns =
                          constraints.maxWidth >= 600 ? 4 : 2;

                      return GridView.count(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 16,
                        childAspectRatio:
                            columns == 4 ? 0.82 : 0.88,
                        shrinkWrap: true,
                        physics:
                            const NeverScrollableScrollPhysics(),
                        children: [
                          _AnimatedEntrance(
                            delay: 150,
                            child: _EquipmentCard(
                              title: 'Tents',
                              description: 'Event shelters',
                              imageUrl:
                                  'https://images.openai.com/static-rsc-4/3U52e1v-WxLwN2PWgey3S33-VtjSVcv9Uxee5goHuZHRlMP-H4Mdo2kOj4o3wLuvUefvHlaRpbwp-yezqKBYyVslBqPYEXlmC0kRALii1YTz4w3MTWZCM5vgHOXSAuUMZ8rzErs_amuFD3hSs9ulHrzVdKZc0RMz06ZK3iPBIXc?purpose=inline',
                              onTap: () => _openCatalogue(
                                context,
                                'tent',
                              ),
                            ),
                          ),

                          _AnimatedEntrance(
                            delay: 250,
                            child: _EquipmentCard(
                              title: 'Toilets',
                              description: 'Portable toilets',
                              imageUrl:
                                  'https://images.unsplash.com/photo-1771582964775-cc2e5889bd47?auto=format&fit=crop&fm=jpg&ixid=NHwxMjA3fDA%3D&ixlib=rb-4.1.0&q=60&w=3000',
                              onTap: () => _openCatalogue(
                                context,
                                'toilet',
                              ),
                            ),
                          ),

                          _AnimatedEntrance(
                            delay: 350,
                            child: _EquipmentCard(
                              title: 'Chairs',
                              description: 'Event seating',
                              imageUrl:
                                  'https://images.openai.com/static-rsc-4/FU9Jnru-QJS1sFmpTuwVN7rXOjvzHvaB_yCBO7xJ5KCy1hkQU9S1zkTygdoOVSodLg2Fpdd-tyiPvEb8aiv3oht1X1TlxpmcdrcPx9fF98Ql29tpsHQqdXxUNTXSCiE6ne966DozMmqoFTqNDbIEC1_XPekGyMNiQZSXwDrqEiw?purpose=inline',
                              onTap: () => _openCatalogue(
                                context,
                                'chair',
                              ),
                            ),
                          ),

                          _AnimatedEntrance(
                            delay: 450,
                            child: _EquipmentCard(
                              title: 'Extra equipment',
                              description: 'Stoves, pots and more',
                              imageUrl:
                                  'https://images.openai.com/static-rsc-4/2FlH2HzTjloGyHuWeVl0Q3Eyz6vD_xOb22t8UBDW0y4cv_qipXnv0xah34K45yAH4n-LWylfJo_J-rBxUfJy5BiTBprqOJJTpT-awoEk642CshUF8x_ewV53nG_ZDI8orH7iH5k0KWNGq25OW4gV0JiJcUqJvNzNugm0hDftdW4?purpose=inline',
                              onTap: () => _openCatalogue(
                                context,
                                'extra',
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 28),

                  // BOOKINGS
                  _AnimatedEntrance(
                    delay: 550,
                    child: _DashboardAction(
                      icon: Icons.calendar_month_outlined,
                      title: 'My bookings',
                      description:
                          'View your booking requests and booking status.',
                      onTap: () => _openBookings(context),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // PAYMENTS
                  _AnimatedEntrance(
                    delay: 650,
                    child: _DashboardAction(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Payments',
                      description:
                          'View and copy PHUTHI banking details.',
                      onTap: () => _openPayments(context),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // CONTACT SECTION
                  const Divider(
                    color: AppColors.border,
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Need assistance?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBlue,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    '0782010710  |  0688517462',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBlue,
                    ),
                  ),

                  const SizedBox(height: 7),

                  const Text(
                    'Thabong, Welkom, South Africa',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// ANIMATED ENTRANCE
// =====================================================

class _AnimatedEntrance extends StatefulWidget {
  final Widget child;
  final int delay;

  const _AnimatedEntrance({
    required this.child,
    required this.delay,
  });

  @override
  State<_AnimatedEntrance> createState() =>
      _AnimatedEntranceState();
}

class _AnimatedEntranceState extends State<_AnimatedEntrance> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();

    Future.delayed(
      Duration(milliseconds: widget.delay),
      () {
        if (!mounted) return;

        setState(() {
          _visible = true;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _visible
            ? Offset.zero
            : const Offset(0, 0.10),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

// =====================================================
// EQUIPMENT IMAGE CARD
// =====================================================

class _EquipmentCard extends StatelessWidget {
  final String title;
  final String description;
  final String imageUrl;
  final VoidCallback onTap;

  const _EquipmentCard({
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      shadowColor:
          AppColors.primaryBlue.withValues(alpha: 0.10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (
                    context,
                    child,
                    loadingProgress,
                  ) {
                    if (loadingProgress == null) {
                      return child;
                    }

                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryBlue,
                        strokeWidth: 2,
                      ),
                    );
                  },
                  errorBuilder: (
                    context,
                    error,
                    stackTrace,
                  ) {
                    debugPrint(
                      'PHUTHI IMAGE ERROR ($title): $error',
                    );

                    return Container(
                      color: const Color(0xFFEDF2F8),
                      child: const Center(
                        child: Icon(
                          Icons.image_not_supported_outlined,
                          size: 42,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primaryRed,
                    size: 18,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// DASHBOARD ACTION CARD
// =====================================================

class _DashboardAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _DashboardAction({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFEDF2F8),
                child: Icon(
                  icon,
                  color: AppColors.primaryBlue,
                  size: 23,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: AppColors.primaryRed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
