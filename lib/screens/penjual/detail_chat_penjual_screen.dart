import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DetailChatPenjualScreen extends StatefulWidget {
  final String chatId;
  final String buyerId;

  const DetailChatPenjualScreen({
    super.key,
    required this.chatId,
    required this.buyerId,
  });

  @override
  State<DetailChatPenjualScreen> createState() =>
      _DetailChatPenjualScreenState();
}

class _DetailChatPenjualScreenState extends State<DetailChatPenjualScreen>
    with WidgetsBindingObserver {
  final supabase = Supabase.instance.client;

  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  static const Color warnaUtama = Color(0xFF075E54);
  static const Color warnaLatar = Color(0xFFEFEAE2);
  static const Color warnaPesanSaya = Color(0xFFD9FDD3);
  static const Color warnaPesanPembeli = Colors.white;

  bool _isSending = false;
  bool _isValidating = true;
  bool _isValidRoom = false;
  bool _sedangDiHalamanChat = true;

  String? _errorMessage;
  String? _lastMarkedMessageId;

  late Future<Map<String, dynamic>?> _profilPembeliFuture;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _profilPembeliFuture = _ambilProfilPembeli();

    _validasiRoom();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // DETEKSI HALAMAN AKTIF
  // ==========================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _sedangDiHalamanChat = state == AppLifecycleState.resumed;

    if (_sedangDiHalamanChat && _isValidRoom) {
      _tandaiSudahDibaca();
    }
  }

  // ==========================================
  // AMBIL PROFIL PEMBELI
  // ==========================================

  Future<Map<String, dynamic>?> _ambilProfilPembeli() async {
    try {
      return await supabase
          .from('profiles')
          .select('id, nama, foto_profil')
          .eq('id', widget.buyerId)
          .maybeSingle();
    } catch (e) {
      debugPrint('GAGAL MENGAMBIL PROFIL PEMBELI: $e');
      return null;
    }
  }

  String _ambilNamaPembeli(Map<String, dynamic>? profil) {
    final nama = profil?['nama']?.toString().trim() ?? '';
    return nama.isNotEmpty ? nama : 'Pembeli';
  }

  String _ambilFotoProfil(Map<String, dynamic>? profil) {
    final foto = profil?['foto_profil']?.toString().trim() ?? '';

    if (foto.startsWith('https://') || foto.startsWith('http://')) {
      return foto;
    }

    return '';
  }

  Widget _buildFotoPengganti() {
    return Container(
      width: 43,
      height: 43,
      decoration: const BoxDecoration(
        color: Color(0xFFE8F1EC),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.person, color: warnaUtama, size: 27),
    );
  }

  Widget _buildFotoProfil(String fotoUrl) {
    if (fotoUrl.isEmpty) return _buildFotoPengganti();

    return ClipOval(
      child: Image.network(
        fotoUrl,
        width: 43,
        height: 43,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _buildFotoPengganti();
        },
      ),
    );
  }

  // ==========================================
  // HEADER PEMBELI
  // ==========================================

  Widget _buildHeaderPembeli() {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profilPembeliFuture,
      builder: (context, snapshot) {
        final profil = snapshot.data;

        return Row(
          children: [
            _buildFotoProfil(_ambilFotoProfil(profil)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _ambilNamaPembeli(profil),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Pembeli NAYORA',
                    style: TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // VALIDASI ROOM CHAT
  // ==========================================

  Future<void> _validasiRoom() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      final data = await supabase
          .from('chats')
          .select('id, buyer_id, seller_id')
          .eq('id', widget.chatId)
          .eq('seller_id', user.id)
          .eq('buyer_id', widget.buyerId)
          .maybeSingle();

      if (data == null) {
        throw Exception(
          'Room chat tidak ditemukan atau bukan milik akun penjual ini.',
        );
      }

      if (!mounted) return;

      setState(() {
        _isValidRoom = true;
        _isValidating = false;
        _errorMessage = null;
      });

      // Saat halaman dibuka, langsung tandai sudah dibaca.
      await _tandaiSudahDibaca();
    } catch (e) {
      debugPrint('VALIDASI ROOM ERROR: $e');

      if (!mounted) return;

      setState(() {
        _isValidRoom = false;
        _isValidating = false;
        _errorMessage = e.toString();
      });
    }
  }

  // ==========================================
  // TANDAI CHAT SUDAH DIBACA
  // ==========================================

  Future<void> _tandaiSudahDibaca() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null || !_isValidRoom || !_sedangDiHalamanChat) {
        return;
      }

      await supabase
          .from('chats')
          .update({
            'seller_last_read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', widget.chatId)
          .eq('seller_id', user.id);
    } catch (e) {
      debugPrint('GAGAL MENANDAI CHAT DIBACA: $e');
    }
  }

  // ==========================================
  // PERIKSA PESAN BARU
  // ==========================================

  void _periksaPesanBaru(List<Map<String, dynamic>> messages) {
    if (messages.isEmpty || !_isValidRoom || !_sedangDiHalamanChat) {
      return;
    }

    final lastMessage = messages.last;

    final messageId = lastMessage['id']?.toString();
    final senderId = lastMessage['sender_id']?.toString();
    final currentUserId = supabase.auth.currentUser?.id;

    if (messageId == null || currentUserId == null) return;

    if (senderId != currentUserId && _lastMarkedMessageId != messageId) {
      _lastMarkedMessageId = messageId;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isValidRoom && _sedangDiHalamanChat) {
          _tandaiSudahDibaca();
        }
      });
    }
  }

  // ==========================================
  // FORMAT HARGA
  // ==========================================

  String _formatHarga(dynamic harga) {
    final nilai = double.tryParse(harga?.toString() ?? '0') ?? 0;

    final hasil = nilai
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.');

    return 'Rp$hasil';
  }

  // ==========================================
  // GAMBAR PENGGANTI PRODUK
  // ==========================================

  Widget _gambarPenggantiProduk() {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(9),
      ),
      child: const Icon(
        Icons.shopping_bag_outlined,
        color: Colors.grey,
        size: 30,
      ),
    );
  }

  // ==========================================
  // KARTU PRODUK
  // ==========================================

  Widget _buildKonteksProduk(Map<String, dynamic> message) {
    final productId = message['product_id']?.toString() ?? '';

    if (productId.isEmpty) {
      return const SizedBox.shrink();
    }

    final namaProduk =
        message['product_name']?.toString().trim().isNotEmpty == true
        ? message['product_name'].toString()
        : 'Produk UMKM';

    final fotoProduk = message['product_image']?.toString() ?? '';

    final hargaProduk = message['product_price'];

    final varianProduk = message['product_variant']?.toString() ?? '';

    final deskripsiProduk = message['product_description']?.toString() ?? '';

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 290,
        margin: const EdgeInsets.only(left: 12, right: 12, top: 8, bottom: 3),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8E5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.shopping_bag_outlined, color: warnaUtama, size: 16),
                SizedBox(width: 6),
                Text(
                  'Produk yang ditanyakan',
                  style: TextStyle(
                    color: warnaUtama,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child:
                      fotoProduk.startsWith('http://') ||
                          fotoProduk.startsWith('https://')
                      ? Image.network(
                          fotoProduk,
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _gambarPenggantiProduk();
                          },
                        )
                      : _gambarPenggantiProduk(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        namaProduk,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF26332B),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _formatHarga(hargaProduk),
                        style: const TextStyle(
                          fontSize: 13,
                          color: warnaUtama,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (varianProduk.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Varian: $varianProduk',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (deskripsiProduk.trim().isNotEmpty) ...[
              const SizedBox(height: 9),
              Text(
                deskripsiProduk,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // KIRIM PESAN
  // ==========================================

  Future<void> _kirimPesan() async {
    final pesan = _messageController.text.trim();

    if (pesan.isEmpty || _isSending) return;

    final user = supabase.auth.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login terlebih dahulu.')),
      );
      return;
    }

    if (!_isValidRoom) return;

    setState(() {
      _isSending = true;
    });

    try {
      await supabase.from('messages').insert({
        'chat_id': widget.chatId,
        'sender_id': user.id,
        'message': pesan,
      });

      _messageController.clear();

      _scrollKeBawah();
    } catch (e) {
      debugPrint('KIRIM PESAN ERROR: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim pesan: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // ==========================================
  // SCROLL KE BAWAH
  // ==========================================

  void _scrollKeBawah() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==========================================
  // PARSE TANGGAL
  // ==========================================

  DateTime? _parseTanggal(dynamic waktu) {
    if (waktu == null) return null;

    return DateTime.tryParse(waktu.toString())?.toLocal();
  }

  // ==========================================
  // FORMAT JAM
  // ==========================================

  String _formatWaktu(dynamic waktu) {
    final date = _parseTanggal(waktu);

    if (date == null) return '';

    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');

    return '$jam:$menit';
  }

  // ==========================================
  // FORMAT TANGGAL
  // ==========================================

  String _formatTanggal(DateTime tanggal) {
    const namaHari = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];

    const namaBulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    final sekarang = DateTime.now();

    final hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);

    final hariPesan = DateTime(tanggal.year, tanggal.month, tanggal.day);

    final selisih = hariIni.difference(hariPesan).inDays;

    if (selisih == 0) return 'Hari ini';
    if (selisih == 1) return 'Kemarin';

    if (tanggal.year == sekarang.year) {
      return '${namaHari[tanggal.weekday - 1]}, '
          '${tanggal.day} ${namaBulan[tanggal.month - 1]}';
    }

    return '${namaHari[tanggal.weekday - 1]}, '
        '${tanggal.day} ${namaBulan[tanggal.month - 1]} '
        '${tanggal.year}';
  }

  // ==========================================
  // PEMISAH TANGGAL
  // ==========================================

  Widget _buildPemisahTanggal(DateTime tanggal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFDDE5E7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            _formatTanggal(tanggal),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF54656F),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // BUBBLE PESAN
  // ==========================================

  Widget _buildPesan(Map<String, dynamic> message) {
    final currentUserId = supabase.auth.currentUser?.id;

    final isMe = message['sender_id']?.toString() == currentUserId;

    final isiPesan = message['message']?.toString() ?? '';

    final waktu = _formatWaktu(message['created_at']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        margin: EdgeInsets.only(
          left: isMe ? 55 : 10,
          right: isMe ? 10 : 55,
          top: 3,
          bottom: 3,
        ),
        padding: const EdgeInsets.fromLTRB(11, 8, 9, 6),
        decoration: BoxDecoration(
          color: isMe ? warnaPesanSaya : warnaPesanPembeli,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(9),
            topRight: const Radius.circular(9),
            bottomLeft: Radius.circular(isMe ? 9 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 9),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                isiPesan,
                style: const TextStyle(
                  color: Color(0xFF303030),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  waktu,
                  style: const TextStyle(
                    color: Color(0xFF667781),
                    fontSize: 10,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.done_all,
                    size: 15,
                    color: Color(0xFF53BDEB),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // INPUT PESAN
  // ==========================================

  Widget _buildInputPesan() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        color: const Color(0xFFF0F2F5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: TextField(
                  controller: _messageController,
                  minLines: 1,
                  maxLines: 5,
                  enabled: !_isSending && _isValidRoom,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _kirimPesan(),
                  decoration: InputDecoration(
                    hintText: 'Ketik pesan',
                    hintStyle: const TextStyle(
                      color: Color(0xFF8696A0),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.emoji_emotions_outlined,
                      color: Color(0xFF8696A0),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Material(
              color: warnaUtama,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isSending || !_isValidRoom ? null : _kirimPesan,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: _isSending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send, color: Colors.white, size: 21),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PESAN KOSONG
  // ==========================================

  Widget _buildPesanKosong() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline, size: 45, color: Color(0xFF8696A0)),
          SizedBox(height: 12),
          Text(
            'Belum ada pesan.',
            style: TextStyle(color: Color(0xFF667781), fontSize: 14),
          ),
          SizedBox(height: 4),
          Text(
            'Mulai percakapan dengan pembeli.',
            style: TextStyle(color: Color(0xFF8696A0), fontSize: 12),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ERROR ROOM
  // ==========================================

  Widget _buildErrorRoom() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 45),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'Room chat tidak dapat dibuka.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _isValidating = true;
                  _errorMessage = null;
                });

                _validasiRoom();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: warnaUtama,
                foregroundColor: Colors.white,
              ),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DAFTAR PESAN REALTIME
  // ==========================================

  Widget _buildDaftarPesan() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase
          .from('messages')
          .stream(primaryKey: ['id'])
          .eq('chat_id', widget.chatId)
          .order('created_at', ascending: true),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Gagal memuat pesan:\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: warnaUtama),
          );
        }

        final messages = snapshot.data ?? [];

        _periksaPesanBaru(messages);

        if (messages.isEmpty) {
          return _buildPesanKosong();
        }

        final List<Widget> daftarChat = [];

        DateTime? tanggalSebelumnya;

        for (final message in messages) {
          final tanggal = _parseTanggal(message['created_at']);

          if (tanggal != null) {
            final tanggalPesan = DateTime(
              tanggal.year,
              tanggal.month,
              tanggal.day,
            );

            if (tanggalSebelumnya == null ||
                tanggalPesan != tanggalSebelumnya) {
              daftarChat.add(_buildPemisahTanggal(tanggal));

              tanggalSebelumnya = tanggalPesan;
            }
          }

          if (message['product_id'] != null) {
            daftarChat.add(_buildKonteksProduk(message));
          }

          daftarChat.add(_buildPesan(message));
        }

        return ListView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(vertical: 10),
          children: daftarChat,
        );
      },
    );
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatar,
      appBar: AppBar(
        backgroundColor: warnaUtama,
        foregroundColor: Colors.white,
        elevation: 1,
        titleSpacing: 0,
        title: _buildHeaderPembeli(),
      ),
      body: _isValidating
          ? const Center(child: CircularProgressIndicator(color: warnaUtama))
          : !_isValidRoom
          ? _buildErrorRoom()
          : Column(
              children: [
                Expanded(
                  child: Container(
                    color: warnaLatar,
                    child: _buildDaftarPesan(),
                  ),
                ),
                _buildInputPesan(),
              ],
            ),
    );
  }
}
