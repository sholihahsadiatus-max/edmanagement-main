import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatPenjualScreen extends StatefulWidget {
  final String sellerId;
  final String namaPenjual;
  final Map<String, String> product;

  const ChatPenjualScreen({
    super.key,
    required this.sellerId,
    required this.namaPenjual,
    required this.product,
  });

  @override
  State<ChatPenjualScreen> createState() => _ChatPenjualScreenState();
}

class _ChatPenjualScreenState extends State<ChatPenjualScreen> {
  final supabase = Supabase.instance.client;

  final TextEditingController _messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  String? chatId;
  String? errorMessage;

  bool loading = true;
  bool _isSending = false;

  // ==========================================
  // DATA PRODUK
  // ==========================================

  String get namaProduk {
    return widget.product['nama_produk'] ??
        widget.product['name'] ??
        'Produk UMKM';
  }

  String get fotoProduk {
    return widget.product['foto_url'] ?? widget.product['image'] ?? '';
  }

  String get deskripsiProduk {
    return widget.product['deskripsi'] ?? widget.product['description'] ?? '';
  }

  String get varianProduk {
    return widget.product['varian'] ?? '';
  }

  int get hargaProduk {
    final harga = widget.product['harga'] ?? widget.product['price'] ?? '0';

    return int.tryParse(harga.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  String get productId {
    return widget.product['product_id'] ?? widget.product['id'] ?? '';
  }

  String _formatHarga(int harga) {
    return harga.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
  }

  // ==========================================
  // INIT CHAT
  // ==========================================

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      if (widget.sellerId.trim().isEmpty) {
        throw Exception('ID penjual tidak ditemukan.');
      }

      if (user.id == widget.sellerId) {
        throw Exception('Kamu tidak dapat mengirim pesan ke toko sendiri.');
      }

      if (productId.trim().isEmpty) {
        throw Exception(
          'ID produk tidak ditemukan. Silakan buka ulang detail produk.',
        );
      }

      // Cari percakapan berdasarkan pembeli, penjual, dan produk.
      final existing = await supabase
          .from('chats')
          .select('id')
          .eq('buyer_id', user.id)
          .eq('seller_id', widget.sellerId)
          .eq('product_id', productId)
          .maybeSingle();

      String idChat;

      if (existing != null) {
        idChat = existing['id'].toString();
      } else {
        try {
          final created = await supabase
              .from('chats')
              .insert({
                'buyer_id': user.id,
                'seller_id': widget.sellerId,
                'product_id': productId,
                'product_name': namaProduk,
                'product_image': fotoProduk,
                'product_price': hargaProduk,
                'product_variant': varianProduk,
                'product_description': deskripsiProduk,
              })
              .select('id')
              .single();

          idChat = created['id'].toString();
        } catch (insertError) {
          // Jika percakapan sudah dibuat oleh proses lain,
          // coba ambil percakapan yang sama.
          final retry = await supabase
              .from('chats')
              .select('id')
              .eq('buyer_id', user.id)
              .eq('seller_id', widget.sellerId)
              .eq('product_id', productId)
              .maybeSingle();

          if (retry == null) {
            rethrow;
          }

          idChat = retry['id'].toString();
        }
      }

      if (!mounted) return;

      setState(() {
        chatId = idChat;
        loading = false;
        errorMessage = null;
      });
    } catch (e) {
      debugPrint('INIT CHAT ERROR: $e');

      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = e.toString();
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

    if (user == null || chatId == null) return;

    setState(() {
      _isSending = true;
    });

    try {
      await supabase.from('messages').insert({
        'chat_id': chatId,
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
            content: Text('Pesan gagal dikirim: $e'),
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
  // SCROLL KE PESAN TERAKHIR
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
  // FORMAT WAKTU
  // ==========================================

  String _formatWaktu(dynamic waktu) {
    if (waktu == null) return '';

    final date = DateTime.tryParse(waktu.toString());

    if (date == null) return '';

    final local = date.toLocal();

    final jam = local.hour.toString().padLeft(2, '0');
    final menit = local.minute.toString().padLeft(2, '0');

    return '$jam:$menit';
  }

  // ==========================================
  // GAMBAR PRODUK
  // ==========================================

  Widget _buildGambarProduk() {
    if (fotoProduk.isEmpty) {
      return _gambarPengganti();
    }

    if (fotoProduk.startsWith('http://') || fotoProduk.startsWith('https://')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          fotoProduk,
          width: 85,
          height: 85,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _gambarPengganti();
          },
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.asset(
        fotoProduk,
        width: 85,
        height: 85,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _gambarPengganti();
        },
      ),
    );
  }

  Widget _gambarPengganti() {
    return Container(
      width: 85,
      height: 85,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        Icons.shopping_bag_outlined,
        color: Colors.grey,
        size: 35,
      ),
    );
  }

  // ==========================================
  // KARTU INFORMASI PRODUK
  // ==========================================

  Widget _buildInfoProduk() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGambarProduk(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Produk yang ditanyakan',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(
                  namaProduk,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Rp${_formatHarga(hargaProduk)}',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF006B42),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (varianProduk.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Varian: $varianProduk',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
                if (deskripsiProduk.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    deskripsiProduk,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BUBBLE PESAN
  // ==========================================

  Widget _buildPesan(Map<String, dynamic> message) {
    final user = supabase.auth.currentUser;

    final isMe = message['sender_id']?.toString() == user?.id;

    final isiPesan = message['message']?.toString() ?? '';

    final waktu = _formatWaktu(message['created_at']);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF006B42) : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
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
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              waktu,
              style: TextStyle(
                color: isMe ? Colors.white70 : Colors.black54,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
              decoration: InputDecoration(
                hintText: 'Tulis pesan...',
                filled: true,
                fillColor: const Color(0xFFF5F7F6),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _isSending ? null : _kirimPesan,
            icon: _isSending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF006B42),
                    ),
                  )
                : const Icon(Icons.send, color: Color(0xFF006B42)),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF006B42),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.namaPenjual,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const Text(
              'Chat Penjual',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF006B42)),
            )
          : errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    Text(errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 15),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          loading = true;
                          errorMessage = null;
                        });
                        _initChat();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF006B42),
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                _buildInfoProduk(),
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: supabase
                        .from('messages')
                        .stream(primaryKey: ['id'])
                        .eq('chat_id', chatId!)
                        .order('created_at', ascending: true),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Gagal memuat pesan:\n${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        );
                      }

                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF006B42),
                          ),
                        );
                      }

                      final messages = snapshot.data ?? [];

                      if (messages.isEmpty) {
                        return const Center(
                          child: Text(
                            'Belum ada pesan.\nMulai percakapan dengan penjual.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        );
                      }

                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _scrollKeBawah();
                      });

                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          return _buildPesan(messages[index]);
                        },
                      );
                    },
                  ),
                ),
                _buildInputPesan(),
              ],
            ),
    );
  }
}
