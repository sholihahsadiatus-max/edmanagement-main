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

  bool _isSending = false;
  String? _lastMarkedMessageId;

  String get namaPembeli {
    final id = widget.buyerId;

    return 'Pembeli ${id.substring(0, id.length > 8 ? 8 : id.length)}';
  }

  @override
  void initState() {
    super.initState();
    _tandaiSudahDibaca();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // INFORMASI PRODUK
  // ==========================================

  Future<Map<String, dynamic>?> _ambilInfoChat() async {
    try {
      final data = await supabase
          .from('chats')
          .select(
            'product_name, product_image, product_price, '
            'product_variant, product_description',
          )
          .eq('id', widget.chatId)
          .maybeSingle();

      return data;
    } catch (e) {
      debugPrint('Gagal mengambil informasi produk: $e');
      return null;
    }
  }

  String _formatHarga(dynamic harga) {
    final nilai = double.tryParse(harga?.toString() ?? '0') ?? 0;

    final hasil = nilai
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.');

    return 'Rp$hasil';
  }

  Widget _gambarPengganti() {
    return Container(
      width: 85,
      height: 85,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(
        Icons.shopping_bag_outlined,
        color: Colors.grey,
        size: 35,
      ),
    );
  }

  Widget _buildInfoProduk(Map<String, dynamic>? data) {
    if (data == null) {
      return const SizedBox.shrink();
    }

    final namaProduk = data['product_name']?.toString() ?? 'Produk UMKM';

    final fotoProduk = data['product_image']?.toString() ?? '';

    final hargaProduk = data['product_price'];

    final varianProduk = data['product_variant']?.toString() ?? '';

    final deskripsiProduk = data['product_description']?.toString() ?? '';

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
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: fotoProduk.isNotEmpty
                ? Image.network(
                    fotoProduk,
                    width: 85,
                    height: 85,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return _gambarPengganti();
                    },
                  )
                : _gambarPengganti(),
          ),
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatHarga(hargaProduk),
                  style: const TextStyle(
                    color: Color(0xFF006B42),
                    fontSize: 14,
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
      debugPrint('Gagal menandai pesan sudah dibaca: $e');
    }
  }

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
  // SCROLL PESAN TERBARU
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
  // TAMPILAN PESAN
  // ==========================================

  Widget _buildPesan(Map<String, dynamic> message) {
    final currentUserId = supabase.auth.currentUser?.id;

    final isMe = message['sender_id']?.toString() == currentUserId;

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
                    child: CircularProgressIndicator(strokeWidth: 2),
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF006B42),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chat Pembeli', style: TextStyle(fontSize: 16)),
            Text(
              namaPembeli,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          FutureBuilder<Map<String, dynamic>?>(
            future: _ambilInfoChat(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(15),
                  child: LinearProgressIndicator(color: Color(0xFF006B42)),
                );
              }

              if (snapshot.hasError) {
                return const SizedBox.shrink();
              }

              return _buildInfoProduk(snapshot.data);
            },
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: supabase
                  .from('messages')
                  .stream(primaryKey: ['id'])
                  .eq('chat_id', widget.chatId)
                  .order('created_at', ascending: true),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Gagal memuat pesan: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF006B42)),
                  );
                }

                final messages = snapshot.data ?? [];

                _periksaPesanBaru(messages);

                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      'Belum ada pesan.\n'
                      'Mulai percakapan dengan pembeli.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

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
