import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_theme.dart';
import '../auth/login_page.dart';

class AdminEventDrawerPage extends StatefulWidget {
  const AdminEventDrawerPage({super.key});

  @override
  State<AdminEventDrawerPage> createState() => _AdminEventDrawerPageState();
}

class _AdminEventDrawerPageState extends State<AdminEventDrawerPage> {
  String _accountName = 'Admin Event';
  bool _isPartner = false;
  DateTime? _partnerUntil;
  bool _partnershipLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadAccountInfo();
  }

  bool _parseBool(dynamic value) {
    if (value is bool) return value;
    final text = value?.toString().trim().toLowerCase();
    return text == 'true' || text == '1';
  }

  bool get _isActivePartner {
    if (!_isPartner) return false;
    if (_partnerUntil == null) return true;
    return _partnerUntil!.isAfter(DateTime.now().toUtc());
  }

  Future<void> _loadAccountInfo() async {
    final cachedName = (await ApiService.getUsername())?.trim();
    if (cachedName != null && cachedName.isNotEmpty && mounted) {
      setState(() => _accountName = cachedName);
    }

    try {
      final me = await ApiService.getMe();
      final freshName = (me['name'] ?? me['username'])?.toString().trim();
      final isPartner = _parseBool(me['is_partner']);
      final rawPartnerUntil = me['partner_until']?.toString().trim();
      final partnerUntil =
          (rawPartnerUntil != null && rawPartnerUntil.isNotEmpty)
              ? DateTime.tryParse(rawPartnerUntil)?.toUtc()
              : null;

      if (!mounted) return;
      setState(() {
        if (freshName != null && freshName.isNotEmpty) {
          _accountName = freshName;
        }
        _isPartner = isPartner;
        _partnerUntil = partnerUntil;
        _partnershipLoaded = true;
      });
    } catch (_) {
      // Pertahankan nama dari SharedPreferences atau fallback jika gagal memuat.
    }
  }

  // ============================================================
  // NAVIGASI
  // ============================================================

  void _navigate(
    BuildContext context,
    String route,
  ) {
    final currentRoute = ModalRoute.of(context)?.settings.name;

    if (currentRoute == route) {
      Navigator.of(context).pop();
      return;
    }

    Navigator.of(context).pop();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        route,
        (route) => false,
      );
    });
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Keluar akun?',
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            'Apakah kamu yakin ingin keluar dari akun Admin Event?',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await ApiService.logout();
    } catch (error) {
      debugPrint('[AdminEventDrawer] Logout gagal: $error');

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal menghapus sesi. Silakan coba lagi.',
          ),
        ),
      );

      return;
    }

    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const LoginPage(),
      ),
      (route) => false,
    );
  }

  // ============================================================
  // BADGE STATUS MITRA
  // ============================================================

  Widget _buildPartnershipBadge() {
    if (!_partnershipLoaded) {
      return const SizedBox.shrink();
    }

    final isActive = _isActivePartner;
    final badgeColor = isActive ? Colors.amber : Colors.white54;
    final bgColor = isActive
        ? Colors.amber.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.08);
    final label = isActive ? 'Mitra' : 'Reguler';

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive
                ? Icons.verified_rounded
                : Icons.person_outline_rounded,
            size: 13,
            color: badgeColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: badgeColor,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MENU ITEM
  // ============================================================

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String route,
  }) {
    final currentRoute = ModalRoute.of(context)?.settings.name;
    final isSelected = currentRoute == route;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: ListTile(
        selected: isSelected,
        selectedTileColor: AppTheme.primary.withValues(
          alpha: 0.15,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        leading: Icon(
          icon,
          color: isSelected ? AppTheme.primary : Colors.white70,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? AppTheme.primary : Colors.white,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onTap: () {
          _navigate(context, route);
        },
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppTheme.background,
      child: SafeArea(
        child: Column(
          children: [
            // HEADER DRAWER
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                20,
                28,
                20,
                24,
              ),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(
                      alpha: 0.08,
                    ),
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.45),
                      ),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _accountName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Admin Event',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        _buildPartnershipBadge(),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // MENU NAVIGASI
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildMenuItem(
                    context: context,
                    icon: Icons.dashboard_outlined,
                    title: 'Dashboard',
                    route: '/admin-event',
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.event_outlined,
                    title: 'Kelola Event',
                    route: '/admin-event/events',
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.confirmation_number_outlined,
                    title: 'Pesanan',
                    route: '/admin-event/orders',
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.payments_outlined,
                    title: 'Pembayaran',
                    route: '/admin-event/payments',
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.bar_chart_outlined,
                    title: 'Laporan Penjualan',
                    route: '/admin-event/reports',
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      22,
                      20,
                      8,
                    ),
                    child: Text(
                      'PENGELOLAAN',
                      style: TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.pending_actions_outlined,
                    title: 'Pengajuan Perubahan',
                    route: '/admin-event/requests',
                  ),
                ],
              ),
            ),

            // LOGOUT
            Divider(
              color: Colors.white.withValues(
                alpha: 0.08,
              ),
              height: 1,
            ),

            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                leading: const Icon(
                  Icons.logout,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Keluar',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  _logout(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}