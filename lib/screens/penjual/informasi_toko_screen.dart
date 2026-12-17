import 'package:flutter/material.dart';

import '../../providers/informasi_toko_provider.dart';
import 'pilih_lokasi_toko_screen.dart';

class InformasiTokoScreen extends StatefulWidget {
  const InformasiTokoScreen({super.key});

  @override
  State<InformasiTokoScreen> createState() => _InformasiTokoScreenState();
}

class _InformasiTokoScreenState extends State<InformasiTokoScreen> {
  final InformasiTokoService _tokoService = InformasiTokoService();

  final TextEditingController _namaTokoController = TextEditingController();

  final TextEditingController _deskripsiController = TextEditingController();

  final TextEditingController _kategoriController = TextEditingController();

  final TextEditingController _alamatController = TextEditingController();

  TimeOfDay _jamBuka = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _jamTutup = const TimeOfDay(hour: 21, minute: 0);

  bool _aktif = true;
  bool _locationPublic = false;

  bool _sedangMemuat = true;
  bool _sedangDisimpan = false;

  double? _latitude;
  double? _longitude;

  String _provinsi = '';
  String _kabupaten = '';
  String _kecamatan = '';
  String _desa = '';
  String _kodePos = '';
  String _alamatJalan = '';

  static const Color warnaUtama = Color(0xFF006B42);
  static const Color warnaBackground = Color(0xFFF5F7F6);

  @override
  void initState() {
    super.initState();
    _inisialisasi();
  }

