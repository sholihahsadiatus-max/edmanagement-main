import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PesananMasukScreen extends StatefulWidget {
  const PesananMasukScreen({super.key});

  @override
  State<PesananMasukScreen> createState() => _PesananMasukScreenState();
}

class _PesananMasukScreenState extends State<PesananMasukScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  final SupabaseClient supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> _futurePesanan;

  final Set<String> _pesananDiproses = {};

  @override
  void initState() {
    super.initState();
    _futurePesanan = _ambilPesanan();
  }

  Future<List<Map<String, dynamic>>> _ambilPesanan() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login sebagai penjual.');
    }

    final response = await supabase
        .from('orders')
        .select('*')
        .eq('seller_id', user.id)
        .order('created_at', ascending: false);

    return (response as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> _muatUlang() async {
    final futureBaru = _ambilPesanan();

    setState(() {
      _futurePesanan = futureBaru;
    });

    await futureBaru;
  }

  String _teks(dynamic value, [String fallback = '-']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }

    return value.toString();
  }

  int _angka(dynamic value) {
    if (value is num) return value.toInt();

    return int.tryParse(value.toString()) ?? 0;
  }

  String _rupiah(dynamic value) {
    final angka = _angka(value);
    final hasil = angka.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );

    return 'Rp$hasil';
  }

  String _tanggal(dynamic value) {
    if (value == null) return '-';

    final tanggal = DateTime.tryParse(value.toString());

    if (tanggal == null) return '-';

    final lokal = tanggal.toLocal();

    String dua(int angka) => angka.toString().padLeft(2, '0');

    return '${dua(lokal.day)}/${dua(lokal.month)}/${lokal.year} '
        '${dua(lokal.hour)}:${dua(lokal.minute)}';
  }

  List<Map<String, dynamic>> _daftarProduk(dynamic raw) {
    if (raw == null) return [];

    try {
      dynamic data = raw;

      if (raw is String) {
        data = jsonDecode(raw);
      }

      if (data is List) {
        return data
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (error) {
      debugPrint('Gagal membaca detail pesanan: $error');
    }

    return [];
  }

  String _namaProduk(Map<String, dynamic> item) {
    return _teks(
      item['name'] ?? item['product_name'] ?? item['nama_produk'],
      'Produk',
    );
  }

  int _jumlahProduk(Map<String, dynamic> item) {
    return _angka(item['quantity'] ?? item['qty'] ?? 1);
  }

  int _hargaProduk(Map<String, dynamic> item) {
    return _angka(item['unit_price'] ?? item['harga'] ?? 0);
  }

  String _status(Map<String, dynamic> pesanan) {
    return _teks(pesanan['status'], 'pending').toLowerCase();
  }

  String _labelStatus(String status) {
    switch (status) {
      case 'pending':
        return 'Pesanan Baru';
      case 'confirmed':
        return 'Pesanan Diterima';
      case 'processing':
        return 'Sedang Diproses';
      case 'completed':
        return 'Selesai';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  Color _warnaStatus(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'processing':
        return Colors.deepPurple;
      case 'completed':
        return hijau;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // Tab pertama menampilkan pesanan yang belum selesai.
  // Pesanan batal tetap terlihat agar tidak hilang dari riwayat.
  bool _pesananMasuk(Map<String, dynamic> pesanan) {
    return _status(pesanan) != 'completed';
  }

  // Tab kedua hanya menampilkan pesanan yang sudah selesai.
  bool _pesananSelesai(Map<String, dynamic> pesanan) {
    return _status(pesanan) == 'completed';
  }

  Future<void> _ubahStatusPesanan(
    Map<String, dynamic> pesanan,
    String statusBaru,
  ) async {
    final id = _teks(pesanan['id'], '');

    if (id.isEmpty || _pesananDiproses.contains(id)) return;

    setState(() {
      _pesananDiproses.add(id);
    });

    try {
      await supabase.rpc(
        'ubah_status_pesanan_penjual',
        params: {'p_order_id': id, 'p_status': statusBaru},
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status pesanan berhasil diubah menjadi '
            '${_labelStatus(statusBaru)}.',
          ),
        ),
      );

      await _muatUlang();
    } on PostgrestException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengubah status: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Terjadi kesalahan: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _pesananDiproses.remove(id);
        });
      }
    }
  }

  Widget _tombolTindakan(Map<String, dynamic> pesanan) {
    final status = _status(pesanan);
    final id = _teks(pesanan['id'], '');
    final loading = _pesananDiproses.contains(id);

    String? label;
    String? statusBaru;
    IconData ikon = Icons.check_circle_outline;

    switch (status) {
      case 'pending':
        label = 'Terima Pesanan';
        statusBaru = 'confirmed';
        ikon = Icons.check_circle_outline;
        break;
      case 'confirmed':
        label = 'Mulai Proses';
        statusBaru = 'processing';
        ikon = Icons.inventory_2_outlined;
        break;
      case 'processing':
        label = 'Selesaikan Pesanan';
        statusBaru = 'completed';
        ikon = Icons.done_all;
        break;
      default:
        return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: loading
            ? null
            : () => _ubahStatusPesanan(pesanan, statusBaru!),
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(ikon),
        label: Text(loading ? 'Memproses...' : label),
        style: ElevatedButton.styleFrom(
          backgroundColor: hijau,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  Widget _kartuPesanan(
    Map<String, dynamic> pesanan, {
    required bool tampilkanTindakan,
  }) {
    final status = _status(pesanan);
    final warna = _warnaStatus(status);
    final produk = _daftarProduk(pesanan['items']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: CircleAvatar(
          backgroundColor: hijau.withValues(alpha: 0.10),
          child: const Icon(Icons.receipt_long, color: hijau),
        ),
        title: Text(
          _teks(pesanan['buyer_name'], 'Pembeli'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _tanggal(pesanan['created_at']),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 5),
              Text(
                _rupiah(pesanan['total_amount']),
                style: const TextStyle(
                  color: hijau,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _labelStatus(status),
                style: TextStyle(
                  color: warna,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down, size: 19),
          ],
        ),
        children: [
          const Divider(),

          _barisDetail('ID pesanan', _teks(pesanan['id'])),
          _barisDetail('Nama pembeli', _teks(pesanan['buyer_name'])),
          _barisDetail('Telepon', _teks(pesanan['buyer_phone'])),
          _barisDetail('Alamat', _teks(pesanan['delivery_address'])),

          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Rincian Produk',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),

          if (produk.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Rincian produk tidak tersedia.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ...produk.map((item) {
              final nama = _namaProduk(item);
              final jumlah = _jumlahProduk(item);
              final harga = _hargaProduk(item);
              final varian = _teks(item['variant'], 'Default');

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: latar,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Varian: $varian',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_rupiah(harga)} × $jumlah = '
                      '${_rupiah(harga * jumlah)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              );
            }),

          const Divider(height: 24),

          _barisDetail(
            'Total pembayaran',
            _rupiah(pesanan['total_amount']),
            tebal: true,
          ),

          if (tampilkanTindakan) ...[
            const SizedBox(height: 14),
            _tombolTindakan(pesanan),
          ] else ...[
            const SizedBox(height: 8),
            const Row(
              children: [
                Icon(Icons.check_circle, color: hijau, size: 18),
                SizedBox(width: 8),
                Text(
                  'Pesanan telah selesai',
                  style: TextStyle(color: hijau, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _barisDetail(String label, String nilai, {bool tebal = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ),
          const Text(': '),
          Expanded(
            child: Text(
              nilai,
              style: TextStyle(
                fontSize: 12,
                fontWeight: tebal ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _daftarPesanan(
    List<Map<String, dynamic>> semuaPesanan, {
    required bool selesai,
  }) {
    final daftar = semuaPesanan
        .where(selesai ? _pesananSelesai : _pesananMasuk)
        .toList();

    if (daftar.isEmpty) {
      return RefreshIndicator(
        onRefresh: _muatUlang,
        color: hijau,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 150),
            Icon(
              selesai ? Icons.task_alt : Icons.inbox_outlined,
              color: Colors.grey.shade400,
              size: 55,
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                selesai
                    ? 'Belum ada pesanan selesai'
                    : 'Belum ada pesanan masuk',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Tarik layar ke bawah untuk memperbarui.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _muatUlang,
      color: hijau,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: daftar.length,
        itemBuilder: (context, index) {
          return _kartuPesanan(daftar[index], tampilkanTindakan: !selesai);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: latar,
        appBar: AppBar(
          backgroundColor: hijau,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'Pesanan Penjual',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.receipt_long), text: 'Pesanan Masuk'),
              Tab(
                icon: Icon(Icons.check_circle_outline),
                text: 'Pesanan Selesai',
              ),
            ],
          ),
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _futurePesanan,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: hijau),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 42,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Gagal mengambil data pesanan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text('${snapshot.error}', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _futurePesanan = _ambilPesanan();
                          });
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final semuaPesanan = snapshot.data ?? [];

            return TabBarView(
              children: [
                _daftarPesanan(semuaPesanan, selesai: false),
                _daftarPesanan(semuaPesanan, selesai: true),
              ],
            );
          },
        ),
      ),
    );
  }
}
