import 'package:flutter/material.dart';

import '../../api_service.dart';
import '../../core/app_colors.dart';
import 'admin_drawer_page.dart';

class AdminAdminEventApplicationsPage extends StatefulWidget {
  const AdminAdminEventApplicationsPage({super.key});

  @override
  State<AdminAdminEventApplicationsPage> createState() =>
      _AdminAdminEventApplicationsPageState();
}

class _AdminAdminEventApplicationsPageState
    extends State<AdminAdminEventApplicationsPage> {
  bool _isLoading = true;
  bool _isSubmitting = false;

  List<Map<String, dynamic>> _adminEventAccounts = [];

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  int _getAccountId(Map<String, dynamic> account) {
    final raw = account['user_id'] ?? account['id'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  String _getAccountName(Map<String, dynamic> account) {
    return (account['user_name'] ?? account['name'] ?? '-').toString();
  }

  String _getAccountEmail(Map<String, dynamic> account) {
    return (account['user_email'] ?? account['email'] ?? '-').toString();
  }

  String? _getCreatedAt(Map<String, dynamic> account) {
    final value = account['created_at'];
    return value?.toString();
  }

  bool _hasActivePartnership(Map<String, dynamic> account) {
    if (account['has_active_partnership'] == true) return true;
    if (account['is_partner'] != true) return false;

    final rawUntil = account['partner_until']?.toString();
    if (rawUntil == null || rawUntil.trim().isEmpty) return true;

    final parsed = DateTime.tryParse(rawUntil.trim());
    if (parsed == null) return true;
    return parsed.toUtc().isAfter(DateTime.now().toUtc());
  }

  String _formatDate(String? rawDate) {
    if (rawDate == null || rawDate.trim().isEmpty) return '-';

    final parsed = DateTime.tryParse(rawDate.trim());
    if (parsed == null) return rawDate;

    final wib = parsed.toUtc().add(const Duration(hours: 7));
    final day = wib.day.toString().padLeft(2, '0');
    final month = wib.month.toString().padLeft(2, '0');
    final year = wib.year.toString();
    final hour = wib.hour.toString().padLeft(2, '0');
    final minute = wib.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute WIB';
  }

  String _formatDateOnly(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }

  Future<void> _loadAccounts() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final data = await ApiService.getAdminEventApplications();

      if (!mounted) return;

      final activeAccounts = data.where((item) {
        final status = (item['status'] ?? item['admin_event_status'] ?? '')
            .toString()
            .toLowerCase();
        return status == 'approved';
      }).toList();

      setState(() {
        _adminEventAccounts = activeAccounts;
      });
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showPartnershipDialog(Map<String, dynamic> account) async {
    final userId = _getAccountId(account);
    if (userId <= 0) {
      _showMessage('ID akun tidak valid.', isError: true);
      return;
    }

    final name = _getAccountName(account);
    bool isPartner = account['is_partner'] == true;

    DateTime? selectedUntil;
    final rawUntil = account['partner_until']?.toString();
    if (rawUntil != null && rawUntil.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(rawUntil.trim());
      if (parsed != null) {
        final wib = parsed.toUtc().add(const Duration(hours: 7));
        selectedUntil = DateTime(wib.year, wib.month, wib.day);
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !_isSubmitting,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Pengaturan Kemitraan'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Penyelenggara: $name',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mitra resmi mendapatkan potongan biaya platform khusus sebesar '
                      '2,5% (tarif reguler 5%) untuk setiap event baru yang disetujui '
                      'selama masa kemitraan aktif.',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Aktifkan Paket Mitra (Fee 2,5%)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        isPartner
                            ? 'Status: Mitra Aktif (2,5%)'
                            : 'Status: Reguler (5%)',
                        style: TextStyle(
                          fontSize: 12,
                          color: isPartner ? Colors.amber.shade700 : Colors.grey,
                        ),
                      ),
                      value: isPartner,
                      onChanged: _isSubmitting
                          ? null
                          : (val) {
                              setDialogState(() {
                                isPartner = val;
                                if (!val) {
                                  selectedUntil = null;
                                }
                              });
                            },
                    ),
                    if (isPartner) ...[
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text(
                        'Masa Berlaku Kemitraan (Opsional)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selectedUntil == null
                            ? 'Berlaku tanpa batas waktu hingga dinonaktifkan.'
                            : 'Berlaku sampai: ${_formatDateOnly(selectedUntil!)} (23:59 WIB)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () async {
                                    final now = DateTime.now();
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: selectedUntil ??
                                          now.add(const Duration(days: 30)),
                                      firstDate: DateTime(
                                        now.year,
                                        now.month,
                                        now.day,
                                      ),
                                      lastDate: DateTime(now.year + 5),
                                    );
                                    if (picked != null) {
                                      setDialogState(() {
                                        selectedUntil = picked;
                                      });
                                    }
                                  },
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(
                              selectedUntil == null
                                  ? 'Atur Tanggal Berakhir'
                                  : 'Ubah Tanggal',
                            ),
                          ),
                          if (selectedUntil != null)
                            TextButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      setDialogState(() {
                                        selectedUntil = null;
                                      });
                                    },
                              icon: const Icon(Icons.all_inclusive, size: 16),
                              label: const Text('Tanpa Batas'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                          DateTime? utcDeadline;
                          if (isPartner && selectedUntil != null) {
                            // Akhir hari 23:59:59 WIB -> UTC (16:59:59 UTC)
                            utcDeadline = DateTime.utc(
                              selectedUntil!.year,
                              selectedUntil!.month,
                              selectedUntil!.day,
                              16,
                              59,
                              59,
                            );
                          }

                          await _savePartnership(
                            userId: userId,
                            isPartner: isPartner,
                            partnerUntil: utcDeadline,
                            dialogContext: dialogContext,
                          );
                        },
                  child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _savePartnership({
    required int userId,
    required bool isPartner,
    required DateTime? partnerUntil,
    required BuildContext dialogContext,
  }) async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await ApiService.updateAdminEventPartnership(
        userId: userId,
        isPartner: isPartner,
        partnerUntil: partnerUntil,
      );

      if (!mounted) return;

      if (dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      _showMessage(
        isPartner
            ? 'Paket kemitraan 2,5% berhasil diaktifkan.'
            : 'Status akun dikembalikan ke paket reguler (5%).',
      );
      await _loadAccounts();
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _showCreateAdminEventDialog() async {
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    final formKey = GlobalKey<FormState>();
    bool obscurePassword = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: !_isSubmitting,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Buat Akun Admin Event'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Isi data berikut untuk membuat akun Admin Event baru. '
                        'Akun akan langsung aktif setelah berhasil dibuat.',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nama Admin Event',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.isEmpty) return 'Nama wajib diisi.';
                          if (name.length < 2) return 'Nama minimal 2 karakter.';
                          if (name.length > 100) return 'Nama maksimal 100 karakter.';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          if (email.isEmpty) return 'Email wajib diisi.';
                          final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                          if (!emailRegex.hasMatch(email)) {
                            return 'Format email tidak valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: passwordController,
                        obscureText: obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setDialogState(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          final password = value ?? '';
                          if (password.isEmpty) return 'Password wajib diisi.';
                          if (password.length < 8) return 'Password minimal 8 karakter.';
                          if (password.length > 128) return 'Password maksimal 128 karakter.';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          await _createAdminEventAccount(
                            name: nameController.text.trim(),
                            email: emailController.text.trim(),
                            password: passwordController.text,
                            dialogContext: dialogContext,
                          );
                        },
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.person_add_alt_1),
                  label: Text(_isSubmitting ? 'Membuat...' : 'Buat Akun'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
  }

  Future<void> _createAdminEventAccount({
    required String name,
    required String email,
    required String password,
    required BuildContext dialogContext,
  }) async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      await ApiService.createAdminEventAccount(
        name: name,
        email: email,
        password: password,
      );

      if (!mounted) return;

      if (dialogContext.mounted) {
        Navigator.pop(dialogContext);
      }

      _showMessage('Akun Admin Event berhasil dibuat dan langsung aktif.');
      await _loadAccounts();
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Widget _buildAccountCard(Map<String, dynamic> account) {
    final name = _getAccountName(account);
    final email = _getAccountEmail(account);
    final createdAt = _getCreatedAt(account);
    final isPartnerActive = _hasActivePartnership(account);
    final isFlaggedPartner = account['is_partner'] == true;
    final partnerUntil = account['partner_until']?.toString();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isPartnerActive
                      ? Colors.amber.shade100
                      : Colors.blue.shade50,
                  child: Icon(
                    isPartnerActive
                        ? Icons.workspace_premium_rounded
                        : Icons.person_outline,
                    color: isPartnerActive
                        ? Colors.amber.shade800
                        : Colors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Aktif',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isPartnerActive
                        ? Colors.amber.withValues(alpha: 0.16)
                        : Colors.grey.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPartnerActive
                            ? Icons.verified_rounded
                            : Icons.percent_rounded,
                        size: 14,
                        color: isPartnerActive
                            ? Colors.amber.shade800
                            : Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isPartnerActive
                            ? 'Mitra (Fee 2,5%)'
                            : (isFlaggedPartner
                                ? 'Mitra Kedaluwarsa (Fee 5%)'
                                : 'Reguler (Fee 5%)'),
                        style: TextStyle(
                          color: isPartnerActive
                              ? Colors.amber.shade900
                              : Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isFlaggedPartner &&
                    partnerUntil != null &&
                    partnerUntil.trim().isNotEmpty)
                  Text(
                    's.d. ${_formatDate(partnerUntil)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    createdAt != null && createdAt.isNotEmpty
                        ? 'Ditambahkan: ${_formatDate(createdAt)}'
                        : '',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () => _showPartnershipDialog(account),
                  icon: const Icon(Icons.handshake_outlined, size: 16),
                  label: const Text('Atur Kemitraan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AdminDrawerPage(
        currentRoute: '/admin/admin-event-applications',
      ),
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        title: const Text(
          'Akun Admin Event',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoading ? null : _loadAccounts,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSubmitting ? null : _showCreateAdminEventDialog,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Buat Akun'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _adminEventAccounts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 56,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada akun Admin Event.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadAccounts,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 8, bottom: 90),
                    itemCount: _adminEventAccounts.length,
                    itemBuilder: (context, index) {
                      return _buildAccountCard(_adminEventAccounts[index]);
                    },
                  ),
                ),
    );
  }
}