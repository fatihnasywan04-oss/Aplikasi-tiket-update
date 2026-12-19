import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../api_service.dart';
import '../../core/app_colors.dart';
import 'admin_drawer_page.dart';

class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  List<Map<String, dynamic>> _reports = [];

  int _totalEvents = 0;
  int _totalOrders = 0;
  int _totalTickets = 0;

  num _totalSales = 0;
  num _totalPlatformFee = 0;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  // ============================================================
  // RESPONSE HELPERS
  // ============================================================

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  num _toNumber(dynamic value) {
    if (value is num) return value;

    if (value == null) return 0;

    final normalized = value.toString().trim();

    if (normalized.isEmpty) return 0;

    return num.tryParse(normalized) ?? 0;
  }

  double _getFeeRate(Map<String, dynamic> report) {
    final raw = report['applied_fee_rate'];
    if (raw == null) return 0.05;
    final parsed = _toNumber(raw).toDouble();
    return parsed > 0 ? parsed : 0.05;
  }

  String _formatPercent(double ratio) {
    final pct = ratio * 100;
    if ((pct - pct.roundToDouble()).abs() < 0.001) {
      return '${pct.round()}%';
    }
    return '${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    final text = value.toString().trim();

    if (text.isEmpty) return null;

    return DateTime.tryParse(text)?.toLocal();
  }

  String _value(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = data[key];

      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }

    return fallback;
  }

  // ============================================================
  // CURRENCY FORMAT
  // ============================================================

  String _formatCurrency(num value) {
    final digits = value.round().toString();
    final result = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        result.write('.');
      }

      result.write(digits[i]);
    }

    return 'Rp $result';
  }

  // ============================================================
  // DATE FORMAT
  // ============================================================

  String _formatDate(dynamic value) {
    final date = _parseDate(value);

    if (date == null) {
      return 'Tanggal tidak tersedia';
    }

    return DateFormat('dd MMMM yyyy', 'id_ID').format(date);
  }

  String _timestampSuffix() {
    final now = DateTime.now();
    return '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // LOAD REPORTS DARI BACKEND
  // ============================================================

  Future<void> _loadReports() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await ApiService.getAdminEventReports();

      final rawReports = response['reports'];

      final reports = <Map<String, dynamic>>[];

      if (rawReports is List) {
        for (final item in rawReports) {
          if (item is! Map) continue;

          final report = Map<String, dynamic>.from(item);

          final totalSales = _toNumber(
            report['total_sales'],
          );

          final platformFee = _toNumber(
            report['platform_fee'],
          );

          final netIncome = _toNumber(
            report['net_income'],
          );

          reports.add({
            ...report,
            'event_id': _toInt(report['event_id']),
            'event_name': _value(
              report,
              ['event_name', 'event_title', 'title', 'name'],
              fallback: 'Event tanpa nama',
            ),
            'end_date': report['end_date'] ?? report['event_date'],
            'paid_order_count': _toInt(
              report['paid_order_count'] ?? report['order_count'],
            ),
            'tickets_sold': _toInt(
              report['tickets_sold'] ?? report['ticket_count'],
            ),
            'total_sales': totalSales,
            'platform_fee': platformFee,
            'net_income': netIncome,
          });
        }
      }

      reports.sort((a, b) {
        final dateA = _parseDate(a['end_date']);
        final dateB = _parseDate(b['end_date']);

        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;

        return dateB.compareTo(dateA);
      });

      final calculatedOrders = reports.fold<int>(
        0,
        (total, item) => total + _toInt(item['paid_order_count']),
      );

      final calculatedTickets = reports.fold<int>(
        0,
        (total, item) => total + _toInt(item['tickets_sold']),
      );

      final calculatedSales = reports.fold<num>(
        0,
        (total, item) => total + _toNumber(item['total_sales']),
      );

      final calculatedFee = reports.fold<num>(
        0,
        (total, item) => total + _toNumber(item['platform_fee']),
      );

      if (!mounted) return;

      setState(() {
        _reports = reports;

        _totalEvents = _toInt(
          response['total_events'],
        );

        _totalOrders = _toInt(
          response['total_paid_orders'],
        );

        _totalTickets = _toInt(
          response['total_tickets_sold'],
        );

        _totalSales = _toNumber(
          response['total_sales'],
        );

        _totalPlatformFee = _toNumber(
          response['total_platform_fee'],
        );

        if (!response.containsKey('total_events')) {
          _totalEvents = reports.length;
        }

        if (!response.containsKey('total_paid_orders')) {
          _totalOrders = calculatedOrders;
        }

        if (!response.containsKey('total_tickets_sold')) {
          _totalTickets = calculatedTickets;
        }

        if (!response.containsKey('total_sales')) {
          _totalSales = calculatedSales;
        }

        if (!response.containsKey('total_platform_fee')) {
          _totalPlatformFee = calculatedFee;
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst(
              'Exception: ',
              '',
            );
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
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
      final printedAt = _formatDate(DateTime.now().toIso8601String());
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
      buffer.writeln('<Worksheet ss:Name="Laporan Platform">');
      buffer.writeln('<Table>');

      // Judul & Ringkasan
      buffer.writeln(
        '<Row><Cell ss:StyleID="Title"><Data ss:Type="String">Laporan Transaksi Platform Hikari</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Tanggal Ekspor: $printedAt</Data></Cell></Row>',
      );
      buffer.writeln('<Row></Row>');

      buffer.writeln(
        '<Row><Cell ss:StyleID="Bold"><Data ss:Type="String">Ringkasan Transaksi Platform</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Event Tercatat</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalEvents</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Pesanan Lunas</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalOrders</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Tiket Terjual</Data></Cell>'
        '<Cell><Data ss:Type="Number">$_totalTickets</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Nilai Transaksi (GMV)</Data></Cell>'
        '<Cell ss:StyleID="Currency"><Data ss:Type="Number">${_totalSales.round()}</Data></Cell></Row>',
      );
      buffer.writeln(
        '<Row><Cell><Data ss:Type="String">Total Pendapatan Komisi Platform</Data></Cell>'
        '<Cell ss:StyleID="Currency"><Data ss:Type="Number">${_totalPlatformFee.round()}</Data></Cell></Row>',
      );
      buffer.writeln('<Row></Row>');

      // Header Tabel Event
      const headers = [
        'No',
        'Nama Event',
        'Penyelenggara',
        'Jadwal Selesai',
        'Pesanan Lunas',
        'Tiket Terjual',
        'Total Penjualan (Rp)',
        'Tarif Komisi',
        'Komisi Platform (Rp)',
        'Pendapatan Bersih Penyelenggara (Rp)',
      ];

      buffer.writeln('<Row>');
      for (final h in headers) {
        buffer.writeln(
          '<Cell ss:StyleID="Header"><Data ss:Type="String">${_escapeXml(h)}</Data></Cell>',
        );
      }
      buffer.writeln('</Row>');

      // Baris Data
      for (int i = 0; i < _reports.length; i++) {
        final report = _reports[i];
        final eventName = _value(
          report,
          ['event_name', 'event_title', 'title', 'name'],
          fallback: 'Event tanpa nama',
        );
        final creatorName = _value(
          report,
          ['creator_name', 'organizer_name'],
          fallback: 'Super Admin',
        );
        final creatorRole = _value(
          report,
          ['creator_role'],
          fallback: 'admin',
        ).toLowerCase();
        final organizer = creatorRole == 'admin'
            ? '$creatorName (Super Admin)'
            : creatorName;
        final endDate = _formatDate(report['end_date']);
        final orders = _toInt(report['paid_order_count']);
        final tickets = _toInt(report['tickets_sold']);
        final sales = _toNumber(report['total_sales']).round();
        final feeRate = _getFeeRate(report);
        final fee = _toNumber(report['platform_fee']).round();
        final net = _toNumber(report['net_income']).round();

        buffer.writeln('<Row>');
        buffer.writeln('<Cell><Data ss:Type="Number">${i + 1}</Data></Cell>');
        buffer.writeln(
          '<Cell><Data ss:Type="String">${_escapeXml(eventName)}</Data></Cell>',
        );
        buffer.writeln(
          '<Cell><Data ss:Type="String">${_escapeXml(organizer)}</Data></Cell>',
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
      final fileName = 'laporan_platform_${_timestampSuffix()}';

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
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor Excel: $e'),
          backgroundColor: AppColors.error,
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
      final printedAt = _formatDate(DateTime.now().toIso8601String());

      final tableHeaders = [
        'No',
        'Event',
        'Penyelenggara',
        'Selesai',
        'Lunas',
        'Tiket',
        'Total Penjualan',
        'Tarif',
        'Komisi',
        'Pendapatan Bersih',
      ];

      final tableData = List<List<String>>.generate(_reports.length, (i) {
        final report = _reports[i];
        final eventName = _value(
          report,
          ['event_name', 'event_title', 'title', 'name'],
          fallback: 'Event tanpa nama',
        );
        final creatorName = _value(
          report,
          ['creator_name', 'organizer_name'],
          fallback: 'Super Admin',
        );
        final creatorRole = _value(
          report,
          ['creator_role'],
          fallback: 'admin',
        ).toLowerCase();
        final organizer = creatorRole == 'admin'
            ? '$creatorName (Super Admin)'
            : creatorName;
        final feeRate = _getFeeRate(report);

        return [
          '${i + 1}',
          eventName,
          organizer,
          _formatDate(report['end_date']),
          '${_toInt(report['paid_order_count'])}',
          '${_toInt(report['tickets_sold'])}',
          _formatCurrency(_toNumber(report['total_sales'])),
          _formatPercent(feeRate),
          _formatCurrency(_toNumber(report['platform_fee'])),
          _formatCurrency(_toNumber(report['net_income'])),
        ];
      });

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          build: (context) => [
            pw.Text(
              'Laporan Transaksi Platform',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Dicetak pada: $printedAt',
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
                  _pdfMetric(
                    'Total Transaksi (GMV)',
                    _formatCurrency(_totalSales),
                  ),
                  _pdfMetric(
                    'Total Komisi Platform',
                    _formatCurrency(_totalPlatformFee),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Rincian Transaksi Per Event',
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            if (tableData.isEmpty)
              pw.Text(
                'Belum ada data transaksi event.',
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
              'Catatan: Tarif komisi platform adalah 5% untuk penyelenggara reguler dan 2,5% untuk penyelenggara mitra resmi, '
              'dihitung dari total penjualan lunas masing-masing event.',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey700,
              ),
            ),
          ],
        ),
      );

      final bytes = await doc.save();
      final fileName = 'laporan_platform_${_timestampSuffix()}';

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
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor PDF: $e'),
          backgroundColor: AppColors.error,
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
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        title: const Text(
          'Laporan Platform',
          style: TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (!_loading && _error == null)
            PopupMenuButton<String>(
              tooltip: 'Ekspor laporan',
              enabled: !_exporting,
              color: AppColors.surface,
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.gold,
                      ),
                    )
                  : const Icon(
                      Icons.download_rounded,
                      color: AppColors.gold,
                    ),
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
                        color: AppColors.success,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Ekspor ke Excel (.xls)',
                        style: TextStyle(color: AppColors.text),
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
                        color: AppColors.error,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Ekspor ke PDF (.pdf)',
                        style: TextStyle(color: AppColors.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _loadReports,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.gold,
            ),
          ),
        ],
      ),
      drawer: const AdminDrawerPage(
        currentRoute: '/admin/reports',
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.gold,
              ),
            )
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadReports,
                  color: AppColors.gold,
                  backgroundColor: AppColors.surface,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(18),
                    children: [
                      _buildSummary(),
                      const SizedBox(height: 25),
                      const Text(
                        'Rincian Transaksi Per Event',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Menampilkan transaksi lunas dari seluruh event di platform ini.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 15),
                      if (_reports.isEmpty)
                        _buildEmpty()
                      else
                        ..._reports.map(_buildReportCard),
                    ],
                  ),
                ),
    );
  }

  // ============================================================
  // SUMMARY CARD
  // ============================================================

  Widget _buildSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _summaryPairRow(
          _summaryCard(
            'Total event tercatat',
            '$_totalEvents event',
            Icons.event,
            compact: true,
          ),
          _summaryCard(
            'Total pesanan lunas',
            '$_totalOrders pesanan',
            Icons.receipt_long,
            compact: true,
          ),
        ),
        _summaryPairRow(
          _summaryCard(
            'Total tiket terjual',
            '$_totalTickets tiket',
            Icons.confirmation_number,
            compact: true,
          ),
          _summaryCard(
            'Total nilai transaksi (GMV)',
            _formatCurrency(_totalSales),
            Icons.account_balance_wallet,
            compact: true,
          ),
        ),
        _summaryCard(
          'Total pendapatan komisi platform',
          _formatCurrency(_totalPlatformFee),
          Icons.percent,
          valueColor: AppColors.gold,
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
      color: AppColors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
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
              color: AppColors.gold,
              size: compact ? 24 : 30,
            ),
            SizedBox(width: compact ? 10 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      maxLines: 1,
                      style: TextStyle(
                        color: valueColor ?? AppColors.text,
                        fontSize: compact ? 15 : 17,
                        fontWeight: FontWeight.bold,
                      ),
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
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SUMMARY ROW
  // ============================================================

  Widget _summaryRow(
    String label,
    String value, {
    Color valueColor = AppColors.text,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // REPORT CARD
  // ============================================================

  Widget _buildReportCard(
    Map<String, dynamic> report,
  ) {
    final totalSales = _toNumber(
      report['total_sales'],
    );

    final platformFee = _toNumber(
      report['platform_fee'],
    );

    final netIncome = _toNumber(
      report['net_income'],
    );

    final feeRate = _getFeeRate(report);
    final netRate = 1.0 - feeRate;
    final isPartnerRate = feeRate <= 0.025;
    final feePercentLabel = _formatPercent(feeRate);
    final netPercentLabel = _formatPercent(netRate);

    final orderCount = _toInt(
      report['paid_order_count'],
    );

    final ticketCount = _toInt(
      report['tickets_sold'],
    );

    final eventName = _value(
      report,
      ['event_name', 'event_title', 'title', 'name'],
      fallback: 'Event tanpa nama',
    );

    final formattedDate = _formatDate(
      report['end_date'],
    );

    final creatorName = _value(
      report,
      ['creator_name', 'organizer_name'],
      fallback: 'Super Admin',
    );

    final creatorRole = _value(
      report,
      ['creator_role'],
      fallback: 'admin',
    ).toLowerCase();

    final isSuperAdminEvent = creatorRole == 'admin';
    final organizerLabel = isSuperAdminEvent
        ? 'Penyelenggara: $creatorName (Super Admin)'
        : 'Penyelenggara: $creatorName';

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryPale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.event_available_rounded,
                  color: AppColors.gold,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eventName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      organizerLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSuperAdminEvent
                            ? AppColors.gold
                            : AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Jadwal selesai: $formattedDate',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (isPartnerRate) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Mitra',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.success,
                size: 20,
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 15),
            child: Divider(
              color: AppColors.border,
              height: 1,
            ),
          ),
          _summaryRow(
            'Pesanan lunas',
            '$orderCount pesanan',
          ),
          const SizedBox(height: 11),
          _summaryRow(
            'Tiket terjual',
            '$ticketCount tiket',
          ),
          const SizedBox(height: 11),
          _summaryRow(
            'Total penjualan event',
            _formatCurrency(totalSales),
          ),
          const SizedBox(height: 11),
          _summaryRow(
            'Komisi platform ($feePercentLabel)',
            _formatCurrency(platformFee),
            valueColor: AppColors.gold,
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Pendapatan bersih',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _formatCurrency(netIncome),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.all(28),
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
            Icons.description_outlined,
            color: AppColors.gold,
            size: 45,
          ),
          SizedBox(height: 13),
          Text(
            'Belum ada data laporan event.',
            style: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 7),
          Text(
            'Rincian transaksi akan muncul di sini setelah ada event '
            'yang disetujui di platform, termasuk riwayat event yang '
            'telah dihapus secara soft delete.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: AppColors.error,
              size: 44,
            ),
            const SizedBox(height: 12),
            const Text(
              'Laporan gagal dimuat.',
              style: TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Terjadi kesalahan.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: _loadReports,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}