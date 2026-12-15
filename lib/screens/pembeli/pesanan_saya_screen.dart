import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'review_produk_screen.dart';

class PesananSayaScreen extends StatefulWidget {
  const PesananSayaScreen({super.key});

  @override
  State<PesananSayaScreen> createState() => _PesananSayaScreenState();
}

class _PesananSayaScreenState extends State<PesananSayaScreen> {
  final supabase = Supabase.instance.client;

  static const Color primaryColor = Color(0xFF006B42);
  static const Color backgroundColor = Color(0xFFF5F7F6);

  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _pesanan = [];
  Set<String> _reviewedItems = {};

  // ID pesanan yang sedang dibatalkan.
  final Set<String> _pesananSedangDibatalkan = {};

  // ID pesanan yang sedang dikonfirmasi.
  final Set<String> _pesananSedangDikonfirmasi = {};

  String _filterStatus = 'Semua';

  // Cache URL bukti pengiriman.
  final Map<String, Future<String?>> _buktiFutures = {};

  final List<String> _filters = [
    'Semua',
    'Menunggu',
    'Diproses',
    'Selesai',
    'Dibatalkan',
  ];

  String _reviewKey(String orderId, String productId) {
    return '${orderId}_$productId';
  }

  @override
  void initState() {
    super.initState();
    _muatPesanan();
  }

  // ============================================================
  // MEMUAT PESANAN
  // ============================================================