  @override
  void dispose() {
    _namaTokoController.dispose();
    _deskripsiController.dispose();
    _kategoriController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  // =========================================
  // ALAMAT LENGKAP OTOMATIS
  // =========================================

  String get _alamatLengkap {
    final bagianAlamat = [
      _alamatController.text.trim(),
      _desa,
      _kecamatan,
      _kabupaten,
      _provinsi,
      if (_kodePos.isNotEmpty) _kodePos,
    ];

    return bagianAlamat.where((bagian) => bagian.trim().isNotEmpty).join(', ');
  }

  // =========================================
  // MEMUAT DATA TOKO
  // =========================================

  Future<void> _inisialisasi() async {
    try {
      final hasil = await Future.wait([
        _tokoService.ambilTokoSaya(),
        _tokoService.ambilPengaturanToko(),
      ]);

      if (!mounted) return;

      final informasi = hasil[0];
      final pengaturan = hasil[1];

      setState(() {
        // Informasi operasional toko
        if (informasi != null) {
          _kategoriController.text = informasi['kategori']?.toString() ?? '';

          _jamBuka = _parseJam(
            informasi['jam_buka'],
            const TimeOfDay(hour: 8, minute: 0),
          );

          _jamTutup = _parseJam(
            informasi['jam_tutup'],
            const TimeOfDay(hour: 21, minute: 0),
          );

          _aktif = informasi['aktif'] == true;
        }

        // Informasi dasar dan lokasi toko
        if (pengaturan != null) {
          _namaTokoController.text = pengaturan['nama_toko']?.toString() ?? '';

          _deskripsiController.text =
              pengaturan['deskripsi_toko']?.toString() ?? '';

          _latitude = (pengaturan['latitude'] as num?)?.toDouble();

          _longitude = (pengaturan['longitude'] as num?)?.toDouble();

          _locationPublic = pengaturan['location_public'] == true;

          _provinsi = pengaturan['provinsi']?.toString() ?? '';

          _kabupaten = pengaturan['kabupaten']?.toString() ?? '';

          _kecamatan = pengaturan['kecamatan']?.toString() ?? '';

          _desa = pengaturan['desa']?.toString() ?? '';

          _kodePos = pengaturan['kode_pos']?.toString() ?? '';

          _alamatJalan = pengaturan['alamat_jalan']?.toString() ?? '';
        }

        // Mengambil alamat jalan dari store_settings.
        // Jika belum tersedia, gunakan alamat lama.
        _alamatController.text = _alamatJalan.isNotEmpty
            ? _alamatJalan
            : (pengaturan?['alamat_jalan']?.toString() ?? '');

        if (_alamatController.text.isEmpty) {
          final alamatLama = informasi?['alamat']?.toString() ?? '';

          // Hindari memasukkan alamat lengkap lama sebagai
          // alamat jalan apabila data wilayah sudah tersedia.
          if (_provinsi.isEmpty &&
              _kabupaten.isEmpty &&
              _kecamatan.isEmpty &&
              _desa.isEmpty) {
            _alamatController.text = alamatLama;
          }
        }

        _sedangMemuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _sedangMemuat = false);
      _tampilkanPesan('Gagal mengambil informasi toko: $e');
    }
  }

  // =========================================
  // FORMAT JAM
  // =========================================

  String _formatJam(TimeOfDay waktu) {
    return '${waktu.hour.toString().padLeft(2, '0')}:'
        '${waktu.minute.toString().padLeft(2, '0')}';
  }

  TimeOfDay _parseJam(dynamic value, TimeOfDay defaultValue) {
    if (value == null) return defaultValue;

    try {
      final bagian = value.toString().split(':');

      return TimeOfDay(
        hour: int.parse(bagian[0]),
        minute: int.parse(bagian[1]),
      );
    } catch (_) {
      return defaultValue;
    }
  }

  // =========================================
  // PILIH JAM OPERASIONAL
  // =========================================

  Future<void> _pilihJam({required bool jamBuka}) async {
    final waktuAwal = jamBuka ? _jamBuka : _jamTutup;

    final hasil = await showTimePicker(
      context: context,
      initialTime: waktuAwal,
      builder: (context, child) {
        return Theme(
          data: Theme.of(
            context,
          ).copyWith(colorScheme: const ColorScheme.light(primary: warnaUtama)),
          child: child!,
        );
      },
    );

    if (hasil == null || !mounted) return;

    setState(() {
      if (jamBuka) {
        _jamBuka = hasil;
      } else {
        _jamTutup = hasil;
      }
    });
  }

  // =========================================
  // PILIH LOKASI TOKO
  // =========================================

  Future<void> _bukaPetaLokasi() async {
    final hasil = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => PilihLokasiTokoScreen(
          latitudeAwal: _latitude,
          longitudeAwal: _longitude,
        ),
      ),
    );

    if (!mounted || hasil == null) return;

    setState(() {
      _latitude = (hasil['latitude'] as num?)?.toDouble();

      _longitude = (hasil['longitude'] as num?)?.toDouble();

      _provinsi = hasil['provinsi']?.toString() ?? '';
      _kabupaten = hasil['kabupaten']?.toString() ?? '';
      _kecamatan = hasil['kecamatan']?.toString() ?? '';
      _desa = hasil['desa']?.toString() ?? '';
      _kodePos = hasil['kode_pos']?.toString() ?? '';

      // Alamat jalan tetap menggunakan input penjual.
      _alamatJalan = _alamatController.text.trim();
    });
  }

  // =========================================
  // SIMPAN INFORMASI TOKO
  // =========================================

