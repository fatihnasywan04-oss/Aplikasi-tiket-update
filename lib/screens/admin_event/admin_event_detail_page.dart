import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_colors.dart';
import '../../core/currency_formatter.dart';
import 'admin_event_form_page.dart';
import 'admin_event_ticket_classes_page.dart';
import 'admin_event_orders_page.dart';
import 'admin_event_payments_page.dart';

class AdminEventDetailPage extends StatefulWidget {
  final Map<String, dynamic> event;

  const AdminEventDetailPage({
    super.key,
    required this.event,
  });

  @override
  State<AdminEventDetailPage> createState() => _AdminEventDetailPageState();
}

class _AdminEventDetailPageState extends State<AdminEventDetailPage> {
  List<Map<String, dynamic>> _ticketClasses = [];
  bool _loadingTicketClasses = true;

  int? get _eventId => int.tryParse(
        _readValue(['id', 'event_id'], fallback: ''),
      );

  @override
  void initState() {
    super.initState();
    final embedded = widget.event['ticket_classes'];
    if (embedded is List && embedded.isNotEmpty) {
      _ticketClasses = embedded
          .whereType()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _loadingTicketClasses = false;
    }
    _loadTicketClasses();
  }

  Future<void> _loadTicketClasses() async {
    final id = _eventId;
    if (id == null || id <= 0) {
      if (mounted) setState(() => _loadingTicketClasses = false);
      return;
    }

    try {
      final fetched = await ApiService.getTicketClasses(id);
      if (!mounted) return;
      setState(() {
        _ticketClasses = fetched;
        _loadingTicketClasses = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingTicketClasses = false);
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _readValue(
    List<String> keys, {
    String fallback = '-',
  }) {
    for (final key in keys) {
      final value = widget.event[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    return fallback;
  }

  String _formatDate(String value) {
    if (value == '-') return value;

    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;

    final date = parsed.toLocal();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return 'Disetujui';
      case 'pending':
        return 'Menunggu Persetujuan';
      case 'rejected':
        return 'Ditolak';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return AppColors.error;
      default:
        return Colors.grey;
    }
  }

  String _priceRangeText() {
    if (_loadingTicketClasses && _ticketClasses.isEmpty) {
      return 'Memuat...';
    }

    final prices = <num>[];
    for (final item in _ticketClasses) {
      final raw = item['price'];
      final parsed = raw is num ? raw : num.tryParse(raw?.toString() ?? '');
      if (parsed != null && parsed.isFinite && parsed >= 0) {
        prices.add(parsed);
      }
    }

    if (prices.isEmpty) {
      final fallback = num.tryParse(
        _readValue(['price', 'ticket_price'], fallback: '').trim(),
      );
      if (fallback == null) return '-';
      return fallback == 0 ? 'Gratis' : formatRupiah(fallback);
    }

    prices.sort();
    final minPrice = prices.first;
    final maxPrice = prices.last;

    String label(num amount) => amount == 0 ? 'Gratis' : formatRupiah(amount);

    if (minPrice == maxPrice) {
      return label(minPrice);
    }

    return '${label(minPrice)} - ${label(maxPrice)}';
  }

  String _totalAvailableTicketsText() {
    if (_loadingTicketClasses && _ticketClasses.isEmpty) {
      return 'Memuat...';
    }

    if (_ticketClasses.isEmpty) {
      return _readValue(['available_tickets', 'stock']);
    }

    int total = 0;
    for (final item in _ticketClasses) {
      final raw = item['available_tickets'] ?? item['stock'];
      final stock = raw is int
          ? raw
          : (raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '') ?? 0);
      total += stock;
    }

    return '$total tiket (${_ticketClasses.length} kelas tiket)';
  }

  // ============================================================
  // WIDGETS
  // ============================================================

  Widget _infoCard(String label, String value) {
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: AppColors.border.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusAndCategoryCards(String status, String category) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 300) {
          return Column(
            children: [
              _statusCard(status),
              _infoCard('Kategori', category),
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _statusCard(status)),
              const SizedBox(width: 8),
              Expanded(child: _infoCard('Kategori', category)),
            ],
          ),
        );
      },
    );
  }

  Widget _dateCards(String startDate, String endDate) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 300) {
          return Column(
            children: [
              _infoCard('Tanggal Mulai', startDate),
              _infoCard('Tanggal Selesai', endDate),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _infoCard('Tanggal Mulai', startDate)),
            const SizedBox(width: 8),
            Expanded(child: _infoCard('Tanggal Selesai', endDate)),
          ],
        );
      },
    );
  }

  Widget _statusCard(String status) {
    final color = _statusColor(status);

    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: AppColors.border.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status Persetujuan',
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: color.withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                _statusLabel(status),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            if (status.toLowerCase() == 'rejected') ...[
              const SizedBox(height: 10),
              Text(
                'Alasan penolakan: ${_readValue([
                  'rejection_reason',
                  'approval_rejection_reason',
                  'admin_event_rejection_reason',
                ])}',
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ACTIONS
  // ============================================================

  Future<void> _confirmDeleteRequest(BuildContext context, int eventId) async {
    final title = _readValue(
      ['title', 'name', 'nama_event'],
      fallback: 'Event ini',
    );
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Ajukan Penghapusan "$title"?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pengajuan penghapusan event akan ditinjau oleh Super Admin.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Alasan penghapusan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ajukan Hapus'),
          ),
        ],
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();

    if (confirmed != true || !context.mounted) return;

    try {
      await ApiService.deleteEvent(
        eventId,
        reason: reason.isEmpty ? null : reason,
      );

      if (!context.mounted) return;

      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Pengajuan penghapusan event berhasil dikirim.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengajukan penghapusan event: '
            '${e.toString().replaceFirst('Exception: ', '')}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final eventId = _eventId;

    if (eventId == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Detail Event'),
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.text,
          leading: IconButton(
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        body: const Center(
          child: Text(
            'ID event tidak valid.',
            style: TextStyle(color: AppColors.text),
          ),
        ),
      );
    }

    final status = _readValue(
      ['approval_status'],
      fallback: 'pending',
    );

    final isCancelled = widget.event['is_cancelled'] == true;
    final isDeleted = widget.event['is_deleted'] == true;
    final isUnavailable = isCancelled || isDeleted;

    final eventName = _readValue(
      ['name', 'title'],
      fallback: 'Tanpa nama',
    );
    final category = _readValue(['category']);
    final location = _readValue(['location', 'venue']);
    final startDate = _formatDate(
      _readValue(['event_date', 'start_date']),
    );
    final endDate = _formatDate(
      _readValue(['end_date']),
    );
    final description = _readValue(['description']);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Event'),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.text,
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            eventName,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          _statusAndCategoryCards(status, category),

          if (isCancelled)
            _infoCard('Kondisi Event', 'Event dibatalkan'),

          if (isDeleted)
            _infoCard('Kondisi Event', 'Event telah dihapus'),

          _infoCard('Lokasi', location),
          _dateCards(startDate, endDate),
          _infoCard('Deskripsi', description),
          _infoCard('Jangkauan Harga', _priceRangeText()),
          _infoCard('Tiket Tersedia', _totalAvailableTicketsText()),

          const SizedBox(height: 16),

          if (!isUnavailable) ...[
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AdminEventFormPage(
                      event: widget.event,
                    ),
                  ),
                );

                if (result == true && context.mounted) {
                  Navigator.pop(context, true);
                }
              },
              icon: const Icon(Icons.edit),
              label: const Text('Ajukan Perubahan Event'),
            ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AdminEventTicketClassesPage(
                      eventId: eventId,
                    ),
                  ),
                );
                _loadTicketClasses();
              },
              icon: const Icon(Icons.confirmation_number),
              label: const Text('Kelola Kelas Tiket'),
            ),

            const SizedBox(height: 8),
          ],

          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminEventOrdersPage(
                    eventId: eventId,
                    eventTitle: eventName,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.receipt_long),
            label: const Text('Lihat Pesanan'),
          ),

          const SizedBox(height: 8),

          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminEventPaymentsPage(
                    eventId: eventId,
                    eventTitle: eventName,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.payments),
            label: const Text('Lihat Pembayaran'),
          ),

          if (!isUnavailable) ...[
            const SizedBox(height: 16),

            TextButton.icon(
              onPressed: () => _confirmDeleteRequest(context, eventId),
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.red,
              ),
              label: const Text(
                'Ajukan Penghapusan Event',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}