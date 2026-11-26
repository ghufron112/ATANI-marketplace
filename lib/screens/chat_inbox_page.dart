import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:atani/core/theme/atani_theme.dart';
import 'package:atani/screens/chat_room_page.dart';
import 'package:atani/services/chat_store.dart';

class ChatInboxPage extends StatefulWidget {
  final SharedPreferences prefs;

  const ChatInboxPage({super.key, required this.prefs});

  @override
  State<ChatInboxPage> createState() => _ChatInboxPageState();
}

class _ChatInboxPageState extends State<ChatInboxPage> {
  late final ChatStore _chatStore;
  List<Map<String, dynamic>> _threads = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _chatStore = ChatStore(widget.prefs);
    _refreshThreads();
  }

  void _refreshThreads() {
    setState(() {
      _threads = _chatStore.loadInboxThreads();
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _searchQuery.isEmpty
        ? _threads
        : _threads.where((t) {
            final name = (t['farmer_name'] as String).toLowerCase();
            final lastMsg = (t['last_message'] as String).toLowerCase();
            final q = _searchQuery.toLowerCase();
            return name.contains(q) || lastMsg.contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Chat Penjual',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _refreshThreads,
          ),
        ],
      ),
      body: Column(
        children: [
          // Kolom Pencarian
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Cari nama petani atau pesan...',
                prefixIcon: const Icon(Icons.search_rounded, color: AtaniTheme.muted),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
              ),
            ),
          ),

          // Daftar Percakapan
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: const BoxDecoration(
                              color: AtaniTheme.paleGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 48,
                              color: AtaniTheme.green,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Belum Ada Percakapan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AtaniTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Buka salah satu produk di beranda, lalu tekan "Chat Penjual" untuk mulai berinteraksi langsung dengan petani lokal.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AtaniTheme.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, indent: 76, color: Colors.grey.shade200),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final farmerName = item['farmer_name'] as String;
                      final lastMessage = item['last_message'] as String;
                      final timestamp = item['timestamp'] as DateTime;
                      final unreadCount = item['unread_count'] as int;

                      final timeFormatted =
                          '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';

                      return InkWell(
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatRoomPage(
                                farmerName: farmerName,
                                prefs: widget.prefs,
                              ),
                            ),
                          );
                          _refreshThreads();
                        },
                        child: Container(
                          color: unreadCount > 0
                              ? AtaniTheme.green.withValues(alpha: 0.04)
                              : Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AtaniTheme.paleGreen,
                                    child: Text(
                                      farmerName.isNotEmpty
                                          ? farmerName[0].toUpperCase()
                                          : 'P',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AtaniTheme.green,
                                        fontSize: 18,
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
                                        border: Border.all(
                                            color: Colors.white, width: 2),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            farmerName,
                                            style: TextStyle(
                                              fontWeight: unreadCount > 0
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              fontSize: 14,
                                              color: AtaniTheme.ink,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          timeFormatted,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: unreadCount > 0
                                                ? AtaniTheme.green
                                                : Colors.grey.shade500,
                                            fontWeight: unreadCount > 0
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            lastMessage,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: unreadCount > 0
                                                  ? const Color(0xFF1E293B)
                                                  : AtaniTheme.muted,
                                              fontWeight: unreadCount > 0
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (unreadCount > 0) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$unreadCount',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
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
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
