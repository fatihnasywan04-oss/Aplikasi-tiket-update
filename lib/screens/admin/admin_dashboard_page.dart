import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_colors.dart';
import 'admin_drawer_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  bool _loading = true;
  String? _error;

  int _eventCount = 0;
  int _orderCount = 0;
  int _paymentCount = 0;
  int _pendingEventCount = 0;
  int _pendingAccountCount = 0;

  num _totalSales = 0;
  num _totalPlatformFee = 0;

  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  num _toNumber(dynamic value) {
    if (value is num) return value;
    if (value == null) return 0;
    return num.tryParse(value.toString().trim()) ?? 0;
  }

  String _formatRupiah(num value) {
    final digits = value.round().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }

    return 'Rp $buffer';
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getEvents(),
        ApiService.getAdminOrders(),
        ApiService.getAdminPayments(),
        ApiService.getAdminEventReports(),
        ApiService.getPendingEvents(),
        ApiService.getAdminEventApplications(),
      ]);

      List<dynamic> asList(dynamic result) {
        if (result is List) return result;
        if (result is Map && result['items'] is List) {
          return result['items'] as List;
        }
        if (result is Map && result['orders'] is List) {
          return result['orders'] as List;
        }
        if (result is Map && result['payments'] is List) {
          return result['payments'] as List;
        }
        if (result is Map && result['events'] is List) {
          return result['events'] as List;
        }
        return [];
      }

      final events = asList(results[0]);
      final orders = asList(results[1]);
      final payments = asList(results[2]);
      final report = results[3] is Map
          ? Map<String, dynamic>.from(results[3] as Map)
          : <String, dynamic>{};
      final pendingEvents = asList(results[4]);
      final applications = asList(results[5]);

      final pendingApps = applications.whereType().where((item) {
        final status = (item['status'] ?? item['application_status'] ?? 'pending')
            .toString()
            .toLowerCase();
        return status == 'pending';
      }).length;

      if (!mounted) return;

      setState(() {
        _eventCount = events.length;
        _orderCount = orders.length;
        _paymentCount = payments.length;
        _pendingEventCount = pendingEvents.length;
        _pendingAccountCount = pendingApps;
        _totalSales = _toNumber(report['total_sales']);
        _totalPlatformFee = _toNumber(report['total_platform_fee']);
        _orders = orders
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .take(5)
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openRoute(String route) {
    Navigator.pushReplacementNamed(context, route);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        title: const Text(
          'Dashboard',
          style: TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _loadDashboard,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.text,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      drawer: const AdminDrawerPage(currentRoute: '/admin'),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.gold,
              ),
            )
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  color: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  onRefresh: _loadDashboard,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    children: [
                      _buildSectionTitle(
                        'Ringkasan Statistik Aplikasi',
                        Icons.analytics_outlined,
                      ),
                      const SizedBox(height: 14),
                      _statCard(
                        title: 'Pendapatan Komisi Platform (5%)',
                        value: _formatRupiah(_totalPlatformFee),
                        subtitle: 'Total transaksi (GMV): ${_formatRupiah(_totalSales)}',
                        icon: Icons.account_balance_wallet_outlined,
                        accent: AppColors.gold,
                        valueColor: AppColors.gold,
                        route: '/admin/reports',
                      ),
                      const SizedBox(height: 12),
                      _statCard(
                        title: 'Total Event',
                        value: '$_eventCount',
                        icon: Icons.event_outlined,
                        accent: AppColors.primaryLight,
                        route: '/admin/events',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              title: 'Total Pesanan',
                              value: '$_orderCount',
                              icon: Icons.receipt_long_outlined,
                              accent: AppColors.primaryLight,
                              route: '/admin/orders',
                              compact: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _statCard(
                              title: 'Total Pembayaran',
                              value: '$_paymentCount',
                              icon: Icons.payments_outlined,
                              accent: AppColors.sakura,
                              route: '/admin/payments',
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _buildSectionTitle(
                        'Antrean Moderasi',
                        Icons.pending_actions_outlined,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              title: 'Review Event',
                              value: '$_pendingEventCount',
                              icon: Icons.rate_review_outlined,
                              accent: _pendingEventCount > 0
                                  ? Colors.orange
                                  : AppColors.textMuted,
                              valueColor: _pendingEventCount > 0
                                  ? Colors.orange
                                  : AppColors.text,
                              route: '/admin/review-events',
                              compact: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _statCard(
                              title: 'Akun Organizer',
                              value: '$_pendingAccountCount',
                              icon: Icons.manage_accounts_outlined,
                              accent: _pendingAccountCount > 0
                                  ? Colors.orange
                                  : AppColors.textMuted,
                              valueColor: _pendingAccountCount > 0
                                  ? Colors.orange
                                  : AppColors.text,
                              route: '/admin/admin-event-applications',
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      _buildSectionTitle(
                        'Pesanan Terbaru',
                        Icons.receipt_long_outlined,
                      ),
                      const SizedBox(height: 14),
                      if (_orders.isEmpty)
                        _buildEmptyOrders()
                      else
                        ..._orders.map(_buildOrderCard),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSectionTitle(
    String title,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primaryPale,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            color: AppColors.gold,
            size: 20,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required IconData icon,
    required Color accent,
    required String route,
    String? subtitle,
    Color? valueColor,
    bool compact = false,
  }) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _openRoute(route),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: EdgeInsets.all(compact ? 15 : 17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(compact ? 9 : 11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: accent,
                  size: compact ? 20 : 23,
                ),
              ),
              SizedBox(width: compact ? 11 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: valueColor ?? AppColors.text,
                        fontSize: compact ? 20 : 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final id = order['id'] ?? order['order_id'] ?? '-';
    final status = order['status'] ?? order['order_status'] ?? '-';
    final event = order['event_title'] ??
        order['event_name'] ??
        order['title'] ??
        'Pesanan';

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 7,
        ),
        leading: Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: AppColors.primaryPale,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
            color: AppColors.gold,
            size: 22,
          ),
        ),
        title: Text(
          event.toString(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            'Pesanan #$id',
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
            ),
          ),
        ),
        trailing: Container(
          constraints: const BoxConstraints(maxWidth: 95),
          padding: const EdgeInsets.symmetric(
            horizontal: 9,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            status.toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.gold,
              fontWeight: FontWeight.w600,
              fontSize: 10,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOrders() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 30,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color: AppColors.textMuted,
            size: 38,
          ),
          SizedBox(height: 12),
          Text(
            'Belum ada data pesanan.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.error,
              size: 45,
            ),
            const SizedBox(height: 14),
            const Text(
              'Dashboard gagal dimuat.',
              style: TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              _error ?? 'Terjadi kesalahan.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _loadDashboard,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}