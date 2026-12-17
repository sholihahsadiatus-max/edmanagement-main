import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'tambah_produk_screen.dart';

class KelolaProdukScreen extends StatefulWidget {
  const KelolaProdukScreen({super.key});

  @override
  State<KelolaProdukScreen> createState() => _KelolaProdukScreenState();
}

class _KelolaProdukScreenState extends State<KelolaProdukScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);
  static const Color coral = Color(0xFFE2725B);

  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _cariController = TextEditingController();

  List<Map<String, dynamic>> produk = [];

  bool loading = true;
  String? errorMessage;
  String kataKunci = '';

  @override
  void initState() {
    super.initState();
    _ambilProduk();
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  // =========================================
  // AMBIL PRODUK DARI SUPABASE
  // =========================================

  Future<void> _ambilProduk() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = 'Sesi login tidak ditemukan. Silakan login kembali.';
      });
      return;
    }

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final data = await supabase
          .from('products')
          .select()
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        produk = List<Map<String, dynamic>>.from(data);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = 'Gagal mengambil produk: $e';
      });
    }
  }

  // =========================================
  // PENCARIAN PRODUK
  // =========================================

  List<Map<String, dynamic>> get produkDitampilkan {
    if (kataKunci.trim().isEmpty) {
      return produk;
    }

    final kata = kataKunci.toLowerCase().trim();

    return produk.where((item) {
      final nama = item['nama_produk']?.toString().toLowerCase() ?? '';
      final kategori = item['kategori']?.toString().toLowerCase() ?? '';

      return nama.contains(kata) || kategori.contains(kata);
    }).toList();
  }

  // =========================================
  // TAMBAH DAN EDIT PRODUK
  // =========================================

  Future<void> _bukaForm({Map<String, dynamic>? item}) async {
    final hasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => TambahProdukScreen(product: item)),
    );

    if (!mounted) return;

    if (hasil == true) {
      await _ambilProduk();
    }
  }

  // =========================================
  // HAPUS PRODUK
  // =========================================

  Future<void> _hapusProduk(Map<String, dynamic> item) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Hapus Produk?',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          content: Text(
            'Apakah kamu yakin ingin menghapus '
            '"${item['nama_produk']}"?',
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (setuju != true) return;

    final user = supabase.auth.currentUser;

    if (user == null) {
      _tampilkanPesan('Sesi login tidak ditemukan.');
      return;
    }

    try {
      await supabase
          .from('products')
          .delete()
          .eq('id', item['id'])
          .eq('seller_id', user.id);

      if (!mounted) return;

      _tampilkanPesan('Produk berhasil dihapus.');

      await _ambilProduk();
    } on PostgrestException catch (e) {
      _tampilkanPesan('Gagal menghapus produk: ${e.message}');
    } catch (e) {
      _tampilkanPesan('Gagal menghapus produk: $e');
    }
  }

  // =========================================
  // FORMAT HARGA
  // =========================================

  String _formatHarga(dynamic harga) {
    final nilai = double.tryParse(harga.toString()) ?? 0;
    final angka = nilai.toStringAsFixed(0);

    final buffer = StringBuffer();

    for (int i = 0; i < angka.length; i++) {
      buffer.write(angka[i]);

      final sisa = angka.length - i - 1;

      if (sisa > 0 && sisa % 3 == 0) {
        buffer.write('.');
      }
    }

    return 'Rp ${buffer.toString()}';
  }

  // =========================================
  // FORMAT VARIAN
  // =========================================

  String _formatVarian(dynamic dataVarian) {
    if (dataVarian == null) return '';

    if (dataVarian is List) {
      return dataVarian
          .map((v) => v.toString())
          .where((v) => v.trim().isNotEmpty)
          .join(', ');
    }

    return dataVarian.toString().trim();
  }

  // =========================================
  // PESAN
  // =========================================

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
      );
  }

  // =========================================
  // JUDUL HALAMAN
  // =========================================

  Widget _headerProduk() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Produk Saya',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: hijau,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${produk.length} produk terdaftar',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        ElevatedButton.icon(
          onPressed: () => _bukaForm(),
          icon: const Icon(Icons.add_rounded, size: 19),
          label: const Text('Tambah'),
          style: ElevatedButton.styleFrom(
            backgroundColor: hijau,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================
  // PENCARIAN
  // =========================================

  Widget _kolomPencarian() {
    return TextField(
      controller: _cariController,
      onChanged: (value) {
        setState(() {
          kataKunci = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Cari nama atau kategori produk...',
        hintStyle: const TextStyle(fontSize: 12, color: Colors.black38),
        prefixIcon: const Icon(Icons.search_rounded, color: hijau, size: 22),
        suffixIcon: kataKunci.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _cariController.clear();
                  setState(() {
                    kataKunci = '';
                  });
                },
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: hijau, width: 1.2),
        ),
      ),
    );
  }

  // =========================================
  // RINGKASAN JUMLAH PRODUK
  // =========================================

  Widget _ringkasanProduk() {
    final totalStok = produk.fold<int>(
      0,
      (jumlah, item) => jumlah + ((item['stok'] as num?)?.toInt() ?? 0),
    );

    final stokHabis = produk.where((item) {
      return ((item['stok'] as num?)?.toInt() ?? 0) <= 0;
    }).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final layarSempit = constraints.maxWidth < 400;

        final kartu = [
          _kartuRingkasan(
            ikon: Icons.inventory_2_rounded,
            judul: 'Total Produk',
            nilai: '${produk.length}',
            warna: hijau,
          ),
          _kartuRingkasan(
            ikon: Icons.warehouse_rounded,
            judul: 'Total Stok',
            nilai: '$totalStok',
            warna: Colors.orange,
          ),
          _kartuRingkasan(
            ikon: Icons.warning_amber_rounded,
            judul: 'Stok Habis',
            nilai: '$stokHabis',
            warna: coral,
          ),
        ];

        if (layarSempit) {
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: kartu.map((item) {
              return SizedBox(
                width: (constraints.maxWidth - 10) / 2,
                child: item,
              );
            }).toList(),
          );
        }

        return Row(
          children: [
            for (int i = 0; i < kartu.length; i++) ...[
              Expanded(child: kartu[i]),
              if (i != kartu.length - 1) const SizedBox(width: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _kartuRingkasan({
    required IconData ikon,
    required String judul,
    required String nilai,
    required Color warna,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: warna.withValues(alpha: 0.15)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(ikon, color: warna, size: 22),
          const SizedBox(height: 7),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                nilai,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: hijau,
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            judul,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  // =========================================
  // KARTU PRODUK
  // =========================================

  Widget _kartuProduk(Map<String, dynamic> item) {
    final foto = item['foto_url']?.toString() ?? '';
    final nama = item['nama_produk']?.toString() ?? '-';
    final kategori = item['kategori']?.toString() ?? '-';

    final stok = (item['stok'] as num?)?.toInt() ?? 0;

    final teksVarian = _formatVarian(item['varian']);

    final deskripsi = item['deskripsi']?.toString().trim() ?? '';

    final stokHabis = stok <= 0;
    final stokSedikit = stok > 0 && stok <= 5;

    final warnaStok = stokHabis
        ? Colors.red
        : stokSedikit
        ? Colors.orange
        : hijau;

    final teksStok = stokHabis
        ? 'Stok habis'
        : stokSedikit
        ? 'Stok menipis'
        : 'Stok tersedia';

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FOTO PRODUK
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 94,
                  height: 105,
                  child: foto.isNotEmpty
                      ? Image.network(
                          foto,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _placeholderFoto();
                          },
                        )
                      : _placeholderFoto(),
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hijau.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        kategori,
                        style: const TextStyle(
                          fontSize: 10,
                          color: hijau,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _formatHarga(item['harga']),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: hijau,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Row(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 14,
                          color: warnaStok,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Stok: $stok',
                            style: TextStyle(
                              fontSize: 11,
                              color: warnaStok,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 3),

                    Text(
                      teksStok,
                      style: TextStyle(fontSize: 10, color: warnaStok),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // VARIAN
          if (teksVarian.isNotEmpty && teksVarian != '[]') ...[
            const SizedBox(height: 11),
            const Divider(height: 1),
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.tune_rounded, size: 15, color: Colors.black45),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Varian: $teksVarian',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ),
              ],
            ),
          ],

          // DESKRIPSI
          if (deskripsi.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                deskripsi,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 9),

          // TOMBOL AKSI
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _bukaForm(item: item),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: hijau,
                    side: BorderSide(color: hijau.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _hapusProduk(item),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Hapus'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================
  // FOTO PENGGANTI
  // =========================================

  Widget _placeholderFoto() {
    return Container(
      color: const Color(0xFFF0F3F1),
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, size: 35, color: Colors.grey.shade400),
    );
  }

  // =========================================
  // KONDISI PRODUK KOSONG
  // =========================================

  Widget _produkKosong() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 35),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: hijau.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              size: 38,
              color: hijau,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum Ada Produk',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: hijau,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Tambahkan produk UMKM agar dapat '
            'ditampilkan di katalog pembeli.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 17),
          ElevatedButton.icon(
            onPressed: () => _bukaForm(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Produk'),
            style: ElevatedButton.styleFrom(
              backgroundColor: hijau,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // TAMPILAN UTAMA
  // =========================================

  @override
  Widget build(BuildContext context) {
    final daftar = produkDitampilkan;

    return Scaffold(
      backgroundColor: latar,
      body: RefreshIndicator(
        color: hijau,
        onRefresh: _ambilProduk,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            _headerProduk(),

            const SizedBox(height: 19),

            if (!loading && errorMessage == null && produk.isNotEmpty) ...[
              _ringkasanProduk(),
              const SizedBox(height: 17),
            ],

            _kolomPencarian(),

            const SizedBox(height: 19),

            if (loading)
              const Padding(
                padding: EdgeInsets.all(45),
                child: Center(child: CircularProgressIndicator(color: hijau)),
              )
            else if (errorMessage != null)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 43,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _ambilProduk,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              )
            else if (produk.isEmpty)
              _produkKosong()
            else if (daftar.isEmpty)
              Container(
                padding: const EdgeInsets.all(25),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 42,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Produk Tidak Ditemukan',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: hijau,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Coba gunakan kata kunci lainnya.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              )
            else ...[
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Daftar Produk',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: hijau,
                      ),
                    ),
                  ),
                  Text(
                    '${daftar.length} produk',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...daftar.map(_kartuProduk),
            ],
          ],
        ),
      ),
    );
  }
}
