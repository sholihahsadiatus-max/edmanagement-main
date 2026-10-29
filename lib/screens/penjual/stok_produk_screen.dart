import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StokProdukScreen extends StatefulWidget {
  const StokProdukScreen({super.key});

  @override
  State<StokProdukScreen> createState() => _StokProdukScreenState();
}

class _StokProdukScreenState extends State<StokProdukScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  late Future<List<Map<String, dynamic>>> _produkFuture;

  @override
  void initState() {
    super.initState();
    _produkFuture = _ambilProduk();
  }

  // =====================================================
  // MENGAMBIL PRODUK MILIK PENJUAL YANG LOGIN
  // =====================================================
  Future<List<Map<String, dynamic>>> _ambilProduk() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final response = await supabase
        .from('products')
        .select('*')
        .eq('seller_id', user.id);

    return List<Map<String, dynamic>>.from(response);
  }

  // =====================================================
  // MEMUAT ULANG DATA
  // =====================================================
  Future<void> _muatUlang() async {
    setState(() {
      _produkFuture = _ambilProduk();
    });

    try {
      await _produkFuture;
    } catch (_) {
      // Error ditampilkan pada FutureBuilder.
    }
  }

  // =====================================================
  // MENGAMBIL NAMA PRODUK
  // =====================================================
  String _namaProduk(Map<String, dynamic> produk) {
    return (produk['nama_produk'] ??
            produk['nama'] ??
            produk['name'] ??
            produk['judul'] ??
            'Produk tanpa nama')
        .toString();
  }

  // =====================================================
  // MENGAMBIL JUMLAH STOK
  // =====================================================
  int _jumlahStok(Map<String, dynamic> produk) {
    final dynamic nilai = produk['stok'];

    if (nilai is num) {
      return nilai.toInt();
    }

    return int.tryParse(nilai?.toString() ?? '') ?? 0;
  }

  // =====================================================
  // MENGAMBIL GAMBAR PRODUK
  // =====================================================
  String _gambarProduk(Map<String, dynamic> produk) {
    return (produk['foto_url'] ??
            produk['foto_produk'] ??
            produk['gambar_produk'] ??
            produk['gambar'] ??
            produk['image'] ??
            '')
        .toString()
        .trim();
  }

  // =====================================================
  // FORMAT RUPIAH
  // =====================================================
  String _formatRupiah(dynamic nilai) {
    final int harga = nilai is num
        ? nilai.toInt()
        : int.tryParse(nilai?.toString() ?? '') ?? 0;

    final angka = harga.toString();

    final hasil = angka.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $hasil';
  }

  // =====================================================
  // STATUS STOK
  // =====================================================
  String _statusStok(int stok) {
    if (stok <= 0) {
      return 'Stok Habis';
    } else if (stok <= 5) {
      return 'Stok Menipis';
    }

    return 'Stok Tersedia';
  }

  Color _warnaStatus(int stok) {
    if (stok <= 0) {
      return Colors.red;
    } else if (stok <= 5) {
      return Colors.orange.shade800;
    }

    return hijau;
  }

  // =====================================================
  // TAMPILAN HALAMAN PERSEDIAAN STOK
  // =====================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latar,
      appBar: AppBar(
        backgroundColor: hijau,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Persediaan Stok',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _muatUlang,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _produkFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: hijau));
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
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Data stok gagal dimuat.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _muatUlang,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hijau,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final produk = snapshot.data ?? [];

          int totalStok = 0;

          for (final item in produk) {
            totalStok += _jumlahStok(item);
          }

          return RefreshIndicator(
            color: hijau,
            onRefresh: _muatUlang,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // RINGKASAN STOK
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: hijau,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            color: Colors.white,
                            size: 28,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Total Seluruh Stok',
                            style: TextStyle(color: Colors.white, fontSize: 15),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '$totalStok unit',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${produk.length} jenis produk',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Stok Setiap Produk',
                  style: TextStyle(
                    color: hijau,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 12),

                if (produk.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 45),
                    child: Column(
                      children: [
                        Icon(
                          Icons.inventory_outlined,
                          size: 58,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Belum Ada Produk',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Produk yang Anda tambahkan akan muncul di sini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                else
                  ...produk.map(_kartuProduk),
              ],
            ),
          );
        },
      ),
    );
  }

  // =====================================================
  // KARTU PRODUK DAN STATUS STOK
  // =====================================================
  Widget _kartuProduk(Map<String, dynamic> produk) {
    final nama = _namaProduk(produk);
    final stok = _jumlahStok(produk);
    final gambar = _gambarProduk(produk);
    final harga = produk['harga'];

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7ECE8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // GAMBAR PRODUK
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 70,
                height: 70,
                child:
                    gambar.startsWith('https://') ||
                        gambar.startsWith('http://')
                    ? Image.network(
                        gambar,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return _placeholderGambar();
                        },
                      )
                    : _placeholderGambar(),
              ),
            ),

            const SizedBox(width: 12),

            // INFORMASI PRODUK
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nama,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  if (harga != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _formatRupiah(harga),
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _warnaStatus(stok).withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusStok(stok),
                      style: TextStyle(
                        color: _warnaStatus(stok),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // JUMLAH STOK
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$stok',
                  style: const TextStyle(
                    color: hijau,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Text(
                  'unit',
                  style: TextStyle(color: Colors.black54, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // GAMBAR PENGGANTI JIKA FOTO TIDAK ADA
  // =====================================================
  Widget _placeholderGambar() {
    return Container(
      color: const Color(0xFFE0F2E9),
      alignment: Alignment.center,
      child: const Icon(Icons.inventory_2_outlined, color: hijau, size: 30),
    );
  }
}
