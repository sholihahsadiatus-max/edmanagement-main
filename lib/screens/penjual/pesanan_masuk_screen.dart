import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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
  final ImagePicker _picker = ImagePicker();

  late Future<List<Map<String, dynamic>>> _futurePesanan;

  final Set<String> _pesananDiproses = {};
  final Map<String, XFile?> _fotoBukti = {};
  final Map<String, TextEditingController> _catatanController = {};

  @override
  void initState() {
    super.initState();
    _futurePesanan = _ambilPesanan();
  }

  @override
  void dispose() {
    for (final controller in _catatanController.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // =========================================================
  // MENGAMBIL DATA PESANAN
  // =========================================================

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

  // =========================================================
  // FORMAT DATA
  // =========================================================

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

  // =========================================================
  // STATUS PESANAN
  // =========================================================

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
      case 'shipped':
        return 'Dalam Pengiriman';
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
      case 'shipped':
        return Colors.teal;
      case 'completed':
        return hijau;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  bool _pesananMasuk(Map<String, dynamic> pesanan) {
    return _status(pesanan) != 'completed';
  }

  bool _pesananSelesai(Map<String, dynamic> pesanan) {
    return _status(pesanan) == 'completed';
  }

  TextEditingController _controllerCatatan(String id) {
    return _catatanController.putIfAbsent(id, () => TextEditingController());
  }

  // =========================================================
  // PREVIEW FOTO - WEB DAN ANDROID
  // =========================================================

  Widget _tampilkanPreviewFoto(XFile foto) {
    return FutureBuilder<Uint8List>(
      future: foto.readAsBytes(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator(color: hijau)),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Container(
            height: 130,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Foto tidak dapat ditampilkan.',
              style: TextStyle(color: Colors.grey),
            ),
          );
        }

        return Image.memory(
          snapshot.data!,
          height: 180,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const SizedBox(
              height: 130,
              child: Center(child: Text('Foto tidak dapat ditampilkan.')),
            );
          },
        );
      },
    );
  }

  // =========================================================
  // AMBIL FOTO LANGSUNG DARI KAMERA
  // =========================================================

  Future<void> _pilihFoto(String id, ImageSource source) async {
    try {
      final foto = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1200,
      );

      if (!mounted || foto == null) return;

      setState(() {
        _fotoBukti[id] = foto;
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Langsung membuka kamera, tidak menampilkan galeri.
  Future<void> _tampilkanPilihanFoto(String id) async {
    await _pilihFoto(id, ImageSource.camera);
  }

  // =========================================================
  // UPLOAD FOTO KE SUPABASE STORAGE
  // =========================================================

  Future<String> _uploadBukti(String orderId, XFile foto) async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login kembali.');
    }

    final namaAsli = foto.name;

    final extension = namaAsli.contains('.')
        ? namaAsli.split('.').last.toLowerCase()
        : 'jpg';

    String contentType;

    switch (extension) {
      case 'png':
        contentType = 'image/png';
        break;
      case 'webp':
        contentType = 'image/webp';
        break;
      case 'jpg':
      case 'jpeg':
      default:
        contentType = 'image/jpeg';
        break;
    }

    final namaFile =
        '${user.id}/$orderId/'
        'bukti_${DateTime.now().millisecondsSinceEpoch}.$extension';

    final bytes = await foto.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('File foto kosong atau tidak dapat dibaca.');
    }

    await supabase.storage
        .from('order-proofs')
        .uploadBinary(
          namaFile,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );

    return namaFile;
  }

  // =========================================================
  // KIRIM PESANAN BESERTA BUKTI PENGIRIMAN
  // =========================================================

  Future<void> _kirimPesanan(Map<String, dynamic> pesanan) async {
    final id = _teks(pesanan['id'], '');
    final foto = _fotoBukti[id];

    if (id.isEmpty) return;

    if (foto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan ambil foto bukti pengiriman terlebih dahulu.'),
        ),
      );
      return;
    }

    if (_pesananDiproses.contains(id)) return;

    if (supabase.auth.currentUser == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Silakan login kembali.')));
      return;
    }

    setState(() {
      _pesananDiproses.add(id);
    });

    String tahap = 'Menyiapkan foto';

    try {
      final catatan = _controllerCatatan(id).text.trim();

      // Tahap 1: Upload foto ke Storage.
      tahap = 'Mengunggah foto ke Supabase Storage';

      final namaFile = await _uploadBukti(id, foto);

      // Tahap 2: Simpan bukti dan ubah status melalui satu RPC.
      tahap = 'Menyimpan bukti dan mengubah status pesanan';

      await supabase.rpc(
        'kirim_bukti_pengiriman_penjual',
        params: {
          'p_order_id': id,
          'p_proof_url': namaFile,
          'p_shipping_note': catatan.isEmpty ? null : catatan,
        },
      );

      if (!mounted) return;

      setState(() {
        _fotoBukti.remove(id);
        _catatanController[id]?.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti berhasil dikirim. Status pesanan sekarang Selesai.',
          ),
          backgroundColor: hijau,
        ),
      );

      await _muatUlang();
    } catch (error, stackTrace) {
      debugPrint('GAGAL KIRIM BUKTI PENGIRIMAN');
      debugPrint('Tahap: $tahap');
      debugPrint('Error: $error');
      debugPrint('Stack trace: $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal pada tahap: $tahap\n$error'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 10),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _pesananDiproses.remove(id);
        });
      }
    }
  }

  // =========================================================
  // UBAH STATUS PESANAN
  // =========================================================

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

  // =========================================================
  // TOMBOL TINDAKAN BERDASARKAN STATUS
  // =========================================================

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
        return _formBuktiPengiriman(pesanan);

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

  // =========================================================
  // FORM BUKTI PENGIRIMAN
  // =========================================================

  Widget _formBuktiPengiriman(Map<String, dynamic> pesanan) {
    final id = _teks(pesanan['id'], '');
    final foto = _fotoBukti[id];
    final loading = _pesananDiproses.contains(id);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hijau.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_shipping_outlined, color: hijau),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bukti Pengiriman',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          const Text(
            'Ambil foto paket atau barang yang akan dikirim sebagai bukti.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),

          const SizedBox(height: 12),

          if (foto != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _tampilkanPreviewFoto(foto),
            )
          else
            Container(
              height: 130,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, size: 35, color: hijau),
                  SizedBox(height: 8),
                  Text(
                    'Belum ada foto bukti',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: loading ? null : () => _tampilkanPilihanFoto(id),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(foto == null ? 'Ambil Foto Bukti' : 'Ambil Ulang Foto'),
            style: OutlinedButton.styleFrom(
              foregroundColor: hijau,
              minimumSize: const Size(double.infinity, 44),
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: _controllerCatatan(id),
            maxLines: 2,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: 'Catatan Pengiriman (opsional)',
              hintText: 'Contoh: Paket diserahkan kepada kurir.',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: loading ? null : () => _kirimPesanan(pesanan),
              icon: loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.local_shipping),
              label: Text(loading ? 'Mengirim...' : 'Kirim Pesanan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: hijau,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // MELIHAT FOTO BUKTI PENGIRIMAN
  // =========================================================

  Future<void> _lihatBukti(Map<String, dynamic> pesanan) async {
    final namaFile = _teks(pesanan['proof_url'], '');

    if (namaFile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bukti pengiriman belum tersedia.')),
      );
      return;
    }

    try {
      final url = await supabase.storage
          .from('order-proofs')
          .createSignedUrl(namaFile, 3600);

      if (!mounted) return;

      showDialog(
        context: context,
        builder: (dialogContext) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bukti Pengiriman',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 14),

                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        url,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;

                          return const SizedBox(
                            height: 180,
                            child: Center(
                              child: CircularProgressIndicator(color: hijau),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: double.infinity,
                            height: 180,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  size: 42,
                                  color: Colors.grey,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Foto bukti gagal dimuat.',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 14),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 16,
                          color: hijau,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tanggal dikirim: '
                            '${_tanggal(pesanan['shipped_at'])}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),

                    if (_teks(pesanan['shipping_note'], '').isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.notes_outlined,
                            size: 16,
                            color: hijau,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Catatan: ${pesanan['shipping_note']}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 18),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        child: const Text(
                          'Tutup',
                          style: TextStyle(
                            color: hijau,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    } catch (error) {
      debugPrint('Gagal membuat Signed URL: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka bukti pengiriman: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // =========================================================
  // KARTU PESANAN
  // =========================================================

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
          children: [
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _labelStatus(status),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: warna,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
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

          if (status == 'shipped' || status == 'completed') ...[
            const SizedBox(height: 12),

            _barisDetail('Tanggal dikirim', _tanggal(pesanan['shipped_at'])),

            _barisDetail('Tanggal selesai', _tanggal(pesanan['completed_at'])),

            if (_teks(pesanan['shipping_note'], '').isNotEmpty)
              _barisDetail('Catatan kirim', _teks(pesanan['shipping_note'])),

            OutlinedButton.icon(
              onPressed: () => _lihatBukti(pesanan),
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Lihat Bukti Pengiriman'),
              style: OutlinedButton.styleFrom(
                foregroundColor: hijau,
                minimumSize: const Size(double.infinity, 44),
              ),
            ),
          ],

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

  // =========================================================
  // BARIS DETAIL PESANAN
  // =========================================================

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

  // =========================================================
  // DAFTAR PESANAN
  // =========================================================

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

  // =========================================================
  // TAMPILAN UTAMA
  // =========================================================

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
