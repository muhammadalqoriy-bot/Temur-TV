import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

const String supabaseUrl = 'https://txnopujjrihrxptstolo.supabase.co';
const String supabaseKey = 'sb_publishable__iTh91eOVkFwS5J5j3k3kw_btpRE-ec';

class TvCountry {
  final String code;
  final String name;
  final String flag;

  const TvCountry(this.code, this.name, this.flag);
}

const List<TvCountry> tvCountries = [
  TvCountry('own', "O'z kanallarim", '⭐'),
  TvCountry('uz', "O'zbekiston", '🇺🇿'),
  TvCountry('ru', 'Rossiya', '🇷🇺'),
  TvCountry('tr', 'Turkiya', '🇹🇷'),
  TvCountry('kz', "Qozog'iston", '🇰🇿'),
  TvCountry('tj', 'Tojikiston', '🇹🇯'),
  TvCountry('kg', "Qirg'iziston", '🇰🇬'),
  TvCountry('az', 'Ozarbayjon', '🇦🇿'),
  TvCountry('us', 'AQSh', '🇺🇸'),
  TvCountry('uk', 'Buyuk Britaniya', '🇬🇧'),
  TvCountry('de', 'Germaniya', '🇩🇪'),
  TvCountry('kr', 'Janubiy Koreya', '🇰🇷'),
  TvCountry('jp', 'Yaponiya', '🇯🇵'),
  TvCountry('fr', 'Fransiya', '🇫🇷'),
  TvCountry('ae', 'BAA', '🇦🇪'),
  TvCountry('in', 'Hindiston', '🇮🇳'),
  TvCountry('sa', 'Saudiya', '🇸🇦'),
  TvCountry('cn', 'Xitoy', '🇨🇳'),
  TvCountry('br', 'Braziliya', '🇧🇷'),
  TvCountry('it', 'Italiya', '🇮🇹'),
  TvCountry('es', 'Ispaniya', '🇪🇸'),
];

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
        return const Color(0xFF3F3F46);
    }
  }

  Color get colorEnd => const Color(0xFF141418);
}

class WatchProgress {
  final int positionMs;
  final int durationMs;
  final int updatedAt;

  const WatchProgress({
    required this.positionMs,
    required this.durationMs,
    required this.updatedAt,
  });

  double get ratio =>
      durationMs > 0 ? (positionMs / durationMs).clamp(0.0, 1.0) : 0.0;

  bool get isUnfinished =>
      durationMs > 0 && positionMs >= 5000 && ratio < 0.92;

  Map<String, dynamic> toJson() => {
        'positionMs': positionMs,
        'durationMs': durationMs,
        'updatedAt': updatedAt,
      };

