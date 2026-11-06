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

class _DetailChatPenjualScreenState extends State<DetailChatPenjualScreen> {
  final supabase = Supabase.instance.client;

  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  static const Color warnaUtama = Color(0xFF006B42);
  static const Color warnaLatar = Color(0xFFF5F7F6);

  bool _isSending = false;
  bool _isValidating = true;
  bool _isValidRoom = false;

  String? _errorMessage;
  String? _lastMarkedMessageId;

  late Future<Map<String, dynamic>?> _profilPembeliFuture;

  @override
  void initState() {
    super.initState();

    _profilPembeliFuture = _ambilProfilPembeli();

    _validasiRoom();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // AMBIL PROFIL PEMBELI
  // ==========================================

  Future<Map<String, dynamic>?> _ambilProfilPembeli() async {
    try {
      final data = await supabase
          .from('profiles')
          .select('id, nama, foto_profil')
          .eq('id', widget.buyerId)
          .maybeSingle();

      return data;
    } catch (e) {
      debugPrint('GAGAL MENGAMBIL PROFIL PEMBELI: $e');
      return null;
    }
  }

  // ==========================================
  // NAMA PEMBELI
  // ==========================================

  String _ambilNamaPembeli(Map<String, dynamic>? profil) {
    final nama = profil?['nama']?.toString().trim() ?? '';

    return nama.isNotEmpty ? nama : 'Pembeli';
  }

  // ==========================================
  // FOTO PROFIL PEMBELI
  // ==========================================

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
    if (fotoUrl.isEmpty) {
      return _buildFotoPengganti();
    }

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
                      fontSize: 15,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Pembeli',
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
  // KARTU KONTEKS PRODUK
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFDCE9E1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.035),
              blurRadius: 4,
              offset: const Offset(0, 2),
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
  // TANDAI PESAN SUDAH DIBACA
  // ==========================================

  Future<void> _tandaiSudahDibaca() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) return;

      await supabase
          .from('chats')
          .update({
            'seller_last_read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', widget.chatId)
          .eq('seller_id', user.id);
    } catch (e) {
      debugPrint('GAGAL MENANDAI PESAN DIBACA: $e');
    }
  }

  // ==========================================
  // PERIKSA PESAN BARU
  // ==========================================

  void _periksaPesanBaru(List<Map<String, dynamic>> messages) {
    if (messages.isEmpty) return;

    final lastMessage = messages.last;

    final messageId = lastMessage['id']?.toString();

    final senderId = lastMessage['sender_id']?.toString();

    final currentUserId = supabase.auth.currentUser?.id;

    if (messageId == null || currentUserId == null) {
      return;
    }

    if (senderId != currentUserId && _lastMarkedMessageId != messageId) {
      _lastMarkedMessageId = messageId;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tandaiSudahDibaca();
        }
      });
    }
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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFE8EFEB),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _formatTanggal(tanggal),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF52645A),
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
        constraints: const BoxConstraints(maxWidth: 290),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? warnaUtama : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(isMe ? 15 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 15),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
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
                style: TextStyle(
                  color: isMe ? Colors.white : Colors.black87,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: 5),

            Text(
              waktu,
              style: TextStyle(
                color: isMe ? Colors.white70 : Colors.black45,
                fontSize: 10,
              ),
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
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                enabled: !_isSending && _isValidRoom,
                onSubmitted: (_) => _kirimPesan(),
                decoration: InputDecoration(
                  hintText: 'Tulis pesan...',
                  hintStyle: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: warnaLatar,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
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
                    borderSide: const BorderSide(color: warnaUtama, width: 1),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 8),

            Material(
              color: warnaUtama,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isSending || !_isValidRoom ? null : _kirimPesan,
                child: SizedBox(
                  width: 45,
                  height: 45,
                  child: Center(
                    child: _isSending
                        ? const SizedBox(
                            width: 19,
                            height: 19,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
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
          Icon(Icons.chat_bubble_outline, size: 45, color: Colors.grey),
          SizedBox(height: 12),
          Text(
            'Belum ada pesan.',
            style: TextStyle(color: Colors.grey, fontSize: 14),
          ),
          SizedBox(height: 4),
          Text(
            'Mulai percakapan dengan pembeli.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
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
  // DAFTAR PESAN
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

          // Kartu produk muncul di dalam riwayat chat.
          if (message['product_id'] != null) {
            daftarChat.add(_buildKonteksProduk(message));
          }

          // Isi pesan tetap ditampilkan.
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
        elevation: 0,
        titleSpacing: 0,
        title: _buildHeaderPembeli(),
      ),
      body: _isValidating
          ? const Center(child: CircularProgressIndicator(color: warnaUtama))
          : !_isValidRoom
          ? _buildErrorRoom()
          : Column(
              children: [
                Expanded(child: _buildDaftarPesan()),
                _buildInputPesan(),
              ],
            ),
    );
  }
}
