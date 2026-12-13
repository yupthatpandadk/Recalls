import 'package:flutter/material.dart';

class Recall {
  final String id;
  final String source;
  final String sourceName;
  final String region;
  final String country;
  final String title;
  final String description;
  final String? hazard;
  final String? details;
  final String? brand;
  final String? imageUrl;
  final List<String> images;
  final String url;
  final DateTime publishedAt;
  final String category;
  final List<String> barcodes;
  final List<String> bestBefore;
  final List<RecallSection> sections;
  final String? soldAt;
  final bool serious;
  final DateTime? firstSeenAt;
  final Map<String, dynamic> raw;

  Recall({
    required this.id,
    required this.source,
    required this.sourceName,
    required this.region,
    required this.country,
    required this.title,
    required this.description,
    this.hazard,
    this.details,
    this.brand,
    this.imageUrl,
    required this.images,
    required this.url,
    required this.publishedAt,
    required this.category,
    this.barcodes = const [],
    this.bestBefore = const [],
    this.sections = const [],
    this.soldAt,
    this.serious = false,
    this.firstSeenAt,
    this.raw = const {},
  });

  Map<String, dynamic> toJson() => raw;

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  factory Recall.fromJson(Map<String, dynamic> j) {
    final imgs = (j['images'] is List)
        ? (j['images'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    final img = _str(j['imageUrl']);
    if (img != null && !imgs.contains(img)) imgs.insert(0, img);
    return Recall(
      id: j['id'].toString(),
      source: _str(j['source']) ?? '',
      sourceName: _str(j['sourceName']) ?? '',
      region: _str(j['region']) ?? '',
      country: _str(j['country']) ?? '',
      title: _str(j['title']) ?? 'Tilbagekaldelse',
      description: _str(j['description']) ?? '',
      hazard: _str(j['hazard']),
      details: _str(j['details']),
      brand: _str(j['brand']),
      imageUrl: img,
      images: imgs,
      url: _str(j['url']) ?? '',
      publishedAt: DateTime.tryParse(j['publishedAt']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      category: _str(j['category']) ?? 'other',
      barcodes: (j['barcodes'] is List) ? (j['barcodes'] as List).map((e) => e.toString()).toList() : const [],
      bestBefore: (j['bestBefore'] is List) ? (j['bestBefore'] as List).map((e) => e.toString()).toList() : const [],
      sections: (j['sections'] is List)
          ? (j['sections'] as List)
              .whereType<Map>()
              .map((e) => RecallSection(e['title']?.toString() ?? '', e['text']?.toString() ?? ''))
              .where((e) => e.title.isNotEmpty && e.text.isNotEmpty)
              .toList()
          : const [],
      soldAt: _str(j['soldAt']),
      serious: j['serious'] == true,
      firstSeenAt: DateTime.tryParse(j['firstSeenAt']?.toString() ?? '')?.toLocal(),
      raw: j,
    );
  }
}

class RecallSection {
  final String title;
  final String text;
  const RecallSection(this.title, this.text);
}

class Category {
  final String id;
  final String name;
  final String icon;
  final int count;
  const Category(this.id, this.name, this.icon, [this.count = 0]);

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(j['id'].toString(), j['name'].toString(), j['icon']?.toString() ?? 'category', (j['count'] as num?)?.toInt() ?? 0);

  IconData get iconData => categoryIcon(icon);
}

const defaultCategories = <Category>[
  Category('food', 'Mad & drikke', 'restaurant'),
  Category('children', 'Børn & legetøj', 'toys'),
  Category('electronics', 'Elektronik', 'electrical_services'),
  Category('cosmetics', 'Kosmetik & pleje', 'face_retouching_natural'),
  Category('vehicles', 'Biler & køretøjer', 'directions_car'),
  Category('home', 'Hjem & have', 'home'),
  Category('clothing', 'Tøj & tilbehør', 'checkroom'),
  Category('health', 'Medicin & sundhed', 'medication'),
  Category('pets', 'Dyr & foder', 'pets'),
  Category('other', 'Andet', 'category'),
];

const regions = <String, String>{'DK': 'Danmark', 'EU': 'EU', 'US': 'USA'};

IconData categoryIcon(String name) {
  switch (name) {
    case 'restaurant':
      return Icons.restaurant;
    case 'toys':
      return Icons.toys;
    case 'electrical_services':
      return Icons.electrical_services;
    case 'face_retouching_natural':
      return Icons.face_retouching_natural;
    case 'directions_car':
      return Icons.directions_car;
    case 'home':
      return Icons.home;
    case 'checkroom':
      return Icons.checkroom;
    case 'medication':
      return Icons.medication;
    case 'pets':
      return Icons.pets;
    default:
      return Icons.category;
  }
}

Category categoryById(String id, [List<Category> list = defaultCategories]) =>
    list.firstWhere((c) => c.id == id, orElse: () => defaultCategories.firstWhere((c) => c.id == id, orElse: () => defaultCategories.last));

Color categoryColor(String id) {
  const colors = {
    'food': Color(0xFFE65100),
    'children': Color(0xFF8E24AA),
    'electronics': Color(0xFF1E88E5),
    'cosmetics': Color(0xFFD81B60),
    'vehicles': Color(0xFF455A64),
    'home': Color(0xFF2E7D32),
    'clothing': Color(0xFF6D4C41),
    'health': Color(0xFF00897B),
    'pets': Color(0xFFF9A825),
  };
  return colors[id] ?? const Color(0xFF757575);
}

String formatDate(DateTime d) {
  const months = ['jan', 'feb', 'mar', 'apr', 'maj', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'I dag';
  if (diff == 1) return 'I går';
  if (diff < 7 && diff > 1) return 'For $diff dage siden';
  return '${d.day}. ${months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';
}