  factory WatchProgress.fromJson(Map<String, dynamic> j) => WatchProgress(
        positionMs: (j['positionMs'] as num?)?.toInt() ?? 0,
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
        updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class WatchProgressStore {
  static const String _key = 'watch_progress_v1';

      static Future<dynamic> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (k, v) => MapEntry(k, WatchProgress.fromJson(v as Map<String, dynamic>)),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(String itemId, Duration pos, Duration dur) async {
    if (dur.inMilliseconds <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final all = await loadAll();
    final ratio = pos.inMilliseconds / dur.inMilliseconds;
    if (ratio >= 0.92) {
      all.remove(itemId);
    } else if (pos.inMilliseconds >= 5000) {
      all[itemId] = WatchProgress(
        positionMs: pos.inMilliseconds,
        durationMs: dur.inMilliseconds,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      );
    } else {
      return;
    }
    final encoded = jsonEncode(all.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(_key, encoded);
  }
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

Future<List<MediaItem>> fetchCountryChannels(String countryCode) async {
  final uri = Uri.parse('https://iptv-org.github.io/iptv/countries/$countryCode.m3u');
  final res = await http.get(uri).timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) {
    throw Exception('Kanal ro\'yxati topilmadi (${res.statusCode})');
  }
  final content = utf8.decode(res.bodyBytes, allowMalformed: true);
  final lines = const LineSplitter().convert(content);
  final logoRegex = RegExp(r'tvg-logo="([^"]*)"');
  final List<MediaItem> result = [];

  String pendingName = '';
  String pendingLogo = '';

  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final commaIdx = line.lastIndexOf(',');
      pendingName = commaIdx >= 0 ? line.substring(commaIdx + 1).trim() : 'TV Kanal';
      final match = logoRegex.firstMatch(line);
      pendingLogo = match != null ? (match.group(1) ?? '').trim() : '';
    } else if (!line.startsWith('#') &&
        (line.startsWith('http://') || line.startsWith('https://'))) {
      if (pendingName.isNotEmpty) {
        result.add(MediaItem(
          id: 'tv_${countryCode}_${result.length}',
          title: pendingName,
          category: 'Jonli TV',
          year: 'LIVE',
          rating: countryCode.toUpperCase(),
          quality: 'HLS',
          description: '',
          streamUrl: line,
          posterUrl: pendingLogo,
          isLive: true,
        ));
      }
      pendingName = '';
      pendingLogo = '';
    }
  }
  return result;
}

String formatDuration(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}

class TemurTvApp extends StatelessWidget {
  const TemurTvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Temur TV',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF050507),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFE50914),
          secondary: Color(0xFFFF7A00),
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  List<MediaItem> _items = [];
  Map<String, WatchProgress> _progress = {};
  bool _loading = true;
  String? _error;
  bool _showPremiereBanner = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadProgress() async {
    final p = await WatchProgressStore.loadAll();
    if (!mounted) return;
    setState(() => _progress = p);
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await fetchCatalog();
      final p = await WatchProgressStore.loadAll();
      if (!mounted) return;
      setState(() {
        _items = list;
        _progress = p;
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

  Future<void> _openDetails(MediaItem item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailsScreen(
          item: item,
          progress: _progress[item.id],
        ),
      ),
    );
    await _loadProgress();
  }

  Future<void> _openPlayer(MediaItem item, {Duration? startPosition}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(item: item, startPosition: startPosition),
      ),
    );
    await _loadProgress();
  }

  List<MediaItem> _unfinishedItems() {
    final list = _items.where((item) {
      if (item.isLive) return false;
      final p = _progress[item.id];
      return p != null && p.isUnfinished;
    }).toList();
    list.sort((a, b) {
      final ta = _progress[a.id]?.updatedAt ?? 0;
      final tb = _progress[b.id]?.updatedAt ?? 0;
      return tb.compareTo(ta);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: Stack(
        children: [
          Positioned.fill(child: _buildCurrentTab()),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: _FloatingBottomNav(
                currentIndex: _tabIndex,
                onChanged: (i) => setState(() => _tabIndex = i),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTab() {
    if (_tabIndex == 1) {
      return SearchTab(
        items: _items,
        onOpen: (item) => item.isLive ? _openPlayer(item) : _openDetails(item),
      );
    }
    if (_tabIndex == 2) {
      final collection = _items.where((e) => !e.isLive).toList();
      return GridTab(
        title: "To'plam",
        items: collection,
        isLiveGrid: false,
        onRefresh: _loadData,
        onOpen: _openDetails,
      );
    }
    if (_tabIndex == 3) {
      final ownTv = _items.where((e) => e.isLive || e.category == 'Jonli TV').toList();
      return CountryTvTab(
        ownChannels: ownTv,
        onPlay: _openPlayer,
      );
    }
    if (_tabIndex == 4) {
      return ProfileTab(
        totalItems: _items.length,
        movieCount: _items.where((e) => e.category == 'Filmlar').length,
        tvCount: _items.where((e) => e.isLive || e.category == 'Jonli TV').length,
        onRefresh: _loadData,
      );
    }
    return _buildHomeTab();
  }

  Widget _buildHomeTab() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE50914)),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Katalog yuklanmadi.\nInternet va Supabase sozlamasini tekshiring.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE50914)),
              child: const Text('Qayta urinish'),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Hozircha film yoki kanal qo'shilmagan."),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE50914)),
              child: const Text('Yangilash'),
            ),
          ],
        ),
      );
    }

    final featured = _items.first;
    final movies = _items.where((e) => e.category == 'Filmlar').toList();
    final continueItems = _unfinishedItems();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: const Color(0xFFE50914),
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 110),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Color(0xFF050507),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'TEMUR.TV',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return TvFocusable(
                    borderRadius: 40,
                    onPressed: () => item.isLive ? _openPlayer(item) : _openDetails(item),
                    child: SizedBox(
                      width: 74,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.8),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFFFF8C00), Color(0xFFFF1E56)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Color(0xFF050507),
                                shape: BoxShape.circle,
                              ),
                              child: ClipOval(
                                child: SizedBox(
                                  width: 62,
                                  height: 62,
                                  child: item.posterUrl.isNotEmpty
                                      ? Image.network(
                                          item.posterUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            color: const Color(0xFF3A3A3D),
                                            child: Icon(
                                              item.isLive ? Icons.live_tv : Icons.movie,
                                              color: Colors.white54,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          color: const Color(0xFF3A3A3D),
                                          child: Icon(
                                            item.isLive ? Icons.live_tv : Icons.movie,
                                            color: Colors.white54,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11.5, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            TvFocusable(
              borderRadius: 0,
              onPressed: () => featured.isLive ? _openPlayer(featured) : _openDetails(featured),
              child: Column(
                children: [
                  SizedBox(
                    height: 205,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [featured.colorStart, featured.colorEnd],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        ),
                        if (featured.posterUrl.isNotEmpty)
                          Image.network(
                            featured.posterUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                    color: const Color(0xFF18181C),
                    child: Text(
                      featured.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            if (continueItems.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Davom eting',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: continueItems.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final item = continueItems[index];
                    final prog = _progress[item.id]!;
                    final posText = formatDuration(Duration(milliseconds: prog.positionMs));
                    return SizedBox(
                      width: 192,
                      child: TvFocusable(
                        borderRadius: 10,
                        onPressed: () => _openPlayer(
                          item,
                          startPosition: Duration(milliseconds: prog.positionMs),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [item.colorStart, item.colorEnd],
                                  ),
                                ),
                              ),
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
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    posText,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(Icons.play_arrow, size: 18, color: Colors.white),
                                ),
                              ),
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 10,
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  height: 3,
                                  color: Colors.white24,
                                  child: FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: prog.ratio,
                                    child: Container(color: const Color(0xFFE50914)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            if (_showPremiereBanner)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 18, 14, 6),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF171214),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF4A191D)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE50914),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.local_fire_department, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Premyerani o'tkazib yubormang",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Bugungi premyera hali efirda',
                              style: TextStyle(fontSize: 12.5, color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white60),
                        onPressed: () => setState(() => _showPremiereBanner = false),
                      ),
                    ],
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 16, 14, 10),
              child: Text(
                'Janrlar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
            SizedBox(
              height: 76,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  _GenreCard(
                    title: 'Filmlar',
                    color: const Color(0xFF7F1D1D),
                    onTap: () => setState(() => _tabIndex = 2),
                  ),
                  const SizedBox(width: 10),
                  _GenreCard(
                    title: 'Seriallar',
                    color: const Color(0xFF4C1D95),
                    onTap: () => setState(() => _tabIndex = 2),
                  ),
                  const SizedBox(width: 10),
                  _GenreCard(
                    title: 'Jonli TV',
                    color: const Color(0xFF1E3A8A),
                    onTap: () => setState(() => _tabIndex = 3),
                  ),
                  const SizedBox(width: 10),
                  _GenreCard(
                    title: 'Qidiruv',
                    color: const Color(0xFF065F46),
                    onTap: () => setState(() => _tabIndex = 1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 22, 14, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tarjima kinolar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _tabIndex = 2),
                    child: const Text(
                      "Barchasini ko'rish →",
                      style: TextStyle(fontSize: 13, color: Colors.white60),
                    ),
                  ),
                ],
              ),
            ),
            if (movies.isNotEmpty)
              SizedBox(
                height: 185,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: movies.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final item = movies[index];
                    return SizedBox(
                      width: 130,
                      child: TvFocusable(
                        borderRadius: 12,
                        onPressed: () => _openDetails(item),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [item.colorStart, item.colorEnd],
                                  ),
                                ),
                              ),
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
                                    colors: [Color(0x11000000), Color(0xCC000000)],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 8,
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CountryTvTab extends StatefulWidget {
  final List<MediaItem> ownChannels;
  final Future<void> Function(MediaItem item) onPlay;

  const CountryTvTab({
    super.key,
    required this.ownChannels,
    required this.onPlay,
  });

  @override
  State<CountryTvTab> createState() => _CountryTvTabState();
}

class _CountryTvTabState extends State<CountryTvTab> {
  final Map<String, List<MediaItem>> _cache = {};
  String _selectedCode = 'uz';
  String _search = '';
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectCountry('uz');
  }

  Future<void> _selectCountry(String code) async {
    setState(() {
      _selectedCode = code;
      _error = null;
    });
    if (code == 'own' || _cache.containsKey(code)) {
      return;
    }
    setState(() => _loading = true);
    try {
      final list = await fetchCountryChannels(code);
      if (!mounted) return;
      setState(() {
        _cache[code] = list;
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

  @override
  Widget build(BuildContext context) {
    final source = _selectedCode == 'own'
        ? widget.ownChannels
        : (_cache[_selectedCode] ?? []);
    final channels = _search.isEmpty
        ? source
        : source
            .where((c) => c.title.toLowerCase().contains(_search.toLowerCase()))
            .toList();

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const Text(
                  'Jonli TV',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                if (!_loading && _error == null)
                  Text(
                    '(${channels.length})',
                    style: const TextStyle(color: Colors.white54, fontSize: 15),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: tvCountries.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final c = tvCountries[i];
                final selected = _selectedCode == c.code;
                return TvFocusable(
                  borderRadius: 22,
                  onPressed: () => _selectCountry(c.code),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFFE50914) : const Color(0xFF1A1B22),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      '${c.flag} ${c.name}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : Colors.white70,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Kanal nomini qidiring...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: const Color(0xFF15161C),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFE50914)),
                  )
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Kanallar yuklanmadi. Internetni tekshiring.',
                              style: TextStyle(color: Colors.white70),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: () {
                                _cache.remove(_selectedCode);
                                _selectCountry(_selectedCode);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE50914),
                              ),
                              child: const Text('Qayta urinish'),
                            ),
                          ],
                        ),
                      )
                    : channels.isEmpty
                        ? const Center(
                            child: Text(
                              'Bu davlatda kanal topilmadi',
                              style: TextStyle(color: Colors.white54),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 110),
                            itemCount: channels.length,
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount:
                                  MediaQuery.of(context).size.width > 650 ? 4 : 2,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 1.4,
                            ),
                            itemBuilder: (context, i) {
                              final item = channels[i];
                              return TvFocusable(
                                borderRadius: 12,
                                onPressed: () => widget.onPlay(item),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF14151B),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Center(
                                          child: item.posterUrl.isNotEmpty
                                              ? Image.network(
                                                  item.posterUrl,
                                                  fit: BoxFit.contain,
                                                  errorBuilder: (_, __, ___) => const Icon(
                                                    Icons.live_tv,
                                                    color: Colors.white54,
                                                    size: 32,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.live_tv,
                                                  color: Colors.white54,
                                                  size: 32,
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFE50914),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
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

class _GenreCard extends StatelessWidget {
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _GenreCard({
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      borderRadius: 14,
      onPressed: onTap,
      child: Container(
        width: 128,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            colors: [color, const Color(0xFF141418)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.white12),
        ),
        child: Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _FloatingBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const _FloatingBottomNav({
    required this.currentIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final items = const [
      (Icons.home_outlined, Icons.home_rounded, 'Asosiy'),
      (Icons.search, Icons.search, 'Qidiruv'),
      (Icons.layers_outlined, Icons.layers, "To'plam"),
      (Icons.tv_outlined, Icons.tv, 'TV'),
      (Icons.person_outline, Icons.person, 'Profil'),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: const Color(0xBB181A20),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final active = currentIndex == i;
              final entry = items[i];
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active ? Colors.white : Colors.white38,
                            width: active ? 1.8 : 1.0,
                          ),
                          color: active ? const Color(0x28FFFFFF) : Colors.transparent,
                        ),
                        child: Icon(
                          active ? entry.$2 : entry.$1,
                          size: 19,
                          color: active ? Colors.white : Colors.white60,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.$3,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                          color: active ? Colors.white : Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class SearchTab extends StatefulWidget {
  final List<MediaItem> items;
  final ValueChanged<MediaItem> onOpen;

  const SearchTab({super.key, required this.items, required this.onOpen});

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = widget.items
        .where((e) => e.title.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Film yoki kanal qidiring...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: const Color(0xFF15161C),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? const Center(
                    child: Text('Hech narsa topilmadi', style: TextStyle(color: Colors.white54)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 110),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final item = results[i];
                      return ListTile(
                        tileColor: const Color(0xFF15161C),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: Icon(
                          item.isLive ? Icons.live_tv : Icons.movie,
                          color: const Color(0xFFE50914),
                        ),
                        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${item.category} • ${item.quality}'),
                        onTap: () => widget.onOpen(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class GridTab extends StatelessWidget {
  final String title;
  final List<MediaItem> items;
  final bool isLiveGrid;
  final Future<void> Function() onRefresh;
  final ValueChanged<MediaItem> onOpen;

  const GridTab({
    super.key,
    required this.title,
    required this.items,
    required this.isLiveGrid,
    required this.onRefresh,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: const Color(0xFFE50914),
        onRefresh: onRefresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              ),
            ),
            if (items.isEmpty)
              const SliverFillRemaining(
                child: Center(
                  child: Text("Hozircha ma'lumot yo'q", style: TextStyle(color: Colors.white54)),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 110),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.of(context).size.width > 650 ? 4 : 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: isLiveGrid ? 1.5 : 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final item = items[i];
                      return TvFocusable(
                        borderRadius: 12,
                        onPressed: () => onOpen(item),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [item.colorStart, item.colorEnd],
                                  ),
                                ),
                              ),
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
                                    colors: [Color(0x11000000), Color(0xCC000000)],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 8,
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    childCount: items.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ProfileTab extends StatelessWidget {
  final int totalItems;
  final int movieCount;
  final int tvCount;
  final Future<void> Function() onRefresh;

  const ProfileTab({
    super.key,
    required this.totalItems,
    required this.movieCount,
    required this.tvCount,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Profil', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF15161C),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 26,
                    backgroundColor: Color(0xFFE50914),
                    child: Icon(Icons.person, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TEMUR.TV', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(
                        'Jami: $totalItems  •  Filmlar: $movieCount  •  TV: $tvCount',
                        style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Katalogni yangilash'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE50914),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DetailsScreen extends StatelessWidget {
  final MediaItem item;
  final WatchProgress? progress;

  const DetailsScreen({super.key, required this.item, this.progress});

  @override
  Widget build(BuildContext context) {
    final canResume = progress != null && progress!.isUnfinished;
    final resumePos = canResume ? Duration(milliseconds: progress!.positionMs) : null;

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
                height: 210,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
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
                    Container(color: Colors.black38),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          item.title,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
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
              item.description.isEmpty ? "Tavsif qo'shilmagan." : item.description,
              style: const TextStyle(fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 24),
            TvFocusable(
              borderRadius: 12,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PlayerScreen(item: item, startPosition: resumePos),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE50914),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.play_arrow, size: 24),
                    const SizedBox(width: 6),
                    Text(
                      canResume
                          ? 'Davom ettirish (${formatDuration(resumePos!)})'
                          : 'Tomosha qilish',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                width: 2.2,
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
  final Duration? startPosition;

  const PlayerScreen({super.key, required this.item, this.startPosition});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _error = false;
  bool _showControls = true;
  Timer? _hideTimer;
  Timer? _saveTimer;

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
    c.initialize().then((_) async {
      if (!mounted) return;
      final start = widget.startPosition;
      if (start != null && !widget.item.isLive && start < c.value.duration) {
        await c.seekTo(start);
      }
      await c.play();
      _startHideTimer();
      if (!widget.item.isLive) {
        _saveTimer?.cancel();
        _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) => _persistProgress());
      }
      setState(() {});
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _error = true);
    });
  }

  void _persistProgress() {
    final c = _controller;
    if (widget.item.isLive || c == null || !c.value.isInitialized) return;
    WatchProgressStore.save(widget.item.id, c.value.position, c.value.duration);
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
      _persistProgress();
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
    _persistProgress();
    setState(() => _showControls = true);
    _startHideTimer();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _hideTimer?.cancel();
    _persistProgress();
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
                        onPressed: () {
                          _persistProgress();
                          Navigator.pop(context);
                        },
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
                        Text(formatDuration(pos), style: const TextStyle(fontSize: 12)),
                        Expanded(
                          child: Slider(
                            activeColor: const Color(0xFFE50914),
                            inactiveColor: Colors.white30,
                            value: pos.inSeconds.clamp(0, dur.inSeconds).toDouble(),
                            max: dur.inSeconds.toDouble(),
                            onChanged: (v) {
                              c.seekTo(Duration(seconds: v.toInt()));
                              _persistProgress();
                              _startHideTimer();
                            },
                          ),
                        ),
                        Text(formatDuration(dur), style: const TextStyle(fontSize: 12)),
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
