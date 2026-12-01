import 'dart:async';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  List<Map<String, dynamic>> _items = [];
  int? _myId;
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load(silent: true));
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      _myId ??= (await AuthService.me())['id'] as int;
      final items = await ChatService.conversations();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (e) {
      if (!silent && mounted) setState(() => _error = e.toString());
    } finally {
      if (!silent && mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return const Center(child: Text('Belum ada percakapan.'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) => _tile(_items[i]),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> c) {
    final buyer = Map<String, dynamic>.from(c['buyer'] ?? {});
    final seller = Map<String, dynamic>.from(c['seller'] ?? {});
    final other = buyer['id'] == _myId ? seller : buyer;
    final itemTitle = c['item']?['title']?.toString() ?? 'Barang';
    final last = c['latest_message'];
    final unread = (c['unread_count'] ?? 0) as int;

    String preview = 'Belum ada pesan';
    if (last != null) {
      final prefix = last['sender_id'] == _myId ? 'Anda: ' : '';
      preview = '$prefix${last['body']}';
    }

    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.person)),
      title: Text(
        other['name']?.toString() ?? '-',
        style: TextStyle(
          fontWeight: unread > 0 ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      subtitle: Text(
        '$itemTitle\n$preview',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: unread > 0
          ? CircleAvatar(
              radius: 12,
              backgroundColor: Colors.green,
              child: Text(
                '$unread',
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            )
          : null,
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              conversationId: c['id'] as int,
              title: other['name']?.toString() ?? 'Chat',
              subtitle: itemTitle,
            ),
          ),
        );
        _load(silent: true);
      },
    );
  }
}