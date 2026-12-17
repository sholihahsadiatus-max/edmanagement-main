import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_wilayah_indonesia/services/wilayah_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

// =====================================================
// WARNA NAYORA
// =====================================================

const Color warnaHijau = Color(0xFF006B42);
const Color warnaLatar = Color(0xFFF5F7F6);

// =====================================================
// MODEL WILAYAH
// =====================================================

class WilayahItem {
  final String code;
  final String name;

  const WilayahItem({required this.code, required this.name});
}

// =====================================================
// HALAMAN PILIH LOKASI TOKO
// =====================================================

class PilihLokasiTokoScreen extends StatefulWidget {
  final double? latitudeAwal;
  final double? longitudeAwal;

  const PilihLokasiTokoScreen({
    super.key,
    this.latitudeAwal,
    this.longitudeAwal,
  });

  @override
  State<PilihLokasiTokoScreen> createState() => _PilihLokasiTokoScreenState();
}

class _PilihLokasiTokoScreenState extends State<PilihLokasiTokoScreen> {
  final MapController _mapController = MapController();

  // =====================================================
  // DATA WILAYAH
  // =====================================================

  List<WilayahItem> provinsiList = [];
  List<WilayahItem> kotaList = [];
  List<WilayahItem> kecamatanList = [];
  List<WilayahItem> desaList = [];

  WilayahItem? provinsiTerpilih;
  WilayahItem? kotaTerpilih;
  WilayahItem? kecamatanTerpilih;
  WilayahItem? desaTerpilih;

  // =====================================================
  // STATUS LOADING
  // =====================================================

  bool loadingProvinsi = true;
  bool loadingKota = false;
  bool loadingKecamatan = false;
  bool loadingDesa = false;
  bool mencariLokasi = false;
  bool mengambilGPS = false;

  // =====================================================
  // KOORDINAT PETA
  // =====================================================

  late LatLng _posisi;

  double _zoom = 15;

  @override
  void initState() {
    super.initState();

    _posisi = LatLng(
      widget.latitudeAwal ?? -7.5,
      widget.longitudeAwal ?? 110.0,
    );

    _ambilProvinsi();
  }

  // =====================================================
  // PESAN
  // =====================================================

  void _pesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  // =====================================================
  // MEMUAT PROVINSI
  // =====================================================

  Future<void> _ambilProvinsi() async {
    try {
      final data = await WilayahService.getProvinsi();

      if (!mounted) return;

      setState(() {
        provinsiList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();

        loadingProvinsi = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingProvinsi = false;
      });

      _pesan('Gagal mengambil data provinsi: $e');
    }
  }

  // =====================================================
  // MEMILIH PROVINSI
  // =====================================================

