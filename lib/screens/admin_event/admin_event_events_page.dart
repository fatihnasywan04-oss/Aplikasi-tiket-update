import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_theme.dart';
import 'admin_event_detail_page.dart';
import 'admin_event_form_page.dart';
import 'admin_event_drawer_page.dart';

class AdminEventEventsPage extends StatefulWidget {
  const AdminEventEventsPage({super.key});

  @override
  State<AdminEventEventsPage> createState() =>
      _AdminEventEventsPageState();
}

class _AdminEventEventsPageState
    extends State<AdminEventEventsPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadEvents();
  }

  // ============================================================
  // LOAD EVENTS
  // ============================================================

  Future<List<Map<String, dynamic>>> _loadEvents() async {
    final events = await ApiService.getMyEvents();
    return _attachTicketClasses(events);
  }

  Future<List<Map<String, dynamic>>> _attachTicketClasses(
    List<Map<String, dynamic>> events,
  ) async {
    return Future.wait(
      events.map((rawEvent) async {
        final event = Map<String, dynamic>.from(rawEvent);
        final existing = event['ticket_classes'];
        if (existing is List && existing.isNotEmpty) {
          return event;
        }

        final id = _toInt(event['id'] ?? event['event_id']);
        if (id == null || id <= 0) return event;

        try {
          final ticketClasses = await ApiService.getTicketClasses(id);
          event['ticket_classes'] = ticketClasses;
        } catch (_) {
          // Biarkan fallback ke price event jika gagal mengambil kelas tiket
        }

        return event;
      }),
    );
  }

  Future<void> _refresh() async {
    final future = _loadEvents();

    if (!mounted) return;

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (error) {
      debugPrint('[AdminEventEvents] Refresh gagal: $error');
    }
  }

  // ============================================================
  // DATA HELPERS
  // ============================================================

  int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  num? _toNum(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '');
  }

  String _eventName(Map<String, dynamic> event) {
    return (event['title'] ??
            event['name'] ??
            event['nama_event'] ??
            'Tanpa nama')
        .toString();
  }

  String _eventLocation(Map<String, dynamic> event) {
    return (event['location'] ??
            event['venue'] ??
            event['lokasi'] ??
            'Lokasi belum ditentukan')
        .toString();
  }

  // ============================================================
  // DATE WIB
  // ============================================================

  DateTime? _parseWibDate(dynamic value) {
    if (value == null) return null;

    final raw = value.toString().trim();
    if (raw.isEmpty) return null;

    try {
      final parsed = DateTime.parse(raw);

      if (RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(raw)) {
        final wib = parsed.toUtc().add(
          const Duration(hours: 7),
        );

        return DateTime(
          wib.year,
          wib.month,
          wib.day,
          wib.hour,
          wib.minute,
          wib.second,
        );
      }

      return DateTime(
        parsed.year,
        parsed.month,
        parsed.day,
        parsed.hour,
        parsed.minute,
        parsed.second,
      );
    } catch (_) {
      return null;
    }
  }

  String _formatDate(dynamic value) {
    final date = _parseWibDate(value);

    if (date == null) {
      return value?.toString() ?? 'Tanggal belum ditentukan';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${date.day.toString().padLeft(2, '0')} '
        '${months[date.month - 1]} ${date.year}, '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _eventDate(Map<String, dynamic> event) {
    final start = event['event_date'] ??
        event['start_date'] ??
        event['date'];

    final end = event['end_date'];

    if (start == null) {
      return 'Tanggal belum ditentukan';
    }

    final startDate = _formatDate(start);

    if (end == null || end.toString().trim().isEmpty) {
      return startDate;
    }

    final parsedStart = _parseWibDate(start);
    final parsedEnd = _parseWibDate(end);

    if (parsedStart != null &&
        parsedEnd != null &&
        parsedStart.year == parsedEnd.year &&
        parsedStart.month == parsedEnd.month &&
        parsedStart.day == parsedEnd.day) {
      return '${parsedStart.day.toString().padLeft(2, '0')}/'
          '${parsedStart.month.toString().padLeft(2, '0')}/'
          '${parsedStart.year} '
          '${parsedStart.hour.toString().padLeft(2, '0')}:'
          '${parsedStart.minute.toString().padLeft(2, '0')} - '
          '${parsedEnd.hour.toString().padLeft(2, '0')}:'
          '${parsedEnd.minute.toString().padLeft(2, '0')} WIB';
    }

    return '$startDate - ${_formatDate(end)}';
  }

  // ============================================================
  // CURRENCY
  // ============================================================

  String _formatRupiah(num amount) {
    final digits = amount.round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write('.');
      }

      buffer.write(digits[i]);
    }

    return 'Rp $buffer';
  }

  String _priceLabel(num amount) {
    return amount == 0 ? 'Gratis' : _formatRupiah(amount);
  }

  // ============================================================
  // TICKET CLASSES
  // ============================================================

  List<Map<String, dynamic>> _getTicketClasses(
    Map<String, dynamic> event,
  ) {
    final raw = event['ticket_classes'] ??
        event['ticketClasses'] ??
        event['ticket_classes_list'] ??
        event['ticket_types'] ??
        event['ticketTypes'];

    if (raw is! List) return [];

    return raw
        .whereType<Map<String, dynamic>>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _ticketPriceRange(Map<String, dynamic> event) {
    final ticketClasses = _getTicketClasses(event);
    final prices = <num>[];

    for (final ticket in ticketClasses) {
      final price = _toNum(
        ticket['price'] ??
            ticket['ticket_price'] ??
            ticket['harga'],
      );

      if (price != null && price.isFinite && price >= 0) {
        prices.add(price);
      }
    }

    if (prices.isNotEmpty) {
      prices.sort();

      if (prices.first == prices.last) {
        return _priceLabel(prices.first);
      }

      return '${_priceLabel(prices.first)} - ${_priceLabel(prices.last)}';
    }

    final basePrice = _toNum(
          event['price'] ??
              event['ticket_price'] ??
              event['harga'],
        ) ??
        0;

    return _priceLabel(basePrice);
  }

  // ============================================================
  // EVENT STATUS
  // ============================================================

  String _eventStatus(Map<String, dynamic> event) {
    return (event['approval_status'] ??
            event['status'] ??
            'pending')
        .toString()
        .toLowerCase();
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.redAccent;
      case 'pending':
        return Colors.orange;
      default:
        return Colors.white70;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return 'Disetujui';
      case 'rejected':
        return 'Ditolak';
      case 'pending':
        return 'Menunggu Persetujuan';
      default:
        return status;
    }
  }

  Widget _buildStatus(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _buildInfoRow({
    required IconData icon,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: AppTheme.textSecondary,
          size: 16,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _eventImagePlaceholder() {
    return ColoredBox(
      color: AppTheme.surfaceDark,
      child: Center(
        child: Icon(
          Icons.event_rounded,
          color: AppTheme.secondary,
          size: 34,
        ),
      ),
    );
  }

  // ============================================================
  // EVENT CARD
  // ============================================================

  Widget _buildEventCard(Map<String, dynamic> event) {
    final title = _eventName(event);
    final location = _eventLocation(event);
    final image = (event['image_url'] ??
        event['poster_url'] ??
        event['image'] ??
        event['gambar'] ??
        '')
      .toString()
      .trim();
    final startDate = event['event_date'] ??
      event['start_date'] ??
      event['date'] ??
      event['tanggal'];
    final dateRange = _eventDate({
      ...event,
      'event_date': startDate,
    });
    final status = _eventStatus(event);
    final ticketPriceRange = _ticketPriceRange(event);
    final isCancelled = event['is_cancelled'] == true;
    final isDeleted = event['is_deleted'] == true;
    final rejectionReason = (event['approval_rejection_reason'] ?? '')
      .toString()
      .trim();

    return Card(
      color: AppTheme.surface,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppTheme.primary.withValues(alpha: 0.15),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AdminEventDetailPage(
                event: event,
              ),
            ),
          );

          if (mounted) {
            await _refresh();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 88,
                      height: 104,
                      child: image.isEmpty
                          ? _eventImagePlaceholder()
                          : Image.network(
                              image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  _eventImagePlaceholder(),
                            ),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.text,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 7),
                        _buildStatus(status),
                        if (status == 'rejected' &&
                            rejectionReason.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Alasan: $rejectionReason',
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        if (isCancelled || isDeleted) ...[
                          const SizedBox(height: 6),
                          Text(
                            isDeleted
                                ? 'EVENT DIHAPUS'
                                : 'EVENT DIBATALKAN',
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        _buildInfoRow(
                          icon: Icons.location_on_outlined,
                          text: location,
                        ),
                        const SizedBox(height: 7),
                        _buildInfoRow(
                          icon: Icons.calendar_month_outlined,
                          text: dateRange,
                        ),
                        const SizedBox(height: 9),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.confirmation_number_outlined,
                              size: 17,
                              color: AppTheme.secondary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Jangkauan Harga',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    ticketPriceRange,
                                    style: const TextStyle(
                                      color: AppTheme.secondary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
              ),

              Divider(
                height: 26,
                color: AppTheme.border.withValues(alpha: 0.8),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.visibility_outlined,
                    color: AppTheme.textSecondary,
                    size: 17,
                  ),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'Lihat detail event',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: AppTheme.secondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmpty() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Icon(
          Icons.event_busy_outlined,
          size: 65,
          color: Colors.white.withValues(alpha: 0.4),
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text(
            'Belum Ada Event',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 35),
          child: Text(
            'Buat event pertamamu beserta kelas tiketnya, '
            'kemudian tunggu persetujuan dari Super Admin.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white60,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildError(String error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        const Icon(
          Icons.cloud_off_outlined,
          color: Colors.white54,
          size: 55,
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Gagal Memuat Event',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
            ),
          ),
        ),
        Center(
          child: FilledButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ),
      ],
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
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.text,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (drawerContext) {
            return IconButton(
              tooltip: 'Buka menu',
              icon: const Icon(Icons.menu_rounded),
              onPressed: () {
                Scaffold.of(drawerContext).openDrawer();
              },
            );
          },
        ),
        title: const Text(
          'Event Saya',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Buat Event'),
        onPressed: () async {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => const AdminEventFormPage(),
            ),
          );

          if (result == true && mounted) {
            await _refresh();
          }
        },
      ),

      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return _buildError(
                snapshot.error.toString(),
              );
            }

            final events = snapshot.data ?? [];

            if (events.isEmpty) {
              return _buildEmpty();
            }

            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event =
                    Map<String, dynamic>.from(events[index]);

                return _buildEventCard(event);
              },
            );
          },
        ),
      ),
    );
  }
}