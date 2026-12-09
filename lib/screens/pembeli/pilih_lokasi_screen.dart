import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PilihLokasiScreen extends StatefulWidget {
  const PilihLokasiScreen({super.key});

  @override
  State<PilihLokasiScreen> createState() => _PilihLokasiScreenState();
}

class _PilihLokasiScreenState extends State<PilihLokasiScreen> {
  static const Color primaryColor = Color(0xFF006B42);
  static const Color backgroundColor = Color(0xFFF5F7F6);
  static const Color coralColor = Color(0xFFE2725B);

  final SupabaseClient _supabase = Supabase.instance.client;
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  // Posisi awal peta Indonesia jika pengguna belum memiliki lokasi tersimpan.
  static const LatLng _lokasiAwal = LatLng(-2.5, 118.0);

  LatLng _titikTerpilih = _lokasiAwal;

  String _alamatTerpilih = '';
  String? _pesanError;

  List<Map<String, dynamic>> _hasilPencarian = [];

  bool _isLoading = true;
  bool _isSearching = false;
  bool _isMencariAlamat = false;
  bool _isSaving = false;
  bool _sudahMemilihTitik = false;
  bool _petaSiap = false;

  DateTime? _permintaanTerakhir;

  @override
  void initState() {
    super.initState();
    _muatLokasiTersimpan();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Memberi jeda agar permintaan ke Nominatim tidak terlalu sering.
  Future<void> _jedaPermintaanLokasi() async {
    if (_permintaanTerakhir != null) {
      final selisih = DateTime.now()
          .difference(_permintaanTerakhir!)
          .inMilliseconds;

      if (selisih < 1100) {
        await Future.delayed(Duration(milliseconds: 1100 - selisih));
      }
    }

    _permintaanTerakhir = DateTime.now();
  }

  // Mengambil lokasi rumah yang sebelumnya tersimpan di profiles.
  Future<void> _muatLokasiTersimpan() async {
    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      final data = await _supabase
          .from('profiles')
          .select('alamat, latitude, longitude')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null) {
        final latitude = data['latitude'];
        final longitude = data['longitude'];

        if (latitude != null && longitude != null) {
          final lat = double.tryParse(latitude.toString());
          final lng = double.tryParse(longitude.toString());

          if (lat != null &&
              lng != null &&
              lat >= -90 &&
              lat <= 90 &&
              lng >= -180 &&
              lng <= 180) {
            _titikTerpilih = LatLng(lat, lng);
            _sudahMemilihTitik = true;

            _alamatTerpilih = data['alamat']?.toString() ?? '';
            _searchController.text = _alamatTerpilih;
          }
        }
      }
    } catch (e) {
      _pesanError = 'Gagal memuat lokasi: $e';
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (_petaSiap && _sudahMemilihTitik) {
          _mapController.move(_titikTerpilih, 16);
        }
      }
    }
  }

  // Mencari alamat berdasarkan teks yang dimasukkan pengguna.
  Future<void> _cariAlamat() async {
    final kataKunci = _searchController.text.trim();

    if (kataKunci.isEmpty) {
      _tampilkanPesan('Masukkan nama jalan atau daerah terlebih dahulu.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSearching = true;
      _pesanError = null;
      _hasilPencarian = [];
    });

    try {
      await _jedaPermintaanLokasi();

      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': kataKunci,
        'countrycodes': 'id',
        'limit': '5',
        'addressdetails': '1',
        'accept-language': 'id',
      });

      final response = await http
          .get(uri, headers: {'User-Agent': 'NAYORA-Flutter-App/1.0'})
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Layanan pencarian alamat sedang bermasalah.');
      }

      final List<dynamic> data = jsonDecode(response.body);

      if (data.isEmpty) {
        _tampilkanPesan(
          'Alamat tidak ditemukan. Coba gunakan nama desa atau kecamatan.',
        );
        return;
      }

      if (!mounted) return;

      setState(() {
        _hasilPencarian = data.whereType<Map<String, dynamic>>().toList();
      });
    } catch (e) {
      _tampilkanPesan('Gagal mencari alamat. Periksa koneksi internet.');
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  // Memilih salah satu hasil pencarian dan memindahkan peta.
  void _pilihHasilPencarian(Map<String, dynamic> hasil) {
    final lat = double.tryParse(hasil['lat']?.toString() ?? '');
    final lng = double.tryParse(hasil['lon']?.toString() ?? '');

    if (lat == null || lng == null) {
      _tampilkanPesan('Koordinat alamat tidak tersedia.');
      return;
    }

    final titik = LatLng(lat, lng);
    final namaAlamat = hasil['display_name']?.toString() ?? '';

    setState(() {
      _titikTerpilih = titik;
      _alamatTerpilih = namaAlamat;
      _sudahMemilihTitik = true;
      _hasilPencarian = [];
      _pesanError = null;
      _searchController.text = namaAlamat;
    });

    if (_petaSiap) {
      _mapController.move(titik, 17);
    }

    FocusScope.of(context).unfocus();
  }

  // Ketika pengguna mengetuk peta, ambil nama alamat berdasarkan koordinat.
  Future<void> _pilihTitikPeta(LatLng titik) async {
    setState(() {
      _titikTerpilih = titik;
      _sudahMemilihTitik = true;
      _isMencariAlamat = true;
      _pesanError = null;
    });

    await _ambilNamaAlamat(titik);
  }

  // Mengubah koordinat menjadi nama alamat menggunakan reverse geocoding.
  Future<void> _ambilNamaAlamat(LatLng titik) async {
    try {
      await _jedaPermintaanLokasi();

      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': titik.latitude.toString(),
        'lon': titik.longitude.toString(),
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'id',
      });

      final response = await http
          .get(uri, headers: {'User-Agent': 'NAYORA-Flutter-App/1.0'})
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Gagal mengambil nama alamat.');
      }

      final data = jsonDecode(response.body);
      final namaAlamat = data['display_name']?.toString() ?? '';

      if (!mounted) return;

      setState(() {
        _alamatTerpilih = namaAlamat.isNotEmpty
            ? namaAlamat
            : 'Alamat tidak ditemukan untuk titik ini';

        _searchController.text = namaAlamat;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _alamatTerpilih = 'Nama alamat tidak dapat ditemukan';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isMencariAlamat = false;
        });
      }
    }
  }

  // Menyimpan alamat dan koordinat rumah ke tabel profiles.
  Future<void> _simpanLokasi() async {
    if (!_sudahMemilihTitik) {
      _tampilkanPesan('Silakan cari alamat dan pilih titik pada peta.');
      return;
    }

    if (_alamatTerpilih.isEmpty ||
        _alamatTerpilih == 'Nama alamat tidak dapat ditemukan' ||
        _alamatTerpilih == 'Alamat tidak ditemukan untuk titik ini') {
      _tampilkanPesan(
        'Nama alamat belum tersedia. Pilih kembali titik pada peta.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      await _supabase
          .from('profiles')
          .update({
            'alamat': _alamatTerpilih,
            'latitude': _titikTerpilih.latitude,
            'longitude': _titikTerpilih.longitude,
          })
          .eq('id', user.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lokasi rumah berhasil disimpan.'),
          backgroundColor: primaryColor,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      _tampilkanPesan('Gagal menyimpan lokasi: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Menampilkan pesan melalui SnackBar.
  void _tampilkanPesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), backgroundColor: Colors.red.shade700),
    );
  }

  String get _latitudeText => _titikTerpilih.latitude.toStringAsFixed(6);

  String get _longitudeText => _titikTerpilih.longitude.toStringAsFixed(6);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Pilih Lokasi Rumah',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: false,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : Column(
              children: [
                // Menampilkan pesan error jika lokasi gagal dimuat.
                if (_pesanError != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: Colors.red.shade700,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _pesanError!,
                            style: TextStyle(
                              color: Colors.red.shade700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _pesanError = null;
                            });
                          },
                          icon: const Icon(Icons.close, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),

                _buildSearchSection(),
                Expanded(child: _buildMap()),
                _buildLocationPanel(),
              ],
            ),
    );
  }

  // Kolom pencarian alamat dan daftar hasil pencarian.
  Widget _buildSearchSection() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cari alamat rumah',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF26332D),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Masukkan nama jalan, desa, kecamatan, atau kota.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _cariAlamat(),
                  decoration: InputDecoration(
                    hintText: 'Contoh: Bangil, Pasuruan',
                    hintStyle: const TextStyle(fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: primaryColor),
                    filled: true,
                    fillColor: backgroundColor,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSearching ? null : _cariAlamat,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: _isSearching
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Cari',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
          if (_hasilPencarian.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Pilih alamat yang sesuai:',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 170),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _hasilPencarian.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final hasil = _hasilPencarian[index];
                  final nama = hasil['display_name']?.toString() ?? '';

                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.location_on_outlined,
                      color: coralColor,
                    ),
                    title: Text(
                      nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: Colors.grey,
                    ),
                    onTap: () => _pilihHasilPencarian(hasil),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Tampilan peta OpenStreetMap.
  Widget _buildMap() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _lokasiAwal,
            initialZoom: 4.5,
            minZoom: 3,
            maxZoom: 19,
            onMapReady: () {
              _petaSiap = true;

              if (_sudahMemilihTitik) {
                _mapController.move(_titikTerpilih, 16);
              }
            },
            onTap: (tapPosition, point) {
              _pilihTitikPeta(point);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.nayora.app',
            ),
            if (_sudahMemilihTitik)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _titikTerpilih,
                    width: 55,
                    height: 65,
                    child: const Icon(
                      Icons.location_on,
                      color: coralColor,
                      size: 50,
                    ),
                  ),
                ],
              ),
          ],
        ),

        // Petunjuk pengguna.
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Row(
              children: [
                Icon(Icons.touch_app, color: primaryColor, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ketuk peta untuk menentukan titik lokasi rumah.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Tombol untuk memusatkan peta pada titik yang dipilih.
        Positioned(
          right: 14,
          bottom: 18,
          child: FloatingActionButton.small(
            heroTag: 'pusatkanLokasiRumah',
            backgroundColor: Colors.white,
            foregroundColor: primaryColor,
            onPressed: () {
              if (_sudahMemilihTitik && _petaSiap) {
                _mapController.move(_titikTerpilih, 17);
              }
            },
            child: const Icon(Icons.my_location),
          ),
        ),

        const Positioned(
          left: 8,
          bottom: 4,
          child: Text(
            '© OpenStreetMap contributors',
            style: TextStyle(
              fontSize: 9,
              color: Colors.black87,
              backgroundColor: Colors.white70,
            ),
          ),
        ),
      ],
    );
  }

  // Panel informasi alamat dan koordinat.
  Widget _buildLocationPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: primaryColor, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Lokasi Rumah Saya',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (_sudahMemilihTitik)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F4EC),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Titik dipilih',
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Nama alamat.
          const Text(
            'Nama Alamat',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 5),
          if (_isMencariAlamat)
            const Row(
              children: [
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: primaryColor,
                  ),
                ),
                SizedBox(width: 8),
                Text('Mencari nama alamat...', style: TextStyle(fontSize: 12)),
              ],
            )
          else
            Text(
              _alamatTerpilih.isEmpty
                  ? 'Belum ada alamat yang dipilih'
                  : _alamatTerpilih,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: _alamatTerpilih.isEmpty
                    ? Colors.grey
                    : const Color(0xFF26332D),
                fontWeight: FontWeight.w500,
              ),
            ),

          const SizedBox(height: 12),

          // Koordinat.
          const Text(
            'Koordinat Lokasi',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: _buildCoordinateItem(
                  'Latitude',
                  _sudahMemilihTitik ? _latitudeText : '-',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildCoordinateItem(
                  'Longitude',
                  _sudahMemilihTitik ? _longitudeText : '-',
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isSaving || _isMencariAlamat || !_sudahMemilihTitik
                  ? null
                  : _simpanLokasi,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                disabledBackgroundColor: Colors.grey.shade300,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Simpan Lokasi',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // Widget untuk menampilkan koordinat.
  Widget _buildCoordinateItem(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 10)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF26332D),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