  Future<void> _muatPesanan() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
        _buktiFutures.clear();
      });
    }

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      final response = await supabase
          .from('orders')
          .select(
            'id, buyer_name, delivery_address, '
            'total_amount, status, items, created_at, '
            'seller_id, proof_url, shipping_note',
          )
          .eq('buyer_id', user.id)
          .order('created_at', ascending: false);

      final data = List<Map<String, dynamic>>.from(
        (response as List).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );

      final reviewResponse = await supabase
          .from('reviews')
          .select('order_id, product_id')
          .eq('buyer_id', user.id);

      final reviewed = <String>{};

      for (final item in reviewResponse) {
        final orderId = item['order_id']?.toString() ?? '';
        final productId = item['product_id']?.toString() ?? '';

        if (orderId.isNotEmpty && productId.isNotEmpty) {
          reviewed.add(_reviewKey(orderId, productId));
        }
      }

      if (!mounted) return;

      setState(() {
        _pesanan = data;
        _reviewedItems = reviewed;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // ============================================================
  // PEMBATALAN PESANAN PEMBELI
  // ============================================================

  Future<void> _batalkanPesanan(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString() ?? '';
    final status = order['status']?.toString().toLowerCase() ?? '';

    if (orderId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID pesanan tidak ditemukan.')),
      );
      return;
    }

    if (status != 'pending') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pesanan tidak dapat dibatalkan karena sudah diproses.',
          ),
        ),
      );
      return;
    }

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Batalkan Pesanan?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: const Text(
            'Apakah kamu yakin ingin membatalkan pesanan ini? '
            'Pesanan yang sudah dibatalkan tidak dapat diproses kembali.',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Tidak', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text('Ya, Batalkan'),
            ),
          ],
        );
      },
    );

    if (konfirmasi != true || !mounted) return;

    final user = supabase.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login terlebih dahulu.')),
      );
      return;
    }

    setState(() {
      _pesananSedangDibatalkan.add(orderId);
    });

    try {
      final response = await supabase
          .from('orders')
          .update({'status': 'cancelled'})
          .eq('id', orderId)
          .eq('buyer_id', user.id)
          .eq('status', 'pending')
          .select('id');

      if (!mounted) return;

      if (response.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pesanan gagal dibatalkan. Status mungkin sudah berubah.',
            ),
            backgroundColor: Colors.red,
          ),
        );

        await _muatPesanan();
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pesanan berhasil dibatalkan.'),
          backgroundColor: Colors.green,
        ),
      );

      await _muatPesanan();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membatalkan pesanan: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _pesananSedangDibatalkan.remove(orderId);
        });
      }
    }
  }

  // ============================================================
  // KONFIRMASI PESANAN DITERIMA DAN PEMBAYARAN COD
  // ============================================================

  Future<void> _konfirmasiPesananDiterima(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString() ?? '';
    final status = order['status']?.toString().toLowerCase() ?? '';

    if (orderId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID pesanan tidak ditemukan.')),
      );
      return;
    }

    if (status != 'shipped') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pesanan belum dikirim oleh penjual.')),
      );
      return;
    }

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Konfirmasi Pesanan Diterima?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: const Text(
            'Pastikan barang sudah kamu terima dan pembayaran COD '
            'sudah diserahkan kepada penjual. Setelah dikonfirmasi, '
            'pesanan akan dinyatakan selesai.',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Belum', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text('Ya, Barang Diterima'),
            ),
          ],
        );
      },
    );

    if (konfirmasi != true || !mounted) return;

    setState(() {
      _pesananSedangDikonfirmasi.add(orderId);
    });

    try {
      // Memanggil fungsi PostgreSQL melalui Supabase RPC.
      await supabase.rpc(
        'konfirmasi_pesanan_diterima',
        params: {'p_order_id': orderId},
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pesanan berhasil diselesaikan. Pembayaran COD dikonfirmasi.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      await _muatPesanan();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengonfirmasi pesanan: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _pesananSedangDikonfirmasi.remove(orderId);
        });
      }
    }
  }

  // ============================================================
  // FORMAT RUPIAH DAN TANGGAL
  // ============================================================

  String _rupiah(dynamic value) {
    final nominal = value is num
        ? value
        : num.tryParse(value?.toString() ?? '') ?? 0;

    final angka = nominal.toInt().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < angka.length; i++) {
      buffer.write(angka[i]);

      final sisa = angka.length - i - 1;

      if (sisa > 0 && sisa % 3 == 0) {
        buffer.write('.');
      }
    }

    return 'Rp$buffer';
  }

  String _tanggal(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return value.toString();

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // STATUS PESANAN
  // ============================================================

  String _status(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return 'Menunggu Konfirmasi';
      case 'confirmed':
        return 'Dikonfirmasi';
      case 'processing':
        return 'Sedang Diproses';
      case 'shipped':
        return 'Dalam Pengiriman';
      case 'completed':
        return 'Pesanan Selesai';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return value;
    }
  }

  Color _warnaStatus(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.deepOrange;
      case 'shipped':
        return Colors.indigo;
      case 'completed':
        return primaryColor;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _ikonStatus(String value) {
    switch (value.toLowerCase()) {
      case 'pending':
        return Icons.hourglass_empty;
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'processing':
        return Icons.inventory_2_outlined;
      case 'shipped':
        return Icons.local_shipping_outlined;
      case 'completed':
        return Icons.check_circle;
      case 'cancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.info_outline;
    }
  }

  Widget _badgeStatus(String status) {
    final warna = _warnaStatus(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_ikonStatus(status), size: 14, color: warna),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              _status(status),
              style: TextStyle(
                color: warna,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // GAMBAR PRODUK
  // ============================================================

  Widget _gambarProduk(dynamic image) {
    final url = image?.toString() ?? '';

    if (url.isEmpty) {
      return Container(
        width: 72,
        height: 72,
        color: Colors.grey.shade100,
        child: const Icon(
          Icons.shopping_bag_outlined,
          size: 32,
          color: Colors.grey,
        ),
      );
    }

    return Image.network(
      url,
      width: 72,
      height: 72,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: 72,
          height: 72,
          color: Colors.grey.shade100,
          child: const Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
          ),
        );
      },
    );
  }

  // ============================================================
  // BUKTI PENGIRIMAN
  // ============================================================

  Future<String?> _ambilUrlBukti(String? path) async {
    if (path == null || path.isEmpty) {
      return null;
    }

    try {
      String filePath = path;

      if (path.startsWith('http')) {
        final uri = Uri.tryParse(path);

        if (uri != null) {
          const marker = '/order-proofs/';
          final index = uri.path.indexOf(marker);

          if (index != -1) {
            filePath = uri.path.substring(index + marker.length);
          }
        }
      }

      filePath = Uri.decodeComponent(filePath);

      final signedUrl = await supabase.storage
          .from('order-proofs')
          .createSignedUrl(filePath, 3600);

      return signedUrl;
    } catch (e) {
      debugPrint('Gagal mengambil bukti pengiriman: $e');
      return null;
    }
  }

  Future<String?> _urlBukti(String path) {
    return _buktiFutures.putIfAbsent(path, () => _ambilUrlBukti(path));
  }

  Widget _tampilkanBuktiPengiriman(Map<String, dynamic> order) {
    final proofPath = order['proof_url']?.toString() ?? '';
    final catatan = order['shipping_note']?.toString() ?? '';

    if (proofPath.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F7F3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primaryColor.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                color: primaryColor,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bukti Pengiriman dari Penjual',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          FutureBuilder<String?>(
            future: _urlBukti(proofPath),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Container(
                  height: 150,
                  width: double.infinity,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const CircularProgressIndicator(color: primaryColor),
                );
              }

              if (!snapshot.hasData || snapshot.data == null) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Foto bukti pengiriman belum dapat ditampilkan. '
                    'Silakan coba muat ulang.',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                );
              }

              return GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (dialogContext) {
                      return Dialog(
                        backgroundColor: Colors.black,
                        insetPadding: const EdgeInsets.all(12),
                        child: Stack(
                          children: [
                            InteractiveViewer(
                              child: Image.network(
                                snapshot.data!,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Text(
                                      'Foto tidak dapat dimuat.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Positioned(
                              right: 4,
                              top: 4,
                              child: IconButton(
                                onPressed: () {
                                  Navigator.pop(dialogContext);
                                },
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    snapshot.data!,
                    width: double.infinity,
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 150,
                        alignment: Alignment.center,
                        color: Colors.white,
                        child: const Text(
                          'Foto gagal dimuat.',
                          style: TextStyle(color: Colors.red),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 8),

          const Text(
            'Ketuk foto untuk melihat lebih jelas.',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),

          if (catatan.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Catatan penjual:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(catatan, style: const TextStyle(fontSize: 12)),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // REVIEW PRODUK
  // ============================================================

  Future<void> _bukaReview(
    Map<String, dynamic> order,
    Map<String, dynamic> item,
  ) async {
    final orderId = order['id']?.toString() ?? '';
    final productId = item['product_id']?.toString() ?? '';

    final sellerId = (item['seller_id'] ?? order['seller_id'] ?? '').toString();

    if (orderId.isEmpty || productId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID pesanan atau produk tidak tersedia.')),
      );
      return;
    }

    if (sellerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Informasi penjual tidak tersedia. '
            'Silakan periksa data produk pesanan.',
          ),
        ),
      );
      return;
    }

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewProdukScreen(
          orderItemId: orderId,
          productId: productId,
          productName: (item['name'] ?? item['nama_produk'] ?? 'Produk')
              .toString(),
          sellerId: sellerId,
        ),
      ),
    );

    if (result == true && mounted) {
      await _muatPesanan();
    }
  }

  // ============================================================
  // DATA ITEM DAN FILTER PESANAN
  // ============================================================

  List<Map<String, dynamic>> _ambilItems(Map<String, dynamic> order) {
    final rawItems = order['items'];

    if (rawItems is! List) {
      return [];
    }

    return rawItems
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<Map<String, dynamic>> get _pesananTerfilter {
    if (_filterStatus == 'Semua') {
      return _pesanan;
    }

    return _pesanan.where((order) {
      final status = order['status']?.toString().toLowerCase() ?? '';

      switch (_filterStatus) {
        case 'Menunggu':
          return status == 'pending';

        case 'Diproses':
          return ['confirmed', 'processing', 'shipped'].contains(status);

        case 'Selesai':
          return status == 'completed';

        case 'Dibatalkan':
          return status == 'cancelled';

        default:
          return true;
      }
    }).toList();
  }

  int _jumlahStatus(List<String> statuses) {
    return _pesanan.where((order) {
      final status = order['status']?.toString().toLowerCase() ?? '';
      return statuses.contains(status);
    }).length;
  }

  // ============================================================
  // RINGKASAN PESANAN
  // ============================================================

  Widget _ringkasanPesanan() {
    final selesai = _jumlahStatus(['completed']);

    final diproses = _jumlahStatus(['confirmed', 'processing', 'shipped']);

    return Row(
      children: [
        Expanded(
          child: _kartuRingkasan(
            'Total Pesanan',
            _pesanan.length.toString(),
            Icons.receipt_long_outlined,
            primaryColor,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _kartuRingkasan(
            'Diproses',
            diproses.toString(),
            Icons.inventory_2_outlined,
            Colors.orange,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _kartuRingkasan(
            'Selesai',
            selesai.toString(),
            Icons.check_circle_outline,
            Colors.blue,
          ),
        ),
      ],
    );
  }

  Widget _kartuRingkasan(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER PESANAN
  // ============================================================

  Widget _filterPesanan() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.map((filter) {
          final selected = _filterStatus == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: selected,
              selectedColor: primaryColor,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              side: BorderSide(
                color: selected ? primaryColor : Colors.grey.shade300,
              ),
              onSelected: (_) {
                setState(() {
                  _filterStatus = filter;
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  // ============================================================
  // KARTU PESANAN
  // ============================================================

  Widget _kartuPesanan(Map<String, dynamic> order) {
    final items = _ambilItems(order);

    final status = order['status']?.toString() ?? 'pending';

    final isCompleted = status.toLowerCase() == 'completed';
    final isPending = status.toLowerCase() == 'pending';
    final isShipped = status.toLowerCase() == 'shipped';

    final orderId = order['id']?.toString() ?? '';

    final isCancelling = _pesananSedangDibatalkan.contains(orderId);

    final isConfirming = _pesananSedangDikonfirmasi.contains(orderId);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header pesanan.
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4EF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Detail Pesanan',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                Flexible(child: _badgeStatus(status)),
              ],
            ),

            const SizedBox(height: 12),

            Text(
              'ID Pesanan: $orderId',
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),

            const SizedBox(height: 4),

            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: Colors.grey,
                ),
                const SizedBox(width: 6),
                Text(
                  _tanggal(order['created_at']),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),

            const Divider(height: 24),

            const Text(
              'Produk yang Dibeli',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),

            const SizedBox(height: 12),

            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Detail produk belum tersedia.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...items.map((item) {
                final quantity = item['quantity'] ?? 1;

                final price = item['unit_price'] ?? item['harga'] ?? 0;

                final name = (item['name'] ?? item['nama_produk'] ?? 'Produk')
                    .toString();

                final variant = (item['variant'] ?? item['varian'] ?? 'Default')
                    .toString();

                final productId =
                    (item['product_id'] ?? item['id_produk'] ?? '').toString();

                final image =
                    (item['image'] ??
                    item['foto_url'] ??
                    item['image_url'] ??
                    '');

                final hasReviewed = _reviewedItems.contains(
                  _reviewKey(orderId, productId),
                );

                final subtotal =
                    (num.tryParse(price.toString()) ?? 0) *
                    (num.tryParse(quantity.toString()) ?? 1);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: _gambarProduk(image),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Varian: $variant',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${_rupiah(price)} × $quantity',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _rupiah(subtotal),
                                  style: const TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Rating hanya tersedia setelah pesanan selesai.
                      if (isCompleted && productId.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: hasReviewed
                              ? OutlinedButton.icon(
                                  onPressed: null,
                                  icon: const Icon(
                                    Icons.check_circle,
                                    size: 18,
                                  ),
                                  label: const Text('Sudah diberi ulasan'),
                                )
                              : OutlinedButton.icon(
                                  onPressed: () {
                                    _bukaReview(order, item);
                                  },
                                  icon: const Icon(
                                    Icons.star_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Beri Rating & Ulasan'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: primaryColor,
                                    side: const BorderSide(color: primaryColor),
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                );
              }),

            const Divider(height: 12),

            // Alamat pembeli.
            const Row(
              children: [
                Icon(Icons.location_on_outlined, size: 18, color: primaryColor),
                SizedBox(width: 6),
                Text(
                  'Alamat Pengiriman',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ],
            ),

            const SizedBox(height: 6),

            Text(
              order['delivery_address']?.toString() ?? '-',
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),

            // Bukti pengiriman dan catatan penjual.
            _tampilkanBuktiPengiriman(order),

            const Divider(height: 24),

            // Total pembayaran.
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total Pembayaran',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _rupiah(order['total_amount']),
                  style: const TextStyle(
                    color: primaryColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),

            // Tombol konfirmasi pesanan diterima.
            if (isShipped) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isConfirming
                      ? null
                      : () => _konfirmasiPesananDiterima(order),
                  icon: isConfirming
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    isConfirming ? 'Mengonfirmasi...' : 'Pesanan Diterima',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],

            // Tombol batalkan pesanan.
            if (isPending) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: isCancelling
                      ? null
                      : () => _batalkanPesanan(order),
                  icon: isCancelling
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red,
                          ),
                        )
                      : const Icon(Icons.cancel_outlined),
                  label: Text(
                    isCancelling ? 'Membatalkan...' : 'Batalkan Pesanan',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TAMPILAN KOSONG
  // ============================================================

  Widget _pesananKosong() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 100),
        Icon(
          Icons.shopping_bag_outlined,
          size: 76,
          color: Colors.grey.shade400,
        ),
        const SizedBox(height: 18),
        const Center(
          child: Text(
            'Belum Ada Pesanan',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 35),
          child: Text(
            'Pesanan yang kamu buat akan muncul di halaman ini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _hasilFilterKosong() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 50),
      child: Column(
        children: [
          Icon(Icons.search_off_outlined, size: 55, color: Colors.grey),
          SizedBox(height: 12),
          Text(
            'Tidak ada pesanan pada kategori ini.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TAMPILAN ERROR
  // ============================================================

  Widget _tampilanError() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 100),
        const Icon(Icons.error_outline, size: 48, color: Colors.red),
        const SizedBox(height: 12),
        const Center(
          child: Text(
            'Pesanan gagal dimuat.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _error ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey, fontSize: 12),
        ),
        const SizedBox(height: 16),
        Center(
          child: ElevatedButton.icon(
            onPressed: _muatPesanan,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
            ),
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
    final pesananTerfilter = _pesananTerfilter;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Pesanan Saya',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _muatPesanan,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : _error != null
          ? RefreshIndicator(onRefresh: _muatPesanan, child: _tampilanError())
          : _pesanan.isEmpty
          ? RefreshIndicator(onRefresh: _muatPesanan, child: _pesananKosong())
          : RefreshIndicator(
              onRefresh: _muatPesanan,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  _ringkasanPesanan(),

                  const SizedBox(height: 22),

                  const Text(
                    'Riwayat Pesanan',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),

                  const SizedBox(height: 12),

                  _filterPesanan(),

                  const SizedBox(height: 14),

                  Text(
                    '${pesananTerfilter.length} pesanan ditemukan',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),

                  const SizedBox(height: 12),

                  if (pesananTerfilter.isEmpty)
                    _hasilFilterKosong()
                  else
                    ...pesananTerfilter.map(_kartuPesanan),
                ],
              ),
            ),
    );
  }
}
