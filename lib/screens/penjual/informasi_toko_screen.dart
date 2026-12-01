import 'package:flutter/material.dart';
import 'package:edmanagement/providers/informasi_toko_provider.dart';
import 'package:edmanagement/screens/penjual/pilih_lokasi_toko_screen.dart';

class InformasiTokoScreen extends StatefulWidget {
  const InformasiTokoScreen({super.key});

  @override
  State<InformasiTokoScreen> createState() => _InformasiTokoScreenState();
}

class _InformasiTokoScreenState extends State<InformasiTokoScreen> {
  static const Color primaryColor = Color(0xFF006B42);

  final InformasiTokoService _tokoService = InformasiTokoService();

  final _formKey = GlobalKey<FormState>();

  final TextEditingController _kategoriController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();

  TimeOfDay? _jamBuka;
  TimeOfDay? _jamTutup;

  bool _aktif = true;
  bool _sedangMemuat = true;
  bool _sedangDisimpan = false;

  // Koordinat lokasi toko.
  double? _latitude;
  double? _longitude;

  // Izin menampilkan lokasi kepada pembeli.
  bool _locationPublic = false;

  @override
  void initState() {
    super.initState();
    _ambilInformasiToko();
    _ambilLokasiToko();
  }

  @override
  void dispose() {
    _kategoriController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  // Mengambil informasi operasional toko.
  Future<void> _ambilInformasiToko() async {
    try {
      final data = await _tokoService.ambilTokoSaya();

      if (!mounted) return;

      if (data != null) {
        setState(() {
          _kategoriController.text = data['kategori'] ?? '';
          _alamatController.text = data['alamat'] ?? '';
          _jamBuka = _parseJam(data['jam_buka']);
          _jamTutup = _parseJam(data['jam_tutup']);
          _aktif = data['aktif'] ?? true;
        });
      }
    } catch (e) {
      _pesan('Gagal mengambil informasi toko: $e');
    } finally {
      if (mounted) {
        setState(() {
          _sedangMemuat = false;
        });
      }
    }
  }

  // Mengambil lokasi toko yang tersimpan di Supabase.
  Future<void> _ambilLokasiToko() async {
    try {
      final data = await _tokoService.ambilLokasiToko();

      if (!mounted) return;

      if (data != null) {
        setState(() {
          _latitude = (data['latitude'] as num?)?.toDouble();
          _longitude = (data['longitude'] as num?)?.toDouble();
          _locationPublic = data['location_public'] as bool? ?? false;
        });
      }
    } catch (e) {
      _pesan('Gagal mengambil lokasi toko: $e');
    }
  }

  // Membuka halaman peta untuk memilih lokasi toko.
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

    if (hasil == null || !mounted) return;

    final latitude = hasil['latitude'];
    final longitude = hasil['longitude'];

    if (latitude == null || longitude == null) {
      _pesan('Lokasi belum berhasil dipilih.');
      return;
    }

    setState(() {
      _latitude = (latitude as num).toDouble();
      _longitude = (longitude as num).toDouble();
    });

    _pesan('Lokasi toko berhasil dipilih. Silakan tekan Simpan.');
  }

  TimeOfDay? _parseJam(String? value) {
    if (value == null || value.isEmpty) return null;

    try {
      final bagian = value.split(':');

      return TimeOfDay(
        hour: int.parse(bagian[0]),
        minute: int.parse(bagian[1]),
      );
    } catch (_) {
      return null;
    }
  }

  String _formatJam(TimeOfDay? time) {
    if (time == null) return '';

    final jam = time.hour.toString().padLeft(2, '0');
    final menit = time.minute.toString().padLeft(2, '0');

    return '$jam:$menit';
  }

  Future<void> _pilihJam({required bool jamBuka}) async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: jamBuka
          ? (_jamBuka ?? const TimeOfDay(hour: 8, minute: 0))
          : (_jamTutup ?? const TimeOfDay(hour: 17, minute: 0)),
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

