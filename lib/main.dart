import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

const String supabaseUrl = 'https://txnopujjrihrxptstolo.supabase.co';
const String supabaseKey = 'sb_publishable__iTh91eOVkFwS5J5j3k3kw_btpRE-ec';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TemurTvApp());
}

class MediaItem {
  final String id;
  final String title;
  final String category;
  final String year;
  final String rating;
  final String quality;
  final String description;
  final String streamUrl;
  final String posterUrl;
  final bool isLive;

  const MediaItem({
    required this.id,
    required this.title,
    required this.category,
    required this.year,
    required this.rating,
    required this.quality,
    required this.description,
    required this.streamUrl,
    this.posterUrl = '',
    this.isLive = false,
  });

  factory MediaItem.fromJson(Map<String, dynamic> j) {
    return MediaItem(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? 'Nomsiz').toString(),
      category: (j['category'] ?? 'Filmlar').toString(),
      year: (j['year'] ?? '2026').toString(),
      rating: (j['rating'] ?? '8.0').toString(),
      quality: (j['quality'] ?? 'HD').toString(),
      description: (j['description'] ?? '').toString(),
      streamUrl: (j['stream_url'] ?? '').toString(),
      posterUrl: (j['poster_url'] ?? '').toString(),
      isLive: j['is_live'] == true,
    );
  }

  Color get colorStart {
    switch (category) {
      case 'Jonli TV':
        return const Color(0xFF1D4ED8);
      case 'Seriallar':
        return const Color(0xFF6D28D9);
      default:
        return const Color(0xFF991B1B);
    }
  }

  Color get colorEnd => const Color(0xFF111827);
}

Future<List<MediaItem>> fetchCatalog() async {
  final uri = Uri.parse('$supabaseUrl/rest/v1/media_items?select=*&order=id.desc');
  final res = await http.get(uri, headers: {'apikey': supabaseKey});
  if (res.statusCode != 200) {
    throw Exception('Server xatosi: ${res.statusCode}');
  }
  final List data = jsonDecode(utf8.decode(res.bodyBytes)) as List;
  return data
      .map((e) => MediaItem.fromJson(e as Map<String, dynamic>))
      .where((item) => item.streamUrl.isNotEmpty)
      .toList();
}

