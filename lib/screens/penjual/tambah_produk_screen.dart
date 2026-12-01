import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FotoProduk {
  String? url;
  XFile? file;
  Uint8List? bytes;

  _FotoProduk.lama(this.url);

  _FotoProduk.baru(this.file, this.bytes);
}

class TambahProdukScreen extends StatefulWidget {
  final Map<String, dynamic>? product;

  const TambahProdukScreen({super.key, this.product});

  @override
  State<TambahProdukScreen> createState() => _TambahProdukScreenState();
}

class _TambahProdukScreenState extends State<TambahProdukScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);
  static const Color coral = Color(0xFFE2725B);

  static const int maksimalFoto = 5;

  final _formKey = GlobalKey<FormState>();
  final SupabaseClient supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _hargaController = TextEditingController();
  final TextEditingController _stokController = TextEditingController();
  final TextEditingController _deskripsiController = TextEditingController();
  final TextEditingController _varianController = TextEditingController();

  final List<String> _kategoriList = [
    'Makanan',
    'Minuman',
    'Kerajinan',
    'Fashion',
    'Lainnya',
  ];

  final List<_FotoProduk> _fotoProduk = [];

  String? _kategori;
  bool _loading = false;

  bool get _modeEdit => widget.product != null;

  @override
  void initState() {
    super.initState();

    final p = widget.product;

    if (p != null) {
      _namaController.text = p['nama_produk']?.toString() ?? '';
      _hargaController.text = p['harga']?.toString() ?? '';
      _stokController.text = p['stok']?.toString() ?? '';
      _deskripsiController.text = p['deskripsi']?.toString() ?? '';

      final kategoriLama = p['kategori']?.toString();
      if (_kategoriList.contains(kategoriLama)) {
        _kategori = kategoriLama;
      }

      // Ambil foto dari kolom foto_urls.
      final dataFoto = p['foto_urls'];

      if (dataFoto is List) {
        for (final item in dataFoto) {
          final url = item.toString().trim();
          if (url.isNotEmpty) {
            _fotoProduk.add(_FotoProduk.lama(url));
          }
        }
      }

      // Kompatibilitas dengan produk lama yang hanya punya foto_url.
      final fotoUtama = p['foto_url']?.toString();

      if (fotoUtama != null &&
          fotoUtama.isNotEmpty &&
          !_fotoProduk.any((foto) => foto.url == fotoUtama)) {
        _fotoProduk.insert(0, _FotoProduk.lama(fotoUtama));
      }

      final dataVarian = p['varian'];

      if (dataVarian is List) {
        _varianController.text = dataVarian.map((v) => v.toString()).join(', ');
      } else if (dataVarian is String) {
        _varianController.text = dataVarian;
      }
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _hargaController.dispose();
    _stokController.dispose();
    _deskripsiController.dispose();
    _varianController.dispose();
    super.dispose();
  }

  void _pesan(String pesan, {bool berhasil = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(pesan),
          backgroundColor: berhasil ? hijau : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // =====================================
  // PILIH BEBERAPA FOTO
  // =====================================

  Future<void> _pilihFoto() async {
    if (_fotoProduk.length >= maksimalFoto) {
      _pesan('Maksimal hanya $maksimalFoto foto produk.');
      return;
    }

    try {
      final sisa = maksimalFoto - _fotoProduk.length;

      final hasil = await _picker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1200,
        limit: sisa,
      );

      if (hasil.isEmpty) return;

      final fotoTerpilih = hasil.take(sisa).toList();
      final List<_FotoProduk> fotoBaru = [];

      for (final file in fotoTerpilih) {
        final bytes = await file.readAsBytes();
        fotoBaru.add(_FotoProduk.baru(file, bytes));
      }

      if (!mounted) return;

      setState(() {
        _fotoProduk.addAll(fotoBaru);
      });

      if (hasil.length > sisa) {
        _pesan('Hanya $sisa foto tambahan yang dapat dipilih.');
      }
    } catch (e) {
      _pesan('Gagal memilih foto: $e');
    }
  }

  // =====================================
  // GANTI FOTO
  // =====================================

  Future<void> _gantiFoto(int index) async {
    if (_loading) return;

    try {
      final hasil = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );

      if (hasil == null) return;

      final bytes = await hasil.readAsBytes();

      if (!mounted) return;

      setState(() {
        _fotoProduk[index] = _FotoProduk.baru(hasil, bytes);
      });
    } catch (e) {
      _pesan('Gagal mengganti foto: $e');
    }
  }

  // =====================================
  // HAPUS FOTO
  // =====================================

  void _hapusFoto(int index) {
    if (_loading) return;

    setState(() {
      _fotoProduk.removeAt(index);
    });
  }

  // =====================================
  // UPLOAD FOTO KE SUPABASE
  // =====================================

  Future<String> _uploadSatuFoto(
    String userId,
    _FotoProduk foto,
    int index,
  ) async {
    // Foto lama tidak perlu diunggah ulang.
    if (foto.file == null || foto.bytes == null) {
      return foto.url ?? '';
    }

    final namaFile = foto.file!.name;

    final ekstensi = namaFile.contains('.')
        ? namaFile.split('.').last.toLowerCase()
        : 'jpg';

    final contentType = switch (ekstensi) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => 'image/jpeg',
    };

    final namaUnik =
        '${DateTime.now().microsecondsSinceEpoch}_${index + 1}.$ekstensi';

    final path = '$userId/$namaUnik';

    await supabase.storage
        .from('product-images')
        .uploadBinary(
          path,
          foto.bytes!,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return supabase.storage.from('product-images').getPublicUrl(path);
  }

  Future<List<String>> _uploadSemuaFoto(String userId) async {
    final List<String> hasil = [];

    for (int i = 0; i < _fotoProduk.length; i++) {
      final url = await _uploadSatuFoto(userId, _fotoProduk[i], i);

      if (url.isNotEmpty) {
        hasil.add(url);
      }
    }

    return hasil;
  }

  // =====================================
  // FORMAT VARIAN
  // =====================================

  List<String> _ambilVarian() {
    return _varianController.text
        .split(',')
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toSet()
        .toList();
  }

  // =====================================
  // SIMPAN PRODUK
  // =====================================

  Future<void> _simpanProduk() async {
    if (_loading) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      _pesan('Periksa kembali data produk yang wajib diisi.');
      return;
    }

    if (_fotoProduk.length > maksimalFoto) {
      _pesan('Maksimal hanya $maksimalFoto foto produk.');
      return;
    }

    final user = supabase.auth.currentUser;

    if (user == null) {
      _pesan('Sesi login tidak ditemukan. Silakan login kembali.');
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      final semuaFotoUrl = await _uploadSemuaFoto(user.id);

      final harga = double.parse(
        _hargaController.text.trim().replaceAll(',', '.'),
      );

      final stok = int.parse(_stokController.text.trim());

      final Map<String, dynamic> data = {
        'nama_produk': _namaController.text.trim(),
        'kategori': _kategori,
        'harga': harga,
        'stok': stok,
        'deskripsi': _deskripsiController.text.trim(),
        'varian': _ambilVarian(),

        // Foto pertama menjadi foto utama.
        'foto_url': semuaFotoUrl.isNotEmpty ? semuaFotoUrl.first : null,

        // Semua foto disimpan di kolom foto_urls.
        'foto_urls': semuaFotoUrl,
      };

      if (_modeEdit) {
        final hasil = await supabase
            .from('products')
            .update(data)
            .eq('id', widget.product!['id'])
            .eq('seller_id', user.id)
            .select();

        if (hasil.isEmpty) {
          throw Exception(
            'Produk tidak berhasil diperbarui. '
            'Periksa ID produk dan izin akses.',
          );
        }
      } else {
        data['seller_id'] = user.id;

        final hasil = await supabase.from('products').insert(data).select();

        if (hasil.isEmpty) {
          throw Exception('Produk tidak berhasil disimpan.');
        }
      }

      if (!mounted) return;

      _pesan(
        _modeEdit
            ? 'Produk berhasil diperbarui.'
            : 'Produk berhasil ditambahkan.',
        berhasil: true,
      );

      Navigator.pop(context, true);
    } on StorageException catch (e) {
      _pesan('Gagal mengunggah foto: ${e.message}');
    } on PostgrestException catch (e) {
      debugPrint('DATABASE ERROR: ${e.message}');
      debugPrint('DATABASE CODE: ${e.code}');
      debugPrint('DATABASE DETAIL: ${e.details}');
      debugPrint('DATABASE HINT: ${e.hint}');

      _pesan('Gagal menyimpan produk: ${e.message}');
    } catch (e) {
      debugPrint('ERROR SIMPAN PRODUK: $e');
      _pesan('Gagal menyimpan produk: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================
  // JUDUL BAGIAN
  // =====================================

  Widget _judulBagian(String judul, String keterangan, IconData ikon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: hijau.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(ikon, color: hijau, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: hijau,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  keterangan,
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // KARTU BAGIAN FORM
  // =====================================

  Widget _kartuBagian({
    required String judul,
    required String keterangan,
    required IconData ikon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_judulBagian(judul, keterangan, ikon), ...children],
      ),
    );
  }

  // =====================================
  // INPUT FORM
  // =====================================

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
    Widget? prefix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          validator: validator,
          inputFormatters: inputFormatters,
          enabled: !_loading,
          style: const TextStyle(fontSize: 13, color: Colors.black87),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12, color: Colors.black38),
            prefix: prefix,
            filled: true,
            fillColor: const Color(0xFFFAFBFA),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: hijau, width: 1.4),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: coral),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: coral, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  // =====================================
  // TAMPILAN SATU FOTO
  // =====================================

  Widget _kartuFoto(int index) {
    final foto = _fotoProduk[index];

    Widget gambar;

    if (foto.bytes != null) {
      gambar = Image.memory(
        foto.bytes!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    } else if (foto.url != null && foto.url!.isNotEmpty) {
      gambar = Image.network(
        foto.url!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) {
          return const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Colors.grey,
              size: 30,
            ),
          );
        },
      );
    } else {
      gambar = const Center(
        child: Icon(Icons.image_outlined, color: Colors.grey),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          gambar,

          // Label foto utama.
          if (index == 0)
            Positioned(
              left: 5,
              top: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: hijau,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Utama',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

          // Tombol hapus.
          Positioned(
            right: 5,
            top: 5,
            child: GestureDetector(
              onTap: _loading ? null : () => _hapusFoto(index),
              child: Container(
                width: 27,
                height: 27,
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 17),
              ),
            ),
          ),

          // Tombol ganti foto.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GestureDetector(
              onTap: _loading ? null : () => _gantiFoto(index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                color: Colors.black.withValues(alpha: 0.55),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.edit, color: Colors.white, size: 12),
                    SizedBox(width: 4),
                    Text(
                      'Ganti',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================
  // BAGIAN FOTO PRODUK
  // =====================================

  Widget _bagianFoto() {
    return _kartuBagian(
      judul: 'Foto Produk',
      keterangan: 'Tambahkan maksimal 5 foto produk.',
      ikon: Icons.image_rounded,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Galeri foto produk',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            Text(
              '${_fotoProduk.length}/$maksimalFoto foto',
              style: const TextStyle(
                fontSize: 11,
                color: hijau,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount:
              _fotoProduk.length + (_fotoProduk.length < maksimalFoto ? 1 : 0),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: 0.9,
          ),
          itemBuilder: (context, index) {
            if (index == _fotoProduk.length) {
              return GestureDetector(
                onTap: _loading ? null : _pilihFoto,
                child: Container(
                  decoration: BoxDecoration(
                    color: latar,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hijau.withValues(alpha: 0.35),
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: hijau,
                        size: 27,
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Tambah foto',
                        style: TextStyle(
                          color: hijau,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return _kartuFoto(index);
          },
        ),

        const SizedBox(height: 12),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loading || _fotoProduk.length >= maksimalFoto
                ? null
                : _pilihFoto,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Pilih Foto dari Galeri'),
            style: OutlinedButton.styleFrom(
              foregroundColor: hijau,
              side: const BorderSide(color: hijau),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
        ),

        const SizedBox(height: 7),

        const Text(
          'Foto pertama menjadi foto utama. Kamu bisa menghapus '
          'atau mengganti foto kapan saja saat mengedit produk.',
          style: TextStyle(fontSize: 11, color: Colors.black45, height: 1.4),
        ),
      ],
    );
  }

  // =====================================
  // KATEGORI
  // =====================================

  Widget _bagianKategori() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kategori Produk',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _kategori,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: 'Pilih kategori produk',
            hintStyle: const TextStyle(fontSize: 12),
            filled: true,
            fillColor: const Color(0xFFFAFBFA),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 13,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: hijau),
            ),
          ),
          items: _kategoriList.map((kategori) {
            return DropdownMenuItem<String>(
              value: kategori,
              child: Text(kategori, style: const TextStyle(fontSize: 13)),
            );
          }).toList(),
          onChanged: _loading
              ? null
              : (value) {
                  setState(() {
                    _kategori = value;
                  });
                },
          validator: (value) {
            if (value == null) {
              return 'Pilih kategori produk';
            }
            return null;
          },
        ),
      ],
    );
  }

  // =====================================
  // TAMPILAN UTAMA
  // =====================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latar,
      appBar: AppBar(
        backgroundColor: hijau,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _modeEdit ? 'Edit Produk' : 'Tambah Produk',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            // INFORMASI ATAS
            Container(
              padding: const EdgeInsets.all(15),
              margin: const EdgeInsets.only(bottom: 17),
              decoration: BoxDecoration(
                color: hijau.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: hijau,
                    size: 23,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      _modeEdit
                          ? 'Perbarui informasi dan foto produk tokomu.'
                          : 'Lengkapi informasi produk agar pembeli '
                                'mudah mengenal produkmu.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: hijau,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // FOTO
            _bagianFoto(),

            // INFORMASI PRODUK
            _kartuBagian(
              judul: 'Informasi Produk',
              keterangan: 'Masukkan identitas produk yang dijual.',
              ikon: Icons.inventory_2_rounded,
              children: [
                _field(
                  label: 'Nama Produk',
                  controller: _namaController,
                  hint: 'Contoh: Keripik Pisang',
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Nama produk wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _bagianKategori(),
              ],
            ),

            // HARGA DAN STOK
            _kartuBagian(
              judul: 'Harga dan Stok',
              keterangan: 'Tentukan harga jual dan jumlah produk.',
              ikon: Icons.payments_rounded,
              children: [
                _field(
                  label: 'Harga Produk',
                  controller: _hargaController,
                  hint: 'Contoh: 17000',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
                  ],
                  validator: (v) {
                    final harga = double.tryParse(
                      (v ?? '').trim().replaceAll(',', '.'),
                    );

                    if (harga == null || harga <= 0) {
                      return 'Masukkan harga yang valid';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),
                _field(
                  label: 'Stok Produk',
                  controller: _stokController,
                  hint: 'Contoh: 50',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final stok = int.tryParse((v ?? '').trim());

                    if (stok == null || stok < 0) {
                      return 'Stok harus berupa angka 0 atau lebih';
                    }

                    return null;
                  },
                ),
              ],
            ),

            // VARIAN
            _kartuBagian(
              judul: 'Varian Produk',
              keterangan: 'Tambahkan pilihan ukuran, warna, atau jenis.',
              ikon: Icons.tune_rounded,
              children: [
                _field(
                  label: 'Varian (Opsional)',
                  controller: _varianController,
                  hint: 'Contoh: 250 gram, 500 gram, 1 kg',
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pisahkan setiap varian dengan tanda koma (,).',
                  style: TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ],
            ),

            // DESKRIPSI
            _kartuBagian(
              judul: 'Deskripsi Produk',
              keterangan: 'Ceritakan detail dan keunggulan produk.',
              ikon: Icons.description_rounded,
              children: [
                _field(
                  label: 'Deskripsi',
                  controller: _deskripsiController,
                  hint: 'Tuliskan informasi produk secara lengkap...',
                  maxLines: 5,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Deskripsi produk wajib diisi';
                    }
                    return null;
                  },
                ),
              ],
            ),

            const SizedBox(height: 8),
          ],
        ),
      ),

      // TOMBOL SIMPAN
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SizedBox(
            height: 50,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _simpanProduk,
              style: ElevatedButton.styleFrom(
                backgroundColor: hijau,
                foregroundColor: Colors.white,
                disabledBackgroundColor: hijau.withValues(alpha: 0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.save_rounded, size: 20),
                        const SizedBox(width: 9),
                        Text(
                          _modeEdit ? 'Simpan Perubahan' : 'Simpan Produk',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