  Future<void> _simpanInformasiToko() async {
    if (_namaTokoController.text.trim().isEmpty) {
      _tampilkanPesan('Nama toko harus diisi.');
      return;
    }

    if (_kategoriController.text.trim().isEmpty) {
      _tampilkanPesan('Kategori usaha harus diisi.');
      return;
    }

    if (_alamatController.text.trim().isEmpty) {
      _tampilkanPesan('Alamat jalan harus diisi.');
      return;
    }

    if (_provinsi.isEmpty ||
        _kabupaten.isEmpty ||
        _kecamatan.isEmpty ||
        _desa.isEmpty) {
      _tampilkanPesan('Lengkapi pilihan provinsi sampai desa/kelurahan.');
      return;
    }

    if (_latitude == null || _longitude == null) {
      _tampilkanPesan('Tentukan titik lokasi toko pada peta.');
      return;
    }

    setState(() => _sedangDisimpan = true);

    try {
      // 1. Simpan nama dan deskripsi toko.
      await _tokoService.simpanDetailToko(
        namaToko: _namaTokoController.text.trim(),
        deskripsiToko: _deskripsiController.text.trim(),
      );

      // 2. Simpan alamat lengkap dan jam operasional.
      await _tokoService.simpanInformasiToko(
        kategori: _kategoriController.text.trim(),
        alamat: _alamatLengkap,
        jamBuka: _formatJam(_jamBuka),
        jamTutup: _formatJam(_jamTutup),
        aktif: _aktif,
      );

      // 3. Simpan koordinat dan detail alamat lokasi.
      await _tokoService.simpanLokasiToko(
        latitude: _latitude!,
        longitude: _longitude!,
        locationPublic: _locationPublic,
        provinsi: _provinsi,
        kabupaten: _kabupaten,
        kecamatan: _kecamatan,
        desa: _desa,
        kodePos: _kodePos,
        alamatJalan: _alamatController.text.trim(),
      );

      if (!mounted) return;

      _tampilkanPesan('Informasi toko berhasil disimpan.');
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesan('Gagal menyimpan informasi toko: $e');
    } finally {
      if (mounted) {
        setState(() => _sedangDisimpan = false);
      }
    }
  }

  // =========================================
  // TAMPILKAN PESAN
  // =========================================

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: warnaUtama,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =========================================
  // JUDUL BAGIAN
  // =========================================

  Widget _judulBagian(String judul, IconData ikon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(ikon, color: warnaUtama, size: 21),
          const SizedBox(width: 9),
          Text(
            judul,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF202923),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // FIELD INPUT
  // =========================================

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: warnaBackground,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: warnaUtama),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================
  // KARTU BAGIAN
  // =========================================

