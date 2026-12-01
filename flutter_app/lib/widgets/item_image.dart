import 'package:flutter/material.dart';

class ItemImage extends StatelessWidget {
  final Map<String, dynamic> item;
  final int index;

  const ItemImage({super.key, required this.item, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final images = (item['images'] as List?) ?? [];
    final placeholder = Container(
      color: Colors.grey.shade200,
      child: const Center(
        child: Icon(Icons.image_not_supported_outlined, color: Colors.grey),
      ),
    );

    if (images.isEmpty || index >= images.length) return placeholder;

    return Image.network(
      images[index]['url'],
      fit: BoxFit.cover,
      // Menghindari masalah CORS untuk gambar di Chrome
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}