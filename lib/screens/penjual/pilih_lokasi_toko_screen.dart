import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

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
  static const Color warnaHijau = Color(0xFF006B42);

  final MapController _mapController = MapController();

  LatLng _lokasiTerpilih = const LatLng(-7.5, 110.0);

  bool _sedangMengambilLokasi = false;
  bool _petaSiap = false;

  @override
  void initState() {
    super.initState();

    if (widget.latitudeAwal != null && widget.longitudeAwal != null) {
      _lokasiTerpilih = LatLng(widget.latitudeAwal!, widget.longitudeAwal!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (widget.latitudeAwal == null || widget.longitudeAwal == null)) {
        _ambilLokasiGPS();
      }
    });
  }

  // Mengambil lokasi GPS perangkat.
  Future<void> _ambilLokasiGPS() async {
    if (_sedangMengambilLokasi) return;

    setState(() {
      _sedangMengambilLokasi = true;
    });

    try {
      final layananAktif = await Geolocator.isLocationServiceEnabled();

      if (!layananAktif) {
        throw Exception('Aktifkan GPS atau layanan lokasi perangkat.');
      }

      LocationPermission izin = await Geolocator.checkPermission();

      if (izin == LocationPermission.denied) {
        izin = await Geolocator.requestPermission();
      }

      if (izin == LocationPermission.denied) {
        throw Exception('Izin lokasi belum diberikan.');
      }

      if (izin == LocationPermission.deniedForever) {
        throw Exception(
          'Izin lokasi ditolak permanen. '
          'Aktifkan melalui pengaturan aplikasi.',
        );
      }

      final posisi = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;

      final lokasiGPS = LatLng(posisi.latitude, posisi.longitude);

      setState(() {
        _lokasiTerpilih = lokasiGPS;
      });

      if (_petaSiap) {
        _mapController.move(lokasiGPS, 16);
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sedangMengambilLokasi = false;
        });
      }
    }
  }

  // Mengirim koordinat kembali ke halaman Informasi Toko.
  void _gunakanLokasi() {
    final latitude = _lokasiTerpilih.latitude;
    final longitude = _lokasiTerpilih.longitude;

    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Koordinat lokasi tidak valid.')),
      );
      return;
    }

    Navigator.of(context).pop({'latitude': latitude, 'longitude': longitude});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        title: const Text(
          'Pilih Lokasi Toko',
          style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _lokasiTerpilih,
                    initialZoom: 13,
                    onMapReady: () {
                      _petaSiap = true;
                    },
                    onPositionChanged: (camera, hasGesture) {
                      if (!hasGesture || !mounted) return;

                      _lokasiTerpilih = camera.center;

                      setState(() {});
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.edmanagement',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _lokasiTerpilih,
                          width: 50,
                          height: 50,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 45,
                          ),
                        ),
                      ],
                    ),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),

                // Tombol mengambil lokasi GPS.
                Positioned(
                  right: 16,
                  bottom: 25,
                  child: FloatingActionButton(
                    heroTag: 'lokasiGPS',
                    backgroundColor: Colors.white,
                    foregroundColor: warnaHijau,
                    onPressed: _sedangMengambilLokasi ? null : _ambilLokasiGPS,
                    child: _sedangMengambilLokasi
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),

          // Informasi titik lokasi yang dipilih.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tentukan titik lokasi toko',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Geser peta sampai penanda berada tepat '
                  'di lokasi toko kamu.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 12),

                Text(
                  'Latitude: '
                  '${_lokasiTerpilih.latitude.toStringAsFixed(6)}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  'Longitude: '
                  '${_lokasiTerpilih.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(fontSize: 12),
                ),

                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _gunakanLokasi,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warnaHijau,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Gunakan Lokasi Ini',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