  Future<void> _pilihProvinsi(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      provinsiTerpilih = item;

      kotaTerpilih = null;
      kecamatanTerpilih = null;
      desaTerpilih = null;

      kotaList = [];
      kecamatanList = [];
      desaList = [];

      loadingKota = true;
    });

    try {
      final data = await WilayahService.getKabupatenByProvinsi(item.code);

      if (!mounted) return;

      setState(() {
        kotaList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil kabupaten/kota: $e');
    } finally {
      if (mounted) {
        setState(() => loadingKota = false);
      }
    }
  }

  // =====================================================
  // MEMILIH KABUPATEN / KOTA
  // =====================================================

  Future<void> _pilihKota(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      kotaTerpilih = item;

      kecamatanTerpilih = null;
      desaTerpilih = null;

      kecamatanList = [];
      desaList = [];

      loadingKecamatan = true;
    });

    try {
      final data = await WilayahService.getKecamatanByKabupaten(item.code);

      if (!mounted) return;

      setState(() {
        kecamatanList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil kecamatan: $e');
    } finally {
      if (mounted) {
        setState(() => loadingKecamatan = false);
      }
    }
  }

  // =====================================================
  // MEMILIH KECAMATAN
  // =====================================================

  Future<void> _pilihKecamatan(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      kecamatanTerpilih = item;

      desaTerpilih = null;
      desaList = [];

      loadingDesa = true;
    });

    try {
      final data = await WilayahService.getKelurahanByKecamatan(item.code);

      if (!mounted) return;

      setState(() {
        desaList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil desa/kelurahan: $e');
    } finally {
      if (mounted) {
        setState(() => loadingDesa = false);
      }
    }
  }

  // =====================================================
  // MEMILIH DESA DAN MENCARI TITIK PETA
  // =====================================================

  Future<void> _pilihDesa(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      desaTerpilih = item;
      mencariLokasi = true;
    });

    await _cariTitikWilayah();

    if (!mounted) return;

    setState(() {
      mencariLokasi = false;
    });
  }

  // =====================================================
  // MENCARI PERKIRAAN TITIK WILAYAH
  // =====================================================

  Future<void> _cariTitikWilayah() async {
    if (desaTerpilih == null ||
        kecamatanTerpilih == null ||
        kotaTerpilih == null ||
        provinsiTerpilih == null) {
      return;
    }

    try {
      final alamat = [
        desaTerpilih!.name,
        kecamatanTerpilih!.name,
        kotaTerpilih!.name,
        provinsiTerpilih!.name,
        'Indonesia',
      ].join(', ');

      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': alamat,
        'format': 'jsonv2',
        'limit': '1',
      });

      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent': 'NAYORA-Flutter-App/1.0',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Gagal mencari titik wilayah.');
      }

      final hasil = jsonDecode(response.body);

      if (hasil is List && hasil.isNotEmpty) {
        final latitude = double.parse(hasil[0]['lat'].toString());

        final longitude = double.parse(hasil[0]['lon'].toString());

        _pindahkanPeta(LatLng(latitude, longitude), 15);
      } else {
        _pesan(
          'Titik wilayah tidak ditemukan. '
          'Silakan tentukan lokasi melalui peta atau GPS.',
        );
      }
    } catch (e) {
      _pesan(
        'Peta belum dapat diarahkan otomatis. '
        'Kamu tetap bisa menentukan titik secara manual.',
      );
    }
  }

  // =====================================================
  // MENGUBAH POSISI PETA
  // =====================================================

  void _pindahkanPeta(LatLng posisi, double zoom) {
    _posisi = posisi;
    _zoom = zoom;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      try {
        _mapController.move(posisi, zoom);
      } catch (_) {
        // Peta belum siap ditampilkan.
      }
    });
  }

  // =====================================================
  // MENGAMBIL LOKASI GPS
  // =====================================================

  Future<void> _ambilLokasiGPS() async {
    if (desaTerpilih == null) {
      _pesan('Pilih provinsi sampai desa terlebih dahulu.');
      return;
    }

    setState(() => mengambilGPS = true);

    try {
      bool serviceAktif = await Geolocator.isLocationServiceEnabled();

      if (!serviceAktif) {
        throw Exception('Aktifkan layanan lokasi/GPS perangkat.');
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw Exception('Izin lokasi ditolak.');
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Izin lokasi ditolak permanen. '
          'Aktifkan melalui pengaturan perangkat.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      _pindahkanPeta(LatLng(position.latitude, position.longitude), 17);

      _pesan('Lokasi GPS berhasil ditemukan.');
    } catch (e) {
      _pesan('Gagal mengambil lokasi GPS: $e');
    } finally {
      if (mounted) {
        setState(() => mengambilGPS = false);
      }
    }
  }

  // =====================================================
  // DROPDOWN WILAYAH
  // =====================================================

  Widget _dropdown({
    required String label,
    required List<WilayahItem> items,
    required WilayahItem? value,
    required ValueChanged<WilayahItem?>? onChanged,
    bool loading = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<WilayahItem>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        hint: Text(loading ? 'Memuat data...' : 'Pilih $label'),
        items: items.map((item) {
          return DropdownMenuItem<WilayahItem>(
            value: item,
            child: Text(item.name, overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: loading ? null : onChanged,
      ),
    );
  }

  // =====================================================
  // FORM WILAYAH
  // =====================================================

  Widget _bagianWilayah() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Alamat Wilayah Toko',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih wilayah sesuai alamat toko kamu.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 18),

          _dropdown(
            label: 'Provinsi',
            items: provinsiList,
            value: provinsiTerpilih,
            onChanged: _pilihProvinsi,
            loading: loadingProvinsi,
          ),

          _dropdown(
            label: 'Kabupaten / Kota',
            items: kotaList,
            value: kotaTerpilih,
            onChanged: provinsiTerpilih == null ? null : _pilihKota,
            loading: loadingKota,
          ),

          _dropdown(
            label: 'Kecamatan',
            items: kecamatanList,
            value: kecamatanTerpilih,
            onChanged: kotaTerpilih == null ? null : _pilihKecamatan,
            loading: loadingKecamatan,
          ),

          _dropdown(
            label: 'Desa / Kelurahan',
            items: desaList,
            value: desaTerpilih,
            onChanged: kecamatanTerpilih == null ? null : _pilihDesa,
            loading: loadingDesa,
          ),
        ],
      ),
    );
  }

  // =====================================================
  // PETA LOKASI
  // =====================================================

  Widget _bagianPeta() {
    final wilayahLengkap = desaTerpilih != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black..withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.map_outlined, color: warnaHijau),
              SizedBox(width: 8),
              Text(
                'Titik Lokasi Toko',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            'Tentukan titik lokasi toko dengan menggeser peta '
            'hingga pin berada tepat di lokasi toko.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 16),

          if (!wilayahLengkap)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: warnaLatar,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: warnaHijau),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pilih provinsi sampai desa terlebih dahulu '
                      'untuk menentukan titik lokasi toko.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            if (mencariLokasi)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  color: warnaHijau,
                  backgroundColor: warnaLatar,
                ),
              ),

            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 320,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _posisi,
                        initialZoom: _zoom,
                        minZoom: 5,
                        maxZoom: 19,
                        onPositionChanged: (camera, hasGesture) {
                          _posisi = camera.center;
                          _zoom = camera.zoom;
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
                          userAgentPackageName: 'com.nayora.marketplace',
                        ),

                        RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution(
                              '© OpenStreetMap contributors',
                            ),
                            TextSourceAttribution('© CARTO'),
                          ],
                        ),
                      ],
                    ),

                    // PIN LOKASI TOKO DI TENGAH PETA
                    const IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 35),
                          child: Icon(
                            Icons.location_on,
                            color: warnaHijau,
                            size: 48,
                            shadows: [
                              Shadow(
                                color: Colors.black26,
                                blurRadius: 5,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // TOMBOL ZOOM DAN GPS
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Column(
                        children: [
                          _tombolKontrolPeta(
                            icon: Icons.add,
                            onPressed: () {
                              _zoom = (_zoom + 1).clamp(5.0, 19.0);
                              _mapController.move(_posisi, _zoom);
                            },
                          ),

                          const SizedBox(height: 8),

                          _tombolKontrolPeta(
                            icon: Icons.remove,
                            onPressed: () {
                              _zoom = (_zoom - 1).clamp(5.0, 19.0);
                              _mapController.move(_posisi, _zoom);
                            },
                          ),

                          const SizedBox(height: 8),

                          _tombolKontrolPeta(
                            icon: Icons.my_location,
                            onPressed: mengambilGPS ? null : _ambilLokasiGPS,
                          ),
                        ],
                      ),
                    ),

                    // PETUNJUK PIN
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white..withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.touch_app, size: 14, color: warnaHijau),
                            SizedBox(width: 5),
                            Text(
                              'Geser untuk menentukan lokasi',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    if (mengambilGPS)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black..withValues(alpha: 0.12),
                          child: const Center(
                            child: CircularProgressIndicator(color: warnaHijau),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF4EF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: warnaHijau..withValues(alpha: 0.26)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on, color: warnaHijau, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Koordinat Lokasi Toko',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: warnaHijau,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Latitude: ${_posisi.latitude.toStringAsFixed(6)}\n'
                          'Longitude: ${_posisi.longitude.toStringAsFixed(6)}',
                          style: const TextStyle(fontSize: 12, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kembali ke lokasi GPS',
                    onPressed: mengambilGPS ? null : _ambilLokasiGPS,
                    icon: const Icon(Icons.gps_fixed, color: warnaHijau),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // KONTROL PETA
  Widget _tombolKontrolPeta({
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return Material(
      color: Colors.white,
      elevation: 3,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: warnaHijau, size: 21),
        ),
      ),
    );
  }

  // =====================================================
  // MENYIMPAN LOKASI
  // =====================================================

  void _simpanLokasi() {
    if (provinsiTerpilih == null ||
        kotaTerpilih == null ||
        kecamatanTerpilih == null ||
        desaTerpilih == null) {
      _pesan('Pilih provinsi sampai desa terlebih dahulu.');
      return;
    }

    Navigator.pop(context, {
      'latitude': _posisi.latitude,
      'longitude': _posisi.longitude,

      'provinsi': provinsiTerpilih!.name,
      'kabupaten': kotaTerpilih!.name,
      'kecamatan': kecamatanTerpilih!.name,
      'desa': desaTerpilih!.name,

      'provinsi_code': provinsiTerpilih!.code,
      'kabupaten_code': kotaTerpilih!.code,
      'kecamatan_code': kecamatanTerpilih!.code,
      'desa_code': desaTerpilih!.code,

      'kode_pos': '',
      'alamat_jalan': '',
    });
  }

  // =====================================================
  // TAMPILAN UTAMA
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatar,

      appBar: AppBar(
        title: const Text('Pilih Lokasi Toko'),
        backgroundColor: warnaHijau,
        foregroundColor: Colors.white,
      ),

      body: loadingProvinsi
          ? const Center(child: CircularProgressIndicator(color: warnaHijau))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _bagianWilayah(),

                const SizedBox(height: 16),

                _bagianPeta(),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: desaTerpilih == null ? null : _simpanLokasi,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text(
                      'Simpan Lokasi Toko',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warnaHijau,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade400,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
    );
  }
}
