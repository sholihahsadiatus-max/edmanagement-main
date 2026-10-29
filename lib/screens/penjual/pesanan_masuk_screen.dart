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

  final supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> _pesananFuture;

  @override
  void initState() {
    super.initState();
    _pesananFuture = _ambilPesanan();
  }

  // =====================================================
  // MENGAMBIL PESANAN MILIK PENJUAL YANG LOGIN
  // =====================================================
  Future<List<Map<String, dynamic>>> _ambilPesanan() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final response = await supabase
        .from('orders')
        .select('*')
        .eq('seller_id', user.id)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // =====================================================
  // MEMUAT ULANG DATA PESANAN
  // =====================================================
  Future<void> _muatUlang() async {
    setState(() {
      _pesananFuture = _ambilPesanan();
    });

    try {
      await _pesananFuture;
    } catch (_) {
      // Pesan error ditampilkan oleh FutureBuilder.
    }
  }

  // =====================================================
  // MENGAMBIL NILAI DARI DATA PESANAN
  // =====================================================
  dynamic _nilai(Map<String, dynamic> data, List<String> namaKolom) {
    for (final kolom in namaKolom) {
      if (data[kolom] != null) {
        return data[kolom];
      }
    }

    return null;
  }

  String _teks(
    Map<String, dynamic> data,
    List<String> namaKolom, {
    String defaultValue = '-',
  }) {
    final value = _nilai(data, namaKolom);

    if (value == null || value.toString().trim().isEmpty) {
      return defaultValue;
    }

    return value.toString();
  }

  int _angka(dynamic value) {
    if (value is num) {
      return value.toInt();
    }

    final teks = value?.toString().trim() ?? '';

    return int.tryParse(teks) ?? double.tryParse(teks)?.toInt() ?? 0;
  }

  // =====================================================
  // FORMAT RUPIAH
  // =====================================================
  String _rupiah(dynamic value) {
    final angka = _angka(value).toString();

    final hasil = angka.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $hasil';
  }

  // =====================================================
  // FORMAT TANGGAL PESANAN
  // =====================================================
  String _formatTanggal(dynamic value) {
    if (value == null) {
      return '-';
    }

    final tanggal = DateTime.tryParse(value.toString());

    if (tanggal == null) {
      return '-';
    }

    final date = tanggal.toLocal();

    String duaDigit(int nilai) {
      return nilai.toString().padLeft(2, '0');
    }

    return '${duaDigit(date.day)}/'
        '${duaDigit(date.month)}/'
        '${date.year} '
        '${duaDigit(date.hour)}:'
        '${duaDigit(date.minute)}';
  }

  // =====================================================
  // MEMBACA DAFTAR PRODUK DARI JSON PESANAN
  // =====================================================
  List<Map<String, dynamic>> _daftarProduk(Map<String, dynamic> pesanan) {
    dynamic raw = _nilai(pesanan, ['items', 'order_items', 'produk']);

    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return [];
      }
    }

    if (raw is! List) {
      return [];
    }

    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // =====================================================
  // NAMA STATUS UNTUK DITAMPILKAN
  // =====================================================
  String _labelStatus(String status) {
    switch (status.toLowerCase().trim()) {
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
        return status.isEmpty ? 'Belum diketahui' : status;
    }
  }

  // =====================================================
  // WARNA STATUS
  // =====================================================
  Color _warnaStatus(String status) {
    switch (status.toLowerCase().trim()) {
      case 'pending':
        return Colors.orange.shade800;

      case 'confirmed':
        return Colors.blue.shade700;

      case 'processing':
        return Colors.indigo.shade600;

      case 'completed':
        return hijau;

      case 'cancelled':
        return Colors.red.shade700;

      default:
        return Colors.grey;
    }
  }

  // =====================================================
  // MENGUBAH STATUS PESANAN MELALUI SUPABASE RPC
  // =====================================================
  Future<void> _ubahStatusPesanan(String orderId, String statusBaru) async {
    try {
      await supabase.rpc(
        'ubah_status_pesanan_penjual',
        params: {'p_order_id': orderId, 'p_status': statusBaru},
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
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah status pesanan: $error'),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  // =====================================================
  // TOMBOL AKSI SESUAI STATUS PESANAN
  // =====================================================
  Widget _aksiPesanan(String orderId, String status) {
    final statusSekarang = status.toLowerCase().trim();

    if (statusSekarang == 'pending') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            _ubahStatusPesanan(orderId, 'confirmed');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: hijau,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Terima Pesanan'),
        ),
      );
    }

    if (statusSekarang == 'confirmed') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            _ubahStatusPesanan(orderId, 'processing');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: hijau,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Mulai Proses'),
        ),
      );
    }

    if (statusSekarang == 'processing') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            _ubahStatusPesanan(orderId, 'completed');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: hijau,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: const Icon(Icons.check_circle),
          label: const Text('Selesaikan Pesanan'),
        ),
      );
    }

    if (statusSekarang == 'completed') {
      return const Row(
        children: [
          Icon(Icons.check_circle, color: hijau),
          SizedBox(width: 8),
          Text(
            'Pesanan telah selesai',
            style: TextStyle(color: hijau, fontWeight: FontWeight.w500),
          ),
        ],
      );
    }

    if (statusSekarang == 'cancelled') {
      return const Row(
        children: [
          Icon(Icons.cancel_outlined, color: Colors.red),
          SizedBox(width: 8),
          Text(
            'Pesanan dibatalkan',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.w500),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  // =====================================================
  // TAMPILAN UTAMA PESANAN MASUK
  // =====================================================
  @override
  Widget build(BuildContext context) {
    return Container(
      color: latar,
      child: RefreshIndicator(
        color: hijau,
        onRefresh: _muatUlang,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _pesananFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator(color: hijau)),
                ],
              );
            }

            if (snapshot.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 100),
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text(
                    'Pesanan gagal dimuat.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: ElevatedButton(
                      onPressed: _muatUlang,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hijau,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Coba Lagi'),
                    ),
                  ),
                ],
              );
            }

            final pesanan = snapshot.data ?? [];

            if (pesanan.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 110),
                  Icon(
                    Icons.shopping_bag_outlined,
                    size: 64,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Belum Ada Pesanan',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Pesanan pembeli untuk produk toko Anda '
                    'akan ditampilkan di halaman ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Tarik layar ke bawah untuk memuat ulang.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              );
            }

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Pesanan Masuk',
                        style: TextStyle(
                          color: hijau,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Muat ulang pesanan',
                      onPressed: _muatUlang,
                      icon: const Icon(Icons.refresh, color: hijau),
                    ),
                  ],
                ),

                Text(
                  '${pesanan.length} pesanan ditemukan',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),

                const SizedBox(height: 16),

                ...pesanan.map(_kartuPesanan),
              ],
            );
          },
        ),
      ),
    );
  }

  // =====================================================
  // KARTU PESANAN DAN RINCIAN PEMBELI
  // =====================================================
  Widget _kartuPesanan(Map<String, dynamic> pesanan) {
    final namaPembeli = _teks(pesanan, [
      'buyer_name',
      'nama_pembeli',
      'nama',
      'p_nama',
    ], defaultValue: 'Pembeli');

    final telepon = _teks(pesanan, [
      'buyer_phone',
      'telepon',
      'no_handphone',
      'nomor_telepon',
      'p_telepon',
    ]);

    final alamat = _teks(pesanan, [
      'delivery_address',
      'alamat',
      'alamat_pengiriman',
      'p_alamat',
    ]);

    final status = _teks(pesanan, ['status'], defaultValue: 'pending');

    final total = _nilai(pesanan, ['total_amount', 'total_harga', 'total']);

    final id = _teks(pesanan, ['id']);

    final produk = _daftarProduk(pesanan);

    final labelStatus = _labelStatus(status);
    final warnaStatus = _warnaStatus(status);

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7ECE8)),
      ),
      child: ExpansionTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE0F2E9),
          child: Icon(Icons.shopping_bag_outlined, color: hijau),
        ),

        title: Text(
          namaPembeli,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pesanan: '
                '${id.length > 8 ? id.substring(0, 8) : id}',
                style: const TextStyle(fontSize: 11),
              ),

              const SizedBox(height: 5),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: warnaStatus.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  labelStatus,
                  style: TextStyle(
                    color: warnaStatus,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              if (total != null) ...[
                const SizedBox(height: 5),
                Text(
                  _rupiah(total),
                  style: const TextStyle(
                    color: hijau,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),

        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),

        children: [
          const Divider(),

          _barisDetail('Nomor Telepon', telepon),

          _barisDetail('Alamat Pembeli', alamat),

          _barisDetail(
            'Waktu Pesanan',
            _formatTanggal(_nilai(pesanan, ['created_at'])),
          ),

          const SizedBox(height: 12),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Produk yang Dibeli',
              style: TextStyle(
                fontSize: 14,
                color: hijau,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 8),

          if (produk.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Rincian produk belum tersedia dalam data pesanan.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            )
          else
            ...produk.map(_kartuRincianProduk),

          const SizedBox(height: 16),

          // Tombol menyesuaikan status saat ini.
          _aksiPesanan(id, status),
        ],
      ),
    );
  }

  // =====================================================
  // RINCIAN SETIAP PRODUK DALAM PESANAN
  // =====================================================
  Widget _kartuRincianProduk(Map<String, dynamic> item) {
    final namaProduk = _teks(item, [
      'name',
      'product_name',
      'nama_produk',
      'nama',
    ], defaultValue: 'Produk');

    final varian = _teks(item, ['variant', 'varian'], defaultValue: 'Default');

    final jumlah = _angka(_nilai(item, ['quantity', 'qty', 'jumlah']));

    final harga = _nilai(item, ['unit_price', 'price', 'harga']);

    final subtotal = _nilai(item, ['subtotal', 'lineTotal']);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(namaProduk, style: const TextStyle(fontWeight: FontWeight.w500)),

          const SizedBox(height: 4),

          Text('Varian: $varian', style: const TextStyle(fontSize: 12)),

          Text('Jumlah: $jumlah unit', style: const TextStyle(fontSize: 12)),

          if (harga != null)
            Text(
              'Harga satuan: ${_rupiah(harga)}',
              style: const TextStyle(fontSize: 12),
            ),

          if (subtotal != null) ...[
            const SizedBox(height: 4),
            Text(
              'Subtotal: ${_rupiah(subtotal)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: hijau,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================================
  // BARIS INFORMASI PEMBELI
  // =====================================================
  Widget _barisDetail(String judul, String isi) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              judul,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),

          const Text(': '),

          Expanded(child: Text(isi, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }
}
