import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:atani/core/theme/atani_theme.dart';
import 'package:atani/core/utils/app_formatters.dart';
import 'package:atani/core/utils/whatsapp_helper.dart';
import 'package:atani/models/chat_message.dart';
import 'package:atani/models/product.dart';
import 'package:atani/services/chat_store.dart';

class ChatRoomPage extends StatefulWidget {
  final String farmerName;
  final String? farmerPhone;
  final Product? initialProduct;
  final String? initialOrderId;
  final SharedPreferences prefs;

  const ChatRoomPage({
    super.key,
    required this.farmerName,
    this.farmerPhone,
    this.initialProduct,
    this.initialOrderId,
    required this.prefs,
  });

  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ChatStore _chatStore;
  late final ValueNotifier<List<ChatMessage>> _conversationNotifier;
  Product? _pendingProduct;
  bool _sending = false;

  final List<String> _quickReplies = const [
    'Apakah stok ini masih segar?',
    'Kapan pesanan saya bisa dikirim?',
    'Bisa request panen pagi hari?',
    'Apakah ada harga khusus jika ambil banyak?',
  ];

  @override
  void initState() {
    super.initState();
    _chatStore = ChatStore(widget.prefs);
    _pendingProduct = widget.initialProduct;
    _conversationNotifier =
        ChatStore.getConversationNotifier(widget.farmerName, widget.prefs);
    _chatStore.markAsRead(widget.farmerName);

    // Otomatis scroll ke pesan terbaru setelah frame selesai
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _handleSend({Product? productToSend}) async {
    final text = _textController.text.trim();
    if (text.isEmpty && productToSend == null) return;

    final messageText = text.isNotEmpty
        ? text
        : (productToSend != null
            ? 'Halo, saya tertarik dengan ${productToSend.name} (${formatRupiah(productPrice(productToSend))}/${productToSend.unit}). Apakah masih tersedia?'
            : '');

    _textController.clear();
    setState(() => _sending = true);

    await _chatStore.sendMessage(
      farmerName: widget.farmerName,
      text: messageText,
      attachedProduct: productToSend ?? _pendingProduct,
      attachedOrderId: widget.initialOrderId,
    );

    if (mounted) {
      setState(() {
        _sending = false;
        _pendingProduct = null;
      });
      Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: Colors.white,
        elevation: 1,
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AtaniTheme.paleGreen,
                  child: Text(
                    widget.farmerName.isNotEmpty
                        ? widget.farmerName[0].toUpperCase()
                        : 'P',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AtaniTheme.green,
                      fontSize: 16,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.farmerName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AtaniTheme.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  const Row(
                    children: [
                      Text(
                        'Online baru saja',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        ' · Penjual ATANI',
                        style: TextStyle(fontSize: 11, color: AtaniTheme.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'WhatsApp Cadangan',
            icon: const Icon(Icons.phone_outlined, color: AtaniTheme.green),
            onPressed: () {
              WhatsAppHelper.openWhatsApp(
                phone: widget.farmerPhone,
                message:
                    'Halo ${widget.farmerName}, saya pembeli dari aplikasi ATANI.',
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Banner Shopee: Pin produk yang sedang ditanyakan
          if (_pendingProduct != null) _buildPinnedProductBanner(_pendingProduct!),

          // Daftar Pesan Chat
          Expanded(
            child: ValueListenableBuilder<List<ChatMessage>>(
              valueListenable: _conversationNotifier,
              builder: (context, messages, _) {
                WidgetsBinding.instance
                    .addPostFrameCallback((_) => _scrollToBottom());

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _buildMessageBubble(msg);
                  },
                );
              },
            ),
          ),

          // Chips Pertanyaan Cepat (Shopee Style Quick Replies)
          _buildQuickRepliesBar(),

          // Input Bar Bawah
          _buildBottomInputBar(),
        ],
      ),
    );
  }

  Widget _buildPinnedProductBanner(Product product) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 48,
              height: 48,
              color: AtaniTheme.paleGreen,
              child: product.image.isNotEmpty
                  ? Image.network(
                      product.image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.eco, color: AtaniTheme.green),
                    )
                  : const Icon(Icons.eco, color: AtaniTheme.green),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatRupiah(productPrice(product))} / ${product.unit}',
                  style: const TextStyle(
                    color: Color(0xFFE45B67),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: () => _handleSend(productToSend: product),
            style: FilledButton.styleFrom(
              backgroundColor: AtaniTheme.green,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.send_rounded, size: 14),
            label: const Text('Kirim ke Chat', style: TextStyle(fontSize: 11)),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: AtaniTheme.muted),
            onPressed: () => setState(() => _pendingProduct = null),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickRepliesBar() {
    return Container(
      height: 38,
      margin: const EdgeInsets.only(bottom: 6),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: _quickReplies.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final reply = _quickReplies[index];
          return ActionChip(
            label: Text(reply, style: const TextStyle(fontSize: 11)),
            backgroundColor: Colors.white,
            side: BorderSide(color: Colors.grey.shade300),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onPressed: () {
              _textController.text = reply;
              _handleSend();
            },
          );
        },
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isMe = msg.isFromBuyer;
    final timeStr =
        '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            // Lampiran Produk di dalam Bubble (seperti Shopee Chat)
            if (msg.productAttachment != null)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AtaniTheme.green.withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 44,
                        height: 44,
                        color: AtaniTheme.paleGreen,
                        child: msg.productAttachment!.image.isNotEmpty
                            ? Image.network(
                                msg.productAttachment!.image,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.eco, color: AtaniTheme.green),
                              )
                            : const Icon(Icons.eco, color: AtaniTheme.green),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.productAttachment!.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${formatRupiah(productPrice(msg.productAttachment!))} / ${msg.productAttachment!.unit}',
                            style: const TextStyle(
                              color: Color(0xFFE45B67),
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Lampiran Nomor Pesanan jika ada
            if (msg.orderIdAttachment != null)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_rounded,
                        color: Color(0xFF2563EB), size: 15),
                    const SizedBox(width: 6),
                    Text(
                      'Pesanan #${msg.orderIdAttachment}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),

            // Teks Pesan
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? const Color(0xFF2AA66F) : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 16),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment:
                    isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    msg.text,
                    style: TextStyle(
                      color: isMe ? Colors.white : const Color(0xFF1E293B),
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timeStr,
                        style: TextStyle(
                          fontSize: 10,
                          color: isMe
                              ? Colors.white.withValues(alpha: 0.75)
                              : Colors.grey.shade500,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.done_all_rounded,
                          size: 13,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            offset: const Offset(0, -2),
            blurRadius: 6,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _textController,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSend(),
                  decoration: const InputDecoration(
                    hintText: 'Tulis pesan untuk penjual...',
                    hintStyle: TextStyle(fontSize: 13, color: AtaniTheme.muted),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: const BoxDecoration(
                color: Color(0xFF2AA66F),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: _sending ? null : () => _handleSend(),
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
