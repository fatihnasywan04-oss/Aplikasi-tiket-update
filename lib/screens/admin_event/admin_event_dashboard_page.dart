import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_theme.dart';
import 'admin_event_drawer_page.dart';

class AdminEventDashboardPage extends StatefulWidget {
  const AdminEventDashboardPage({super.key});

  @override
  State<AdminEventDashboardPage> createState() =>
      _AdminEventDashboardPageState();
}

class _AdminEventDashboardPageState
    extends State<AdminEventDashboardPage> {
  late Future<Map<String, dynamic>> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _loadDashboard();
  }

  num _toNumber(dynamic value) {
    if (value is num) return value;
    if (value == null) return 0;
    return num.tryParse(value.toString().trim()) ?? 0;
  }

  bool _parseBool(dynamic value) {
    if (value is bool) return value;
    final text = value?.toString().trim().toLowerCase();
    return text == 'true' || text == '1';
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

  // ============================================================
  // LOAD DASHBOARD
  // ============================================================

  Future<Map<String, dynamic>> _loadDashboard() async {
    final results = await Future.wait([
      ApiService.getMyEvents(),
      ApiService.getOrganizerOrders(),
      ApiService.getOrganizerPayments(),
      ApiService.getOrganizerEventReports(),
      ApiService.getMe().catchError((_) => <String, dynamic>{}),
    ]);

    final events = results[0] as List;
    final orders = results[1] as List;
    final payments = results[2] as List;
    final report = results[3] as Map<String, dynamic>;
    final me = results[4] as Map<String, dynamic>;

    final isPartnerFlag = _parseBool(me['is_partner']);
    final rawPartnerUntil = me['partner_until']?.toString().trim();
    final partnerUntil =
        (rawPartnerUntil != null && rawPartnerUntil.isNotEmpty)
            ? DateTime.tryParse(rawPartnerUntil)?.toUtc()
            : null;
    final isActivePartner = isPartnerFlag &&
        (partnerUntil == null ||
            partnerUntil.isAfter(DateTime.now().toUtc()));

    int pendingEvents = 0;
    int approvedEvents = 0;
    int rejectedEvents = 0;

    for (final event in events) {
      final status = (event['approval_status'] ??
              event['status'] ??
              'pending')
          .toString()
          .toLowerCase();

      if (status == 'approved') {
        approvedEvents++;
      } else if (status == 'rejected') {
        rejectedEvents++;
      } else {
        pendingEvents++;
      }
    }

    int paidOrders = 0;
    int pendingOrders = 0;
    int cancelledOrders = 0;

    for (final order in orders) {
      final status = (order['status'] ??
              order['order_status'] ??
              '')
          .toString()
          .toLowerCase();

      if (status == 'paid' || status == 'success') {
        paidOrders++;
      } else if (status == 'pending') {
        pendingOrders++;
      } else if (status == 'cancelled' ||
          status == 'canceled') {
        cancelledOrders++;
      }
    }

    int successfulPayments = 0;
    int pendingPayments = 0;
    int failedPayments = 0;

    for (final payment in payments) {
      final status = (payment['status'] ??
              payment['payment_status'] ??
              '')
          .toString()
          .toLowerCase();

      if (status == 'success' || status == 'paid') {
        successfulPayments++;
      } else if (status == 'pending') {
        pendingPayments++;
      } else if (status == 'failed' ||
          status == 'cancelled' ||
          status == 'canceled') {
        failedPayments++;
      }
    }

    return {
      'is_active_partner': isActivePartner,
      'total_events': events.length,
      'pending_events': pendingEvents,
      'approved_events': approvedEvents,
      'rejected_events': rejectedEvents,
      'total_orders': orders.length,
      'paid_orders': paidOrders,
      'pending_orders': pendingOrders,
      'cancelled_orders': cancelledOrders,
      'total_payments': payments.length,
      'successful_payments': successfulPayments,
      'pending_payments': pendingPayments,
      'failed_payments': failedPayments,
      'total_sales': _toNumber(report['total_sales']),
      'total_net_income': _toNumber(report['total_net_income']),
    };
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refresh() async {
    final future = _loadDashboard();

    if (!mounted) return;

    setState(() {
      _dashboardFuture = future;
    });

    try {
      await future;
    } catch (error) {
      debugPrint(
        '[AdminEventDashboard] Refresh gagal: $error',
      );
    }
  }

  // ============================================================
  // NAVIGASI PINTASAN
  // ============================================================

  void _openRoute(String route) {
    Navigator.of(context).pushNamedAndRemoveUntil(
      route,
      (r) => false,
    );
  }

  // ============================================================
  // READ NUMBER
  // ============================================================

  int _readNumber(
    Map<String, dynamic> data,
    String key,
  ) {
    final value = data[key];

    if (value is num) return value.toInt();

    if (value != null) {
      return int.tryParse(value.toString()) ?? 0;
    }

    return 0;
  }

  // ============================================================
  // METRIC CARD
  // ============================================================

  Widget _buildMetric({
    required String title,
    required String value,
    required IconData icon,
    required String route,
    String? subtitle,
    Color? accentColor,
    Color? valueColor,
    bool compact = false,
  }) {
    final accent = accentColor ?? AppTheme.primary;

    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _openRoute(route),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(compact ? 14 : 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: compact ? 40 : 44,
                height: compact ? 40 : 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: accent,
                  size: compact ? 20 : 22,
                ),
              ),
              SizedBox(width: compact ? 10 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: valueColor ?? Colors.white,
                        fontSize: compact ? 20 : 22,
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
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white38,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // STATUS CARD & ROW
  // ============================================================

  Widget _buildStatusCard({
    required String title,
    required List<Widget> rows,
    String? route,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (route != null)
                InkWell(
                  onTap: () => _openRoute(route),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      'Lihat',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required String title,
    required int value,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            value.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DASHBOARD CONTENT
  // ============================================================

  Widget _buildDashboard(Map<String, dynamic> data) {
    final isActivePartner = data['is_active_partner'] == true;
    final netRateLabel = isActivePartner ? '97,5%' : '95%';

    final totalEvents = _readNumber(data, 'total_events');
    final pendingEvents = _readNumber(data, 'pending_events');
    final approvedEvents = _readNumber(data, 'approved_events');
    final rejectedEvents = _readNumber(data, 'rejected_events');

    final totalOrders = _readNumber(data, 'total_orders');
    final paidOrders = _readNumber(data, 'paid_orders');
    final pendingOrders = _readNumber(data, 'pending_orders');
    final cancelledOrders = _readNumber(data, 'cancelled_orders');

    final totalPayments = _readNumber(data, 'total_payments');
    final successfulPayments =
        _readNumber(data, 'successful_payments');
    final pendingPayments =
        _readNumber(data, 'pending_payments');
    final failedPayments =
        _readNumber(data, 'failed_payments');

    final totalSales = _toNumber(data['total_sales']);
    final totalNetIncome = _toNumber(data['total_net_income']);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _buildMetric(
            title: 'Pendapatan Bersih Saya',
            value: _formatRupiah(totalNetIncome),
            subtitle: 'Total omzet: ${_formatRupiah(totalSales)}',
            icon: Icons.account_balance_wallet_outlined,
            accentColor: Colors.greenAccent,
            valueColor: Colors.greenAccent,
            route: '/admin-event/reports',
          ),

          const SizedBox(height: 10),

          _buildMetric(
            title: 'Total Event Saya',
            value: '$totalEvents',
            icon: Icons.event_outlined,
            route: '/admin-event/events',
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _buildMetric(
                  title: 'Total Pesanan',
                  value: '$totalOrders',
                  icon: Icons.confirmation_number_outlined,
                  route: '/admin-event/orders',
                  compact: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetric(
                  title: 'Total Pembayaran',
                  value: '$totalPayments',
                  icon: Icons.payments_outlined,
                  route: '/admin-event/payments',
                  compact: true,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          _buildStatusCard(
            title: 'Status Pengajuan Event',
            route: '/admin-event/events',
            rows: [
              _buildStatusRow(
                title: 'Menunggu persetujuan',
                value: pendingEvents,
                color: Colors.orange,
              ),
              _buildStatusRow(
                title: 'Disetujui',
                value: approvedEvents,
                color: Colors.green,
              ),
              _buildStatusRow(
                title: 'Ditolak',
                value: rejectedEvents,
                color: Colors.redAccent,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _buildStatusCard(
            title: 'Status Pesanan',
            route: '/admin-event/orders',
            rows: [
              _buildStatusRow(
                title: 'Sudah dibayar',
                value: paidOrders,
                color: Colors.green,
              ),
              _buildStatusRow(
                title: 'Menunggu pembayaran',
                value: pendingOrders,
                color: Colors.orange,
              ),
              _buildStatusRow(
                title: 'Dibatalkan',
                value: cancelledOrders,
                color: Colors.redAccent,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _buildStatusCard(
            title: 'Status Pembayaran',
            route: '/admin-event/payments',
            rows: [
              _buildStatusRow(
                title: 'Berhasil',
                value: successfulPayments,
                color: Colors.green,
              ),
              _buildStatusRow(
                title: 'Menunggu',
                value: pendingPayments,
                color: Colors.orange,
              ),
              _buildStatusRow(
                title: 'Gagal / dibatalkan',
                value: failedPayments,
                color: Colors.redAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR CONTENT
  // ============================================================

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: Colors.white70,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Dashboard belum dapat dimuat.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      drawer: const AdminEventDrawerPage(),
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (drawerContext) {
            return IconButton(
              tooltip: 'Buka menu',
              icon: const Icon(
                Icons.menu_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                Scaffold.of(drawerContext).openDrawer();
              },
            );
          },
        ),
        title: const Text(
          'Dashboard',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang dashboard',
            onPressed: _refresh,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return _buildError(snapshot.error!);
          }

          if (!snapshot.hasData) {
            return _buildError(const FormatException('Tidak ada data'));
          }

          return _buildDashboard(
            snapshot.data ?? {},
          );
        },
      ),
    );
  }
}