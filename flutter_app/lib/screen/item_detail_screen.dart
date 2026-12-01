import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/item_service.dart';
import '../utils.dart';
import '../widgets/item_image.dart';
import 'chat_screen.dart';

class ItemDetailScreen extends StatefulWidget {
  final int itemId;
  const ItemDetailScreen({super.key, required this.itemId});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late Future<Map<String, dynamic>> _future;
  int? _myId;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _future = ItemService.detail(widget.itemId);
    _loadMe();
  }

  Future<void> _loadMe() async {
    try {
      final me = await AuthService.me();
      if (mounted) setState(() => _myId = me['id'] as int);
    } catch (_) {}
  }

  Future<void> _startChat(Map<String, dynamic> item) async {
    setState(() => _starting = true);
    try {
      final conv = await ChatService.start(item['id'] as int);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: conv['id'] as int,
            title: item['seller']?['name']?.toString() ?? 'Penjual',
            subtitle: item['title'].toString(),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is ApiException ? e.message : 'Gagal membuka chat: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Barang')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Gagal memuat: ${snap.error}'));
          }
          final item = snap.data!;
          final images = (item['images'] as List?) ?? [];
          final isFree = item['type'] == 'gratis';
          final isMine = _myId != null && item['seller']?['id'] == _myId;

          return ListView(
            children: [
              SizedBox(
                height: 300,
                child: images.isEmpty
                    ? ItemImage(item: item)
                    : PageView.builder(
                        itemCount: images.length,
                        itemBuilder: (_, i) => ItemImage(item: item, index: i),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      priceLabel(item),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: isFree ? Colors.green : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item['title'],
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (item['category'] != null)
                          Chip(label: Text(item['category']['name'])),
                        Chip(label: Text(kondisiLabel(item['kondisi']))),
                        Chip(label: Text(item['status'])),
                      ],
                    ),
                    const Divider(height: 32),
                    const Text('Deskripsi',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(item['description'] ?? 'Tidak ada deskripsi.'),
                    const Divider(height: 32),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(item['seller']?['name'] ?? '-'),
                      subtitle: Text(item['seller']?['city'] ?? ''),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: _starting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.chat_bubble_outline),
                        label: Text(isMine ? 'Ini barang Anda' : 'Chat penjual'),
                        onPressed:
                            (isMine || _starting) ? null : () => _startChat(item),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}