  Widget _kartuBagian(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7ECE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  // =========================================
  // INFORMASI DASAR TOKO
  // =========================================

  Widget _bagianInformasiDasar() {
    return _kartuBagian([
      _judulBagian('Informasi Dasar Toko', Icons.storefront_outlined),

      _field(
        label: 'Nama Toko',
        controller: _namaTokoController,
        hint: 'Contoh: Aroma Kopi',
      ),

      const SizedBox(height: 16),

      _field(
        label: 'Deskripsi Toko',
        controller: _deskripsiController,
        hint: 'Ceritakan secara singkat tentang toko kamu',
        maxLines: 3,
      ),

      const SizedBox(height: 16),

      _field(
        label: 'Kategori Usaha',
        controller: _kategoriController,
        hint: 'Contoh: Makanan, Minuman, Fashion',
      ),
    ]);
  }

  // =========================================
  // KARTU JAM OPERASIONAL
  // =========================================

  Widget _kartuJam({
    required String judul,
    required String waktu,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: warnaBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8E4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              judul,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.access_time, color: warnaUtama, size: 18),
                const SizedBox(width: 7),
                Text(
                  waktu,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: warnaUtama,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // JAM OPERASIONAL
  // =========================================

  Widget _bagianJamOperasional() {
    return _kartuBagian([
      _judulBagian('Jam Operasional', Icons.access_time),

      Row(
        children: [
          Expanded(
            child: _kartuJam(
              judul: 'Jam Buka',
              waktu: _formatJam(_jamBuka),
              onTap: () => _pilihJam(jamBuka: true),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _kartuJam(
              judul: 'Jam Tutup',
              waktu: _formatJam(_jamTutup),
              onTap: () => _pilihJam(jamBuka: false),
            ),
          ),
        ],
      ),

      const SizedBox(height: 12),

      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: warnaUtama,
        title: const Text(
          'Toko Sedang Aktif',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: const Text(
          'Atur apakah toko sedang menerima pesanan.',
          style: TextStyle(fontSize: 12),
        ),
        value: _aktif,
        onChanged: (value) {
          setState(() => _aktif = value);
        },
      ),
    ]);
  }

  // =========================================
  // BARIS DETAIL WILAYAH
  // =========================================

  Widget _barisWilayah(String label, String nilai) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          const Text(': '),
          Expanded(
            flex: 6,
            child: Text(
              nilai.isEmpty ? 'Belum tersedia' : nilai,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: nilai.isEmpty ? Colors.grey : const Color(0xFF202923),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // LOKASI DAN ALAMAT TOKO
  // =========================================

  Widget _bagianLokasiToko() {
    final lokasiSudahDipilih = _latitude != null && _longitude != null;

    return _kartuBagian([
      _judulBagian('Lokasi dan Alamat Toko', Icons.location_on_outlined),

      const Text(
        'Tentukan alamat lengkap dan titik lokasi toko agar pembeli dapat menemukan tokomu.',
        style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
      ),

      const SizedBox(height: 16),

      // Tombol pilih wilayah dan GPS
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _bukaPetaLokasi,
          icon: const Icon(Icons.map_outlined),
          label: const Text('Pilih Wilayah dan Lokasi GPS'),
          style: OutlinedButton.styleFrom(
            foregroundColor: warnaUtama,
            side: const BorderSide(color: warnaUtama),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),

      const SizedBox(height: 18),

      // Detail wilayah
      const Text(
        'Wilayah Toko',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),

      const SizedBox(height: 8),

      _barisWilayah('Provinsi', _provinsi),
      _barisWilayah('Kabupaten/Kota', _kabupaten),
      _barisWilayah('Kecamatan', _kecamatan),
      _barisWilayah('Desa/Kelurahan', _desa),
      _barisWilayah('Kode Pos', _kodePos),

      const SizedBox(height: 12),

      // Alamat jalan
      _field(
        label: 'Alamat Jalan / Nomor Rumah',
        controller: _alamatController,
        hint: 'Contoh: Jl. Mawar No. 10, RT 02/RW 03',
        maxLines: 2,
      ),

      const SizedBox(height: 16),

      // Pratinjau alamat otomatis
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5EE),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFC9E6D5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on, color: warnaUtama, size: 19),
                SizedBox(width: 7),
                Text(
                  'Alamat Lengkap Toko',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: warnaUtama,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _alamatController,
              builder: (context, value, child) {
                final alamat = _alamatLengkap;

                return Text(
                  alamat.isEmpty
                      ? 'Alamat akan terbentuk otomatis setelah kamu mengisi alamat jalan dan memilih wilayah.'
                      : alamat,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: Color(0xFF202923),
                  ),
                );
              },
            ),
          ],
        ),
      ),

      const SizedBox(height: 16),

      // Koordinat GPS
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: warnaBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Titik Koordinat GPS',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (lokasiSudahDipilih) ...[
              Text(
                'Latitude: $_latitude',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                'Longitude: $_longitude',
                style: const TextStyle(fontSize: 12),
              ),
            ] else
              const Text(
                'Lokasi GPS belum dipilih.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
          ],
        ),
      ),

      const SizedBox(height: 12),

      // Pengaturan lokasi publik
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: warnaUtama,
        title: const Text(
          'Tampilkan lokasi kepada pembeli',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: const Text(
          'Izinkan pembeli melihat lokasi toko.',
          style: TextStyle(fontSize: 12),
        ),
        value: _locationPublic,
        onChanged: (value) {
          setState(() => _locationPublic = value);
        },
      ),
    ]);
  }

  // =========================================
  // TAMPILAN UTAMA
  // =========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaBackground,

      appBar: AppBar(
        title: const Text(
          'Informasi Toko',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: warnaUtama,
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      body: _sedangMemuat
          ? const Center(child: CircularProgressIndicator(color: warnaUtama))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _bagianInformasiDasar(),

                  const SizedBox(height: 16),

                  _bagianLokasiToko(),

                  const SizedBox(height: 16),

                  _bagianJamOperasional(),

                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _sedangDisimpan ? null : _simpanInformasiToko,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: warnaUtama,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: warnaUtama.withValues(
                          alpha: 0.5,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _sedangDisimpan
                          ? const SizedBox(
                              height: 21,
                              width: 21,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Simpan Informasi Toko',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}