class TemurTvApp extends StatelessWidget {
  const TemurTvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Temur TV',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF090B10),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFE50914),
          secondary: Color(0xFFF59E0B),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> _categories = const [
    'Barchasi',
    'Jonli TV',
    'Filmlar',
    'Seriallar',
  ];
  String _selectedCategory = 'Barchasi';
  List<MediaItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await fetchCatalog();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _openDetails(MediaItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailsScreen(item: item)),
    );
  }

  void _openPlayer(MediaItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlayerScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveItems = _items.where((e) => e.category == 'Jonli TV').toList();
    final movieItems = _items.where((e) => e.category == 'Filmlar').toList();
    final seriesItems = _items.where((e) => e.category == 'Seriallar').toList();
    final filteredItems = _selectedCategory == 'Barchasi'
        ? _items
        : _items.where((e) => e.category == _selectedCategory).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE50914),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'TEMUR',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'TV',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const Spacer(),
                  TvFocusable(
                    borderRadius: 24,
                    onPressed: _loadData,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1F2B),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(Icons.refresh, size: 22),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TvFocusable(
                    borderRadius: 24,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SearchScreen(items: _items),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1F2B),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(Icons.search, size: 22),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFFE50914)),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Katalog yuklanmadi.\nSupabase SQL skripti va internetni tekshiring.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white70),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _loadData,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFE50914),
                                  ),
                                  child: const Text('Qayta urinish'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _items.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Hozircha film yoki kanal qo\'shilmagan.',
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: _loadData,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFE50914),
                                    ),
                                    child: const Text('Yangilash'),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              color: const Color(0xFFE50914),
                              onRefresh: _loadData,
                              child: CustomScrollView(
                                slivers: [
                                  SliverToBoxAdapter(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                                      child: _HeroBanner(
                                        item: _items.first,
                                        onPlay: () => _openPlayer(_items.first),
                                        onDetails: () => _openDetails(_items.first),
                                      ),
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: SizedBox(
                                      height: 44,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        itemCount: _categories.length,
                                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                                        itemBuilder: (context, index) {
                                          final cat = _categories[index];
                                          final selected = _selectedCategory == cat;
                                          return TvFocusable(
                                            borderRadius: 20,
                                            onPressed: () =>
                                                setState(() => _selectedCategory = cat),
                                            child: Container(
                                              alignment: Alignment.center,
                                              padding: const EdgeInsets.symmetric(horizontal: 18),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? const Color(0xFFE50914)
                                                    : const Color(0xFF1A1F2B),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                cat,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: selected ? Colors.white : Colors.white70,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  const SliverToBoxAdapter(child: SizedBox(height: 18)),
                                  if (_selectedCategory == 'Barchasi') ...[
                                    if (liveItems.isNotEmpty)
                                      SliverToBoxAdapter(
                                        child: _MediaRowSection(
                                          title: 'Jonli TV kanallar',
                                          items: liveItems,
                                          isWideCard: true,
                                          onTapItem: _openPlayer,
                                        ),
                                      ),
                                    if (movieItems.isNotEmpty)
                                      SliverToBoxAdapter(
                                        child: _MediaRowSection(
                                          title: 'Filmlar',
                                          items: movieItems,
                                          isWideCard: false,
                                          onTapItem: _openDetails,
                                        ),
                                      ),
                                    if (seriesItems.isNotEmpty)
                                      SliverToBoxAdapter(
                                        child: _MediaRowSection(
                                          title: 'Seriallar',
                                          items: seriesItems,
                                          isWideCard: false,
                                          onTapItem: _openDetails,
                                        ),
                                      ),
                                  ] else
                                    SliverPadding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16),
                                      sliver: SliverGrid(
                                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount:
                                              MediaQuery.of(context).size.width > 650 ? 4 : 2,
                                          crossAxisSpacing: 12,
                                          mainAxisSpacing: 12,
                                          childAspectRatio:
                                              _selectedCategory == 'Jonli TV' ? 1.55 : 0.78,
                                        ),
                                        delegate: SliverChildBuilderDelegate(
                                          (context, index) {
                                            final item = filteredItems[index];
                                            return _PosterCard(
                                              item: item,
                                              isWide: _selectedCategory == 'Jonli TV',
                                              onTap: () => item.isLive
                                                  ? _openPlayer(item)
                                                  : _openDetails(item),
                                            );
                                          },
                                          childCount: filteredItems.length,
                                        ),
                                      ),
                                    ),
                                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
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

class _HeroBanner extends StatelessWidget {
  final MediaItem item;
  final VoidCallback onPlay;
  final VoidCallback onDetails;

  const _HeroBanner({
    required this.item,
    required this.onPlay,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 650;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: isWide ? 240 : 210,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [item.colorStart, item.colorEnd, const Color(0xFF090B10)],
          ),
          border: Border.all(color: Colors.white12),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (item.posterUrl.isNotEmpty)
              Image.network(
                item.posterUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x33000000), Color(0xCC090B10)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE50914),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.isLive ? 'JONLI EFIR' : 'YANGI QO\'SHILDI',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isWide ? 30 : 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.year} • ${item.quality} • ★ ${item.rating}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TvFocusable(
                        borderRadius: 10,
                        onPressed: onPlay,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE50914),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow, size: 20),
                              SizedBox(width: 4),
                              Text('Tomosha qilish', style: TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      TvFocusable(
                        borderRadius: 10,
                        onPressed: onDetails,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text('Batafsil', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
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
}

class _MediaRowSection extends StatelessWidget {
  final String title;
  final List<MediaItem> items;
  final bool isWideCard;
  final ValueChanged<MediaItem> onTapItem;

  const _MediaRowSection({
    required this.title,
    required this.items,
    required this.isWideCard,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: isWideCard ? 132 : 198,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                return SizedBox(
                  width: isWideCard ? 225 : 140,
                  child: _PosterCard(
                    item: item,
                    isWide: isWideCard,
                    onTap: () => onTapItem(item),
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

class _PosterCard extends StatelessWidget {
  final MediaItem item;
  final bool isWide;
  final VoidCallback onTap;

  const _PosterCard({
    required this.item,
    required this.isWide,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      borderRadius: 14,
      onPressed: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [item.colorStart, item.colorEnd],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (item.posterUrl.isNotEmpty)
                Image.network(
                  item.posterUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x22000000), Color(0xCC000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (item.isLive)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE50914),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.circle, size: 7, color: Colors.white),
                                SizedBox(width: 4),
                                Text('JONLI', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '★ ${item.rating}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFFF59E0B),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        Text(item.quality, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          item.isLive ? Icons.live_tv : Icons.play_circle_fill,
                          size: isWide ? 28 : 34,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DetailsScreen extends StatelessWidget {
  final MediaItem item;

  const DetailsScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [item.colorStart, item.colorEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (item.posterUrl.isNotEmpty)
                      Image.network(
                        item.posterUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    Container(color: Colors.black38),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          item.title,
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${item.category} • ${item.year} • ${item.quality} • ★ ${item.rating}',
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 12),
            Text(
              item.description.isEmpty ? 'Tavsif qo\'shilmagan.' : item.description,
              style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.white),
            ),
            const SizedBox(height: 24),
            TvFocusable(
              borderRadius: 12,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PlayerScreen(item: item)),
                );
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE50914),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.play_arrow, size: 24),
                    SizedBox(width: 6),
                    Text('Tomosha qilish', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

class SearchScreen extends StatefulWidget {
  final List<MediaItem> items;

  const SearchScreen({super.key, required this.items});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.items
        .where((item) => item.title.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B10),
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            hintText: 'Film yoki kanal qidiring...',
            border: InputBorder.none,
          ),
        ),
      ),
      body: results.isEmpty
          ? const Center(
              child: Text('Hech narsa topilmadi', style: TextStyle(color: Colors.white54)),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: results.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = results[index];
                return ListTile(
                  tileColor: const Color(0xFF141821),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(
                    item.isLive ? Icons.live_tv : Icons.movie,
                    color: const Color(0xFFE50914),
                  ),
                  title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${item.category} • ${item.quality}'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => item.isLive
                            ? PlayerScreen(item: item)
                            : DetailsScreen(item: item),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

class TvFocusable extends StatefulWidget {
  final Widget child;
  final VoidCallback onPressed;
  final double borderRadius;

  const TvFocusable({
    super.key,
    required this.child,
    required this.onPressed,
    this.borderRadius = 12,
  });

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (val) => setState(() => _focused = val),
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter)) {
          widget.onPressed();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _focused ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 140),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: _focused ? Colors.white : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class PlayerScreen extends StatefulWidget {
  final MediaItem item;

  const PlayerScreen({super.key, required this.item});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _error = false;
  bool _showControls = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _initPlayer();
  }

  void _initPlayer() {
    setState(() => _error = false);
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.item.streamUrl));
    _controller = c;
    c.addListener(_onPlayerUpdate);
    c.initialize().then((_) {
      if (!mounted) return;
      c.play();
      _startHideTimer();
      setState(() {});
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _error = true);
    });
  }

  void _onPlayerUpdate() {
    if (mounted) setState(() {});
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _startHideTimer();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
      setState(() => _showControls = true);
    } else {
      c.play();
      _startHideTimer();
      setState(() {});
    }
  }

  void _seekRelative(int seconds) {
    final c = _controller;
    if (c == null || !c.value.isInitialized || widget.item.isLive) return;
    final target = c.value.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > c.value.duration ? c.value.duration : target);
    c.seekTo(clamped);
    setState(() => _showControls = true);
    _startHideTimer();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;
    final pos = ready ? c.value.position : Duration.zero;
    final dur = ready ? c.value.duration : Duration.zero;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.mediaPlayPause) {
              _togglePlay();
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              _seekRelative(10);
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              _seekRelative(-10);
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: _toggleControls,
          child: Stack(
            children: [
              Center(
                child: _error
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Video ochilmadi. Internetni tekshiring.',
                            style: TextStyle(color: Colors.white70, fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _initPlayer,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE50914),
                            ),
                            child: const Text('Qayta urinish'),
                          ),
                        ],
                      )
                    : ready
                        ? AspectRatio(
                            aspectRatio: c.value.aspectRatio,
                            child: VideoPlayer(c),
                          )
                        : const CircularProgressIndicator(color: Color(0xFFE50914)),
              ),
              if (_showControls) ...[
                Positioned.fill(child: Container(color: Colors.black38)),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white, size: 28),
                        onPressed: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.item.title,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (widget.item.isLive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE50914),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text('JONLI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                ),
                if (ready)
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.item.isLive)
                          IconButton(
                            iconSize: 38,
                            color: Colors.white,
                            icon: const Icon(Icons.replay_10),
                            onPressed: () => _seekRelative(-10),
                          ),
                        const SizedBox(width: 24),
                        IconButton(
                          iconSize: 60,
                          color: Colors.white,
                          icon: Icon(
                            c.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                          ),
                          onPressed: _togglePlay,
                        ),
                        const SizedBox(width: 24),
                        if (!widget.item.isLive)
                          IconButton(
                            iconSize: 38,
                            color: Colors.white,
                            icon: const Icon(Icons.forward_10),
                            onPressed: () => _seekRelative(10),
                          ),
                      ],
                    ),
                  ),
                if (ready && !widget.item.isLive && dur.inSeconds > 0)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Row(
                      children: [
                        Text(_fmt(pos), style: const TextStyle(fontSize: 12)),
                        Expanded(
                          child: Slider(
                            activeColor: const Color(0xFFE50914),
                            inactiveColor: Colors.white30,
                            value: pos.inSeconds.clamp(0, dur.inSeconds).toDouble(),
                            max: dur.inSeconds.toDouble(),
                            onChanged: (v) {
                              c.seekTo(Duration(seconds: v.toInt()));
                              _startHideTimer();
                            },
                          ),
                        ),
                        Text(_fmt(dur), style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