  // Menyimpan informasi operasional dan lokasi toko.
  Future<void> _simpanInformasiToko() async {
    if (!_formKey.currentState!.validate()) return;

    if (_jamBuka == null || _jamTutup == null) {
      _pesan('Silakan tentukan jam buka dan jam tutup.');
      return;
    }

    if (_latitude == null || _longitude == null) {
      _pesan('Silakan pilih lokasi toko terlebih dahulu.');
      return;
    }

    setState(() {
      _sedangDisimpan = true;
    });

    try {
      // 1. Simpan informasi operasional ke tabel informasi_toko.
      await _tokoService.simpanInformasiToko(
        kategori: _kategoriController.text.trim(),
        alamat: _alamatController.text.trim(),
        jamBuka: _formatJam(_jamBuka),
        jamTutup: _formatJam(_jamTutup),
        aktif: _aktif,
      );

      // 2. Simpan koordinat dan izin publikasi ke store_settings.
      await _tokoService.simpanLokasiToko(
        latitude: _latitude!,
        longitude: _longitude!,
        locationPublic: _locationPublic,
      );

      if (!mounted) return;

      // 3. Ambil kembali lokasi dari Supabase untuk memastikan data tersimpan.
      final dataLokasi = await _tokoService.ambilLokasiToko();

      if (!mounted) return;

      if (dataLokasi == null ||
          dataLokasi['latitude'] == null ||
          dataLokasi['longitude'] == null) {
        throw Exception('Lokasi belum berhasil dibaca kembali dari Supabase.');
      }

      setState(() {
        _latitude = (dataLokasi['latitude'] as num).toDouble();
        _longitude = (dataLokasi['longitude'] as num).toDouble();
        _locationPublic = dataLokasi['location_public'] as bool? ?? false;
      });

      _pesan('Informasi dan lokasi toko berhasil disimpan.');
    } catch (e) {
      if (!mounted) return;

      _pesan('Gagal menyimpan informasi toko: $e');
    } finally {
      if (mounted) {
        setState(() {
          _sedangDisimpan = false;
        });
      }
    }
  }

  void _pesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return '$label harus diisi';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: primaryColor),
            filled: true,
            fillColor: const Color(0xFFF7F9F8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: primaryColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pilihanJam({
    required String label,
    required TimeOfDay? waktu,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F9F8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0E0E0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.access_time, color: primaryColor, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    waktu == null ? 'Pilih jam' : waktu.format(context),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bagianLokasiToko() {
    final lokasiSudahDipilih = _latitude != null && _longitude != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.map_outlined, color: primaryColor),
              SizedBox(width: 8),
              Text(
                'Lokasi Toko',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            lokasiSudahDipilih
                ? 'Koordinat lokasi toko sudah dipilih.'
                : 'Kamu belum menentukan lokasi toko.',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          if (lokasiSudahDipilih) ...[
            const SizedBox(height: 8),
            Text(
              'Latitude: ${_latitude!.toStringAsFixed(6)}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Longitude: ${_longitude!.toStringAsFixed(6)}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _bukaPetaLokasi,
              icon: const Icon(Icons.location_searching),
              label: const Text('Pilih Lokasi di Peta'),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                side: const BorderSide(color: primaryColor),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Tampilkan lokasi kepada pembeli',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Pembeli dapat melihat lokasi toko melalui NAYORA Maps.',
              style: TextStyle(fontSize: 11),
            ),
            activeThumbColor: primaryColor,
            value: _locationPublic,
            onChanged: (value) {
              setState(() {
                _locationPublic = value;
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_sedangMemuat) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: primaryColor)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Informasi Toko',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF5F7F6),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(
              label: 'Kategori Toko',
              hint: 'Contoh: Makanan, Minuman, Kerajinan',
              controller: _kategoriController,
              icon: Icons.category_outlined,
            ),
            const SizedBox(height: 18),

            _field(
              label: 'Alamat Toko',
              hint: 'Masukkan alamat lengkap toko',
              controller: _alamatController,
              icon: Icons.location_on_outlined,
              maxLines: 3,
            ),
            const SizedBox(height: 18),

            _bagianLokasiToko(),
            const SizedBox(height: 24),

            const Text(
              'Jam Operasional',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                _pilihanJam(
                  label: 'Jam Buka',
                  waktu: _jamBuka,
                  onTap: () => _pilihJam(jamBuka: true),
                ),
                const SizedBox(width: 12),
                _pilihanJam(
                  label: 'Jam Tutup',
                  waktu: _jamTutup,
                  onTap: () => _pilihJam(jamBuka: false),
                ),
              ],
            ),
            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Toko Sedang Aktif',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Atur apakah toko sedang beroperasi.',
                style: TextStyle(fontSize: 12),
              ),
              activeThumbColor: primaryColor,
              value: _aktif,
              onChanged: (value) {
                setState(() {
                  _aktif = value;
                });
              },
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _sedangDisimpan ? null : _simpanInformasiToko,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _sedangDisimpan
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Simpan Informasi Toko',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
