import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/item_service.dart';
import '../utils.dart';
import '../widgets/item_image.dart';
import 'add_item_screen.dart';
import 'item_detail_screen.dart';
import 'edit_item_screen.dart';

class MyItemsScreen extends StatefulWidget {
  const MyItemsScreen({super.key});

  @override
  State<MyItemsScreen> createState() => _MyItemsScreenState();
}

class _MyItemsScreenState extends State<MyItemsScreen> {
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> _items = [];

  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });
    try {
      final res = await ItemService.minePage(page: 1);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(res.items);
        _hasMore = res.hasMore;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ItemService.minePage(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(res.items);
        _hasMore = res.hasMore;
      });
    } catch (_) {
      // dicoba lagi saat digulir
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _errorText(Object e) => e is ApiException ? e.message : '$e';

  Future<void> _changeStatus(Map<String, dynamic> item, String status) async {
    try {
      await ItemService.updateStatus(item['id'] as int, status);
      if (!mounted) return;
      setState(() => item['status'] = status);
      _snack('Status diubah menjadi "$status".');
    } catch (e) {
      _snack('Gagal mengubah status: ${_errorText(e)}');
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text('"${item['title']}" akan dihapus permanen, '
            'termasuk foto dan percakapannya.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ItemService.delete(item['id'] as int);
      if (!mounted) return;
      setState(() => _items.removeWhere((i) => i['id'] == item['id']));
      _snack('Barang dihapus.');
    } catch (e) {
      _snack('Gagal menghapus: ${_errorText(e)}');
    }
  }
    Future<void> _edit(Map<String, dynamic> item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditItemScreen(itemId: item['id'] as int),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _addItem() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddItemScreen()),
    );
    if (added == true) _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Barang Saya'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'Jual / Beri barang',
            onPressed: _addItem,
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Anda belum menjual atau memberi barang.'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _addItem,
              icon: const Icon(Icons.add),
              label: const Text('Tambah barang'),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == _items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return _card(_items[i]);
        },
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'tersedia':
        return Colors.green.shade100;
      case 'dipesan':
        return Colors.orange.shade100;
      default:
        return Colors.grey.shade300;
    }
  }

  Widget _card(Map<String, dynamic> item) {
    final status = item['status'].toString();
    final isFree = item['type'] == 'gratis';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ItemDetailScreen(itemId: item['id'] as int),
          ),
        ),
        child: Row(
          children: [
            SizedBox(width: 100, height: 100, child: ItemImage(item: item)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 0, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      priceLabel(item),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isFree ? Colors.green : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Chip(
                      label: Text(status, style: const TextStyle(fontSize: 12)),
                      backgroundColor: _statusColor(status),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      side: BorderSide.none,
                    ),
                  ],
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Menu',
                           onSelected: (v) {
                if (v == 'hapus') {
                  _delete(item);
                } else if (v == 'ubah') {
                  _edit(item);
                } else {
                  _changeStatus(item, v);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'ubah', child: Text('Ubah barang')),
                const PopupMenuDivider(),
                if (status != 'tersedia')
                  const PopupMenuItem(
                      value: 'tersedia', child: Text('Tandai tersedia')),
                if (status != 'dipesan')
                  const PopupMenuItem(
                      value: 'dipesan', child: Text('Tandai dipesan')),
                if (status != 'selesai')
                  const PopupMenuItem(
                      value: 'selesai', child: Text('Tandai selesai')),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'hapus', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}