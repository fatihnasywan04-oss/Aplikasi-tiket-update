import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../api_service.dart';
import '../../core/app_theme.dart';
import 'admin_event_drawer_page.dart';

class AdminEventReportsPage extends StatefulWidget {
  const AdminEventReportsPage({super.key});

  @override
  State<AdminEventReportsPage> createState() =>
      _AdminEventReportsPageState();
}

class _AdminEventReportsPageState
    extends State<AdminEventReportsPage> {
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  bool _isActivePartner = false;
  List<Map<String, dynamic>> _reports = [];

  int _totalEvents = 0;
  int _totalOrders = 0;
  int _totalTickets = 0;
  double _totalRevenue = 0;
  double _totalFee = 0;
  double _totalNet = 0;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  bool _parseBool(dynamic value) {
    if (value is bool) return value;
    final text = value?.toString().trim().toLowerCase();
    return text == 'true' || text == '1';
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(
          value.toString().replaceAll(',', ''),
        ) ??
        0;
  }

  double get _defaultFeeRate => _isActivePartner ? 0.025 : 0.05;

  double _getFeeRate(Map<String, dynamic> report) {
    final raw = report['applied_fee_rate'];
    if (raw == null) return _defaultFeeRate;
    final parsed = _toDouble(raw);
    return parsed > 0 ? parsed : _defaultFeeRate;
  }

  String _formatPercent(double ratio) {
    final pct = ratio * 100;
    if ((pct - pct.roundToDouble()).abs() < 0.001) {
      return '${pct.round()}%';
    }
    return '${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
  }

  String _readValue(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '-',
  }) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    return fallback;
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return '-';

    final parsed = DateTime.tryParse(raw.toString().trim());
    if (parsed == null) return raw.toString();

    final wib = parsed.toUtc().add(const Duration(hours: 7));
    return '${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(wib)} WIB';
  }

  String _timestampSuffix() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    return '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _loadReports() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getOrganizerEventReports(),
        ApiService.getMe().catchError((_) => <String, dynamic>{}),
      ]);

      final response = results[0];
      final me = results[1];

      final isPartnerFlag = _parseBool(me['is_partner']);
      final rawPartnerUntil = me['partner_until']?.toString().trim();
      final partnerUntil =
          (rawPartnerUntil != null && rawPartnerUntil.isNotEmpty)
              ? DateTime.tryParse(rawPartnerUntil)?.toUtc()
              : null;
      final isActivePartner = isPartnerFlag &&
          (partnerUntil == null ||
              partnerUntil.isAfter(DateTime.now().toUtc()));

      final rawReports = response['reports'];
      final reports = <Map<String, dynamic>>[];

      if (rawReports is List) {
        for (final item in rawReports) {
          if (item is Map) {
            reports.add(Map<String, dynamic>.from(item));
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _isActivePartner = isActivePartner;
        _reports = reports;
        _totalEvents = _toInt(response['total_events']);
        _totalOrders = _toInt(response['total_paid_orders']);
        _totalTickets = _toInt(response['total_tickets_sold']);
        _totalRevenue = _toDouble(response['total_sales']);
        _totalFee = _toDouble(response['total_platform_fee']);
        _totalNet = _toDouble(response['total_net_income']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _formatRupiah(num value) {
    final rounded = value.round();
    final text = rounded.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);
      final remaining = text.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
    }

    return 'Rp ${buffer.toString()}';
  }

  // ============================================================
  // EKSPOR EXCEL (.XLS SPREADSHEETML)
  // ============================================================

  String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  Future<void> _exportToExcel() async {
    if (_exporting) return;

    setState(() => _exporting = true);

    try {
      final printedAt = _formatDate(DateTime.now().toUtc().toIso8601String());
      final buffer = StringBuffer();

      buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
      buffer.writeln('<?mso-application progid="Excel.Sheet"?>');
      buffer.writeln(
        '<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
        'xmlns:o="urn:schemas-microsoft-com:office:office" '
        'xmlns:x="urn:schemas-microsoft-com:office:excel" '
        'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">',
      );
      buffer.writeln('<Styles>');
      buffer.writeln(
        '<Style ss:ID="Title"><Font ss:Bold="1" ss:Size="14"/></Style>',
      );
      buffer.writeln(
        '<Style ss:ID="Header">'
        '<Font ss:Bold="1" ss:Color="#FFFFFF"/>'
        '<Interior ss:Color="#1E293B" ss:Pattern="Solid"/>'
        '</Style>',
      );
      buffer.writeln(
        '<Style ss:ID="Bold"><Font ss:Bold="1"/></Style>',
      );
      buffer.writeln(
        '<Style ss:ID="Currency"><NumberFormat ss:Format="#,##0"/></Style>',
      );
      buffer.writeln('</Styles>');
      buffer.writeln('<Worksheet ss:Name="Laporan Penjualan">');
      buffer.writeln('<Table>');

      buffer.writeln(
        '<Row><Cell ss:StyleID="Title"><Data ss:Type="String">Laporan Penjualan Event Saya</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Tanggal Ekspor: ${_escapeXml(printedAt)}</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Status Akun: ${_isActivePartner ? "Mitra (Biaya 2,5%)" : "Reguler (Biaya 5%)"}</Data></Cell></Row>',
      );
      buffer.writeln('<Row></Row>');

      buffer.writeln(
        '<Row><Cell ss:StyleID="Bold"><Data ss:Type="String">Ringkasan Laporan</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Event Saya</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalEvents</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Pesanan Lunas</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalOrders</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Tiket Terjual</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalTickets</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Omzet (Rp)</Data></Cell>'
        '<Cell ss:StyleID="Currency"><Data ss:Type="Number">${_totalRevenue.round()}</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Biaya Platform (Rp)</Data></Cell>'
        '<Cell ss:StyleID="Currency"><Data ss:Type="Number">${_totalFee.round()}</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Pendapatan Bersih (Rp)</Data></Cell>'
        '<Cell ss:StyleID="Currency"><Data ss:Type="Number">${_totalNet.round()}</Data></Cell></Row>',
      );
      buffer.writeln('<Row></Row>');

      const headers = [
        'No',
        'Nama Event',
        'Jadwal Selesai',
        'Pesanan Lunas',
        'Tiket Terjual',
        'Total Omzet (Rp)',
        'Tarif Biaya',
        'Biaya Platform (Rp)',
        'Pendapatan Bersih (Rp)',
      ];

      buffer.writeln('<Row>');
      for (final h in headers) {
        buffer.writeln(
          '<Cell ss:StyleID="Header"><Data ss:Type="String">${_escapeXml(h)}</Data></Cell>',
        );
      }
      buffer.writeln('</Row>');

      for (int i = 0; i < _reports.length; i++) {
        final report = _reports[i];
        final eventName = _readValue(
          report,
          ['event_name', 'event_title', 'title', 'name'],
          fallback: 'Tanpa nama',
        );
        final endDate = _formatDate(report['end_date'] ?? report['event_date']);
        final orders = _toInt(
          report['paid_order_count'] ?? report['order_count'],
        );
        final tickets = _toInt(
          report['tickets_sold'] ?? report['ticket_count'],
        );
        final sales = _toDouble(report['total_sales']).round();
        final feeRate = _getFeeRate(report);
        final fee = _toDouble(report['platform_fee']).round();
        final net = _toDouble(report['net_income']).round();

        buffer.writeln('<Row>');
        buffer.writeln('<Cell><Data ss:Type="Number">${i + 1}</Data></Cell>');
        buffer.writeln(
          '<Cell><Data ss:Type="String">${_escapeXml(eventName)}</Data></Cell>',
        );
        buffer.writeln(
          '<Cell><Data ss:Type="String">${_escapeXml(endDate)}</Data></Cell>',
        );
        buffer.writeln('<Cell><Data ss:Type="Number">$orders</Data></Cell>');
        buffer.writeln('<Cell><Data ss:Type="Number">$tickets</Data></Cell>');
        buffer.writeln(
          '<Cell ss:StyleID="Currency"><Data ss:Type="Number">$sales</Data></Cell>',
        );
        buffer.writeln(
          '<Cell><Data ss:Type="String">${_formatPercent(feeRate)}</Data></Cell>',
        );
        buffer.writeln(
          '<Cell ss:StyleID="Currency"><Data ss:Type="Number">$fee</Data></Cell>',
        );
        buffer.writeln(
          '<Cell ss:StyleID="Currency"><Data ss:Type="Number">$net</Data></Cell>',
        );
        buffer.writeln('</Row>');
      }

      buffer.writeln('</Table>');
      buffer.writeln('</Worksheet>');
      buffer.writeln('</Workbook>');

      final bytes = Uint8List.fromList(utf8.encode(buffer.toString()));
      final fileName = 'laporan_event_saya_${_timestampSuffix()}';

      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: bytes,
        fileExtension: 'xls',
        mimeType: MimeType.microsoftExcel,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('File Excel berhasil disimpan ($fileName.xls).'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor Excel: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  // ============================================================
  // EKSPOR PDF
  // ============================================================

  Future<void> _exportToPdf() async {
    if (_exporting) return;

    setState(() => _exporting = true);

    try {
      final doc = pw.Document();
      final printedAt = _formatDate(DateTime.now().toUtc().toIso8601String());

      final tableHeaders = [
        'No',
        'Nama Event',
        'Jadwal Selesai',
        'Lunas',
        'Tiket',
        'Total Omzet',
        'Tarif',
        'Biaya Platform',
        'Pendapatan Bersih',
      ];

      final tableData = List<List<String>>.generate(_reports.length, (i) {
        final report = _reports[i];
        final eventName = _readValue(
          report,
          ['event_name', 'event_title', 'title', 'name'],
          fallback: 'Tanpa nama',
        );
        final feeRate = _getFeeRate(report);

        return [
          '${i + 1}',
          eventName,
          _formatDate(report['end_date'] ?? report['event_date']),
          '${_toInt(report['paid_order_count'] ?? report['order_count'])}',
          '${_toInt(report['tickets_sold'] ?? report['ticket_count'])}',
          _formatRupiah(_toDouble(report['total_sales'])),
          _formatPercent(feeRate),
          _formatRupiah(_toDouble(report['platform_fee'])),
          _formatRupiah(_toDouble(report['net_income'])),
        ];
      });

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          build: (context) => [
            pw.Text(
              'Laporan Penjualan Event Saya',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Dicetak pada: $printedAt | Status Akun: ${_isActivePartner ? "Mitra (Biaya 2,5%)" : "Reguler (Biaya 5%)"}',
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: PdfColors.grey300),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _pdfMetric('Total Event', '$_totalEvents'),
                  _pdfMetric('Pesanan Lunas', '$_totalOrders'),
                  _pdfMetric('Tiket Terjual', '$_totalTickets'),
                  _pdfMetric('Total Omzet', _formatRupiah(_totalRevenue)),
                  _pdfMetric('Biaya Platform', _formatRupiah(_totalFee)),
                  _pdfMetric('Pendapatan Bersih', _formatRupiah(_totalNet)),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Laporan Per Event',
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            if (tableData.isEmpty)
              pw.Text(
                'Belum ada data laporan event.',
                style: const pw.TextStyle(fontSize: 11),
              )
            else
              pw.TableHelper.fromTextArray(
                headers: tableHeaders,
                data: tableData,
                headerStyle: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.blueGrey900,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 5,
                ),
                oddRowDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey50,
                ),
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
              ),
            pw.SizedBox(height: 12),
            pw.Text(
              '* Pendapatan dihitung dari pesanan berstatus lunas. '
              'Tarif biaya platform menyesuaikan status paket penyelenggara saat event disetujui (5% reguler atau 2,5% mitra).',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
          ],
        ),
      );

      final bytes = await doc.save();
      final fileName = 'laporan_event_saya_${_timestampSuffix()}';

      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('File PDF berhasil disimpan ($fileName.pdf).'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor PDF: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  pw.Widget _pdfMetric(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(
            fontSize: 8.5,
            color: PdfColors.grey700,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SUMMARY CARDS (2 KOLOM & FULL WIDTH)
  // ============================================================

  Widget _summaryCard(
    String title,
    String value,
    IconData icon, {
    bool compact = false,
    Color? valueColor,
  }) {
    return Card(
      color: AppTheme.surface,
      margin: EdgeInsets.only(bottom: compact ? 0 : 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          vertical: compact ? 14 : 16,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: AppTheme.primary,
              size: compact ? 24 : 30,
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
                      color: Colors.white60,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: valueColor ?? Colors.white,
                      fontSize: compact ? 15 : 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryPairRow(Widget left, Widget right) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: left),
          const SizedBox(width: 10),
          Expanded(child: right),
        ],
      ),
    );
  }

  Widget _eventCard(Map<String, dynamic> report) {
    final name = _readValue(
      report,
      ['event_name', 'event_title', 'title', 'name'],
      fallback: 'Tanpa nama',
    );

    final paidOrders = _toInt(
      report['paid_order_count'] ?? report['order_count'],
    );
    final ticketsSold = _toInt(
      report['tickets_sold'] ?? report['ticket_count'],
    );
    final revenue = _toDouble(report['total_sales']);
    final fee = _toDouble(report['platform_fee']);
    final netIncome = _toDouble(report['net_income']);

    final feeRate = _getFeeRate(report);
    final netRate = 1.0 - feeRate;
    final isPartnerRate = feeRate <= 0.025;
    final feePercentLabel = _formatPercent(feeRate);

    return Card(
      color: AppTheme.surface,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (isPartnerRate) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Mitra',
                      style: TextStyle(
                        color: Colors.amber,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Disetujui',
                    style: TextStyle(
                      color: Colors.green,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _detailRow(
              'Jumlah Pesanan Lunas',
              '$paidOrders',
            ),
            _detailRow(
              'Tiket Terjual',
              '$ticketsSold tiket',
            ),
            _detailRow(
              'Total Omzet',
              _formatRupiah(revenue),
            ),
            _detailRow(
              'Biaya Platform ($feePercentLabel)',
              _formatRupiah(fee),
            ),
            const Divider(
              color: Colors.white24,
              height: 22,
            ),
            _detailRow(
              'Pendapatan Bersih',
              _formatRupiah(netIncome),
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    String label,
    String value, {
    bool highlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: highlight ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight:
                    highlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: highlight ? Colors.greenAccent : Colors.white,
              fontSize: 12,
              fontWeight:
                  highlight ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    final defaultFeeLabel = _formatPercent(_defaultFeeRate);
    final defaultNetLabel = _formatPercent(1.0 - _defaultFeeRate);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 12),
        _summaryPairRow(
          _summaryCard(
            'Total Event Saya',
            '$_totalEvents',
            Icons.event,
            compact: true,
          ),
          _summaryCard(
            'Pesanan Lunas',
            '$_totalOrders',
            Icons.receipt_long,
            compact: true,
          ),
        ),
        _summaryPairRow(
          _summaryCard(
            'Tiket Terjual',
            '$_totalTickets',
            Icons.confirmation_number,
            compact: true,
          ),
          _summaryCard(
            'Total Omzet',
            _formatRupiah(_totalRevenue),
            Icons.account_balance_wallet,
            compact: true,
          ),
        ),
        _summaryPairRow(
          _summaryCard(
            'Total Biaya Platform',
            _formatRupiah(_totalFee),
            Icons.percent,
            compact: true,
          ),
          _summaryCard(
            'Pendapatan Bersih',
            _formatRupiah(_totalNet),
            Icons.payments,
            compact: true,
            valueColor: Colors.greenAccent,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Laporan Per Event',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (_reports.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Anda belum memiliki laporan event.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          )
        else
          ..._reports.map(_eventCard),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      drawer: const AdminEventDrawerPage(),
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.text,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Buka menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        actions: [
          if (!_loading && _error == null)
            PopupMenuButton<String>(
              tooltip: 'Ekspor laporan',
              enabled: !_exporting,
              color: AppTheme.surface,
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.download_rounded),
              onSelected: (value) {
                if (value == 'excel') {
                  _exportToExcel();
                } else if (value == 'pdf') {
                  _exportToPdf();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'excel',
                  child: Row(
                    children: [
                      Icon(
                        Icons.table_view_rounded,
                        color: Colors.greenAccent,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Ekspor ke Excel (.xls)',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'pdf',
                  child: Row(
                    children: [
                      Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Ekspor ke PDF (.pdf)',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          IconButton(
            onPressed: _loading ? null : _loadReports,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang laporan',
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.redAccent,
                          size: 45,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Gagal memuat laporan:\n$_error',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadReports,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadReports,
                  child: _buildReportContent(),
                ),
    );
  }
}