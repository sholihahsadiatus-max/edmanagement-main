import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class KomisiSayaScreen extends StatefulWidget {
  const KomisiSayaScreen({super.key});

  @override
  State<KomisiSayaScreen> createState() => _KomisiSayaScreenState();
}

class _KomisiSayaScreenState extends State<KomisiSayaScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _komisi = [];
  bool _loading = true;
  String? _error;

  double get _totalKomisi {
    return _komisi.fold(
      0,
      (total, item) =>
          total + (double.tryParse('${item['commission_amount']}') ?? 0),
    );
  }

  double get _belumDisetor {
    return _komisi
        .where((item) => item['status'] == 'unpaid')
        .fold(
          0,
          (total, item) =>
              total + (double.tryParse('${item['commission_amount']}') ?? 0),
        );
  }

  double get _sudahDisetor {
    return _komisi
        .where((item) => item['status'] == 'paid')
        .fold(
          0,
          (total, item) =>
              total + (double.tryParse('${item['commission_amount']}') ?? 0),
        );
  }

  @override
  void initState() {
    super.initState();
    _muatKomisi();
  }

  Future<void> _muatKomisi() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      final data = await supabase
          .from('seller_commissions')
          .select(
            'id, order_id, subtotal_amount, commission_rate, '
            'commission_amount, period_month, status, created_at',
          )
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _komisi = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _rupiah(dynamic nilai) {
    final angka = double.tryParse('$nilai') ?? 0;
    final bulat = angka.round().toString();
    final hasil = bulat.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
    return 'Rp$hasil';
  }

  String _tanggal(dynamic nilai) {
    if (nilai == null) return '-';

    final tanggal = DateTime.tryParse('$nilai')?.toLocal();
    if (tanggal == null) return '-';

    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${tanggal.day} ${bulan[tanggal.month - 1]} ${tanggal.year}';
  }

  Widget _kartuRingkasan({
    required String judul,
    required double jumlah,
    required IconData ikon,
    required Color warna,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, color: warna, size: 23),
          const SizedBox(height: 12),
          Text(
            judul,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _rupiah(jumlah),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF263238),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusKomisi(String status) {
    final sudah = status == 'paid';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: sudah
            ? Colors.green.withValues(alpha: 0.10)
            : Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        sudah ? 'Sudah Disetor' : 'Belum Disetor',
        style: TextStyle(
          color: sudah ? Colors.green.shade700 : Colors.orange.shade800,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _kartuKomisi(Map<String, dynamic> item) {
    final status = '${item['status'] ?? 'unpaid'}';
    final subtotal = item['subtotal_amount'];
    final tarif = item['commission_rate'];
    final jumlah = item['commission_amount'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: hijau, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pesanan #${'${item['order_id'] ?? '-'}'.substring(0, 8)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              _statusKomisi(status),
            ],
          ),
          const SizedBox(height: 13),
          _barisDetail('Tanggal', _tanggal(item['created_at'])),
          _barisDetail('Subtotal produk', _rupiah(subtotal)),
          _barisDetail('Tarif komisi', '$tarif%'),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Biaya Layanan',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              Text(
                _rupiah(jumlah),
                style: const TextStyle(
                  color: hijau,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _barisDetail(String judul, String nilai) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            judul,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          Text(
            nilai,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latar,
      body: SafeArea(
        child: RefreshIndicator(
          color: hijau,
          onRefresh: _muatKomisi,
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: hijau))
              : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 120),
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Gagal memuat komisi:\n$_error',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    Center(
                      child: ElevatedButton(
                        onPressed: _muatKomisi,
                        child: const Text('Coba Lagi'),
                      ),
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Biaya Layanan',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF263238),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Pantau biaya layanan dari setiap pesanan COD.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _kartuRingkasan(
                      judul: 'Total Biaya Layanan',
                      jumlah: _totalKomisi,
                      ikon: Icons.account_balance_wallet_outlined,
                      warna: hijau,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _kartuRingkasan(
                            judul: 'Belum Disetor',
                            jumlah: _belumDisetor,
                            ikon: Icons.pending_actions_outlined,
                            warna: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _kartuRingkasan(
                            judul: 'Sudah Disetor',
                            jumlah: _sudahDisetor,
                            ikon: Icons.check_circle_outline,
                            warna: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      'Riwayat Biaya Layanan',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_komisi.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(25),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 45,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Belum ada riwayat komisi.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Komisi akan muncul setelah pesanan COD selesai dan pembayaran dikonfirmasi.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._komisi.map(_kartuKomisi),
                  ],
                ),
        ),
      ),
    );
  }
}
