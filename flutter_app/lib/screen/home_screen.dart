import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/auth_service.dart';
import '../services/item_service.dart';
import '../utils.dart';
import '../widgets/item_image.dart';
import 'auth_screen.dart';
import 'item_detail_screen.dart';
import 'add_item_screen.dart';
import 'conversations_screen.dart';
import 'my_items_screen.dart';
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _items = [];
  int? _categoryId;
  String? _type; // null = semua, 'jual', 'gratis'
  bool _nearby = false;
  Position? _position;
  final double _radius = 20;

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  bool _hasMore = true;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
    _init();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await ItemService.categories();
      if (mounted) setState(() => _categories = cats);
    } catch (e) {
      _snack('Kategori gagal dimuat: $e');
    }
  }

  Future<void> _init() async {
    await _loadCategories();
    await _load();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    if (_categories.isEmpty) _loadCategories(); // tanpa await

    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
      _hasMore = true;
    });
    try {
      final res = await ItemService.itemsPage(
        q: _search.text.trim(),
        categoryId: _categoryId,
        type: _type,
        lat: _nearby ? _position?.latitude : null,
        lng: _nearby ? _position?.longitude : null,
        radius: _radius,
        page: 1,
      );
      if (id != _requestId) return; // ada permintaan yang lebih baru
      setState(() {
        _items = res.items;
        _hasMore = res.hasMore;
      });
    } catch (e) {
      if (id != _requestId) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ItemService.itemsPage(
        q: _search.text.trim(),
        categoryId: _categoryId,
        type: _type,
        lat: _nearby ? _position?.latitude : null,
        lng: _nearby ? _position?.longitude : null,
        radius: _radius,
        page: _page + 1,
      );
      setState(() {
        _page++;
        _items.addAll(res.items);
        _hasMore = res.hasMore;
      });
    } catch (_) {
      // abaikan; akan dicoba lagi saat digulir
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _toggleNearby() async {
    if (_nearby) {
      setState(() => _nearby = false);
      return _load();
    }
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('Izin lokasi ditolak. Aktifkan izin lokasi di browser.');
        return;
      }
      _position = await Geolocator.getCurrentPosition();
      setState(() => _nearby = true);
      await _load();
    } catch (e) {
      _snack('Tidak bisa mengambil lokasi: $e');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PakaiLagi'),
                       actions: [
          IconButton(
            icon: const Icon(Icons.add_box_outlined, size:30),
            tooltip: 'Jual / Beri barang',
            onPressed: () async {
              final added = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const AddItemScreen()),
              );
              if (added == true) _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Chat',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ConversationsScreen()),
            ),
          ),
                    IconButton(
            icon: const Icon(Icons.inventory_2_outlined),
            tooltip: 'Barang saya',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MyItemsScreen()),
              );
              _load(); // segarkan daftar utama setelah kembali
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
            onPressed: _logout,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Cari barang...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _search.clear();
                    _load();
                  },
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _chip('Semua', _categoryId == null, () {
                  _categoryId = null;
                  _load();
                }),
                for (final c in _categories)
                  _chip(c['name'], _categoryId == c['id'], () {
                    _categoryId = c['id'];
                    _load();
                  }),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                _chip('Dekat saya', _nearby, _toggleNearby,
                    icon: Icons.place_outlined),
                _chip('Gratis', _type == 'gratis', () {
                  _type = _type == 'gratis' ? null : 'gratis';
                  _load();
                }),
                _chip('Dijual', _type == 'jual', () {
                  _type = _type == 'jual' ? null : 'jual';
                  _load();
                }),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap,
      {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: FilterChip(
        avatar: icon != null ? Icon(icon, size: 18) : null,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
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
      return const Center(child: Text('Belum ada barang yang cocok.'));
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

  Widget _card(Map<String, dynamic> item) {
    final distance = item['distance_km'] != null
        ? double.tryParse(item['distance_km'].toString())
        : null;
    final isFree = item['type'] == 'gratis';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ItemDetailScreen(itemId: item['id']),
          ),
        ),
        child: Row(
          children: [
            SizedBox(width: 100, height: 100, child: ItemImage(item: item)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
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
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (item['city'] != null) item['city'],
                        if (distance != null)
                          '${distance.toStringAsFixed(1)} km',
                      ].join(' • '),
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}