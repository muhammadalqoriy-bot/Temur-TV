import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'admin_and_update.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

const String supabaseUrl = 'https://txnopujjrihrxptstolo.supabase.co';
const String supabasePublishableKey =
    'sb_publishable__iTh91eOVkFwS5J5j3k3kw_btpRE-ec';

const Color kBg = Color(0xFF000000);
const Color kSurface = Color(0xFF141417);
const Color kCard = Color(0xFF1C1C21);
const Color kRed = Color(0xFFE50914);
const Color kBorder = Color(0xFF26262C);

void main()  {
@pragma('vm:entry-point')
Future _firebaseBgHandler(RemoteMessage message) async {}

Future main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_firebaseBgHandler);
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission();
    await fcm.subscribeToTopic('all_users');
  } catch (_) {}
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const TemurTvApp());
}

class TemurTvApp extends StatelessWidget {
  const TemurTvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Temur TV',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(
          primary: kRed,
          secondary: kRed,
          surface: kSurface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kBg,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: const AppBootstrapScreen(),
    );
  }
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
  final DateTime? createdAt;

  const MediaItem({
    required this.id,
    required this.title,
    required this.category,
    required this.year,
    required this.rating,
    required this.quality,
    required this.description,
    required this.streamUrl,
    required this.posterUrl,
    required this.isLive,
    this.createdAt,
  });

  factory MediaItem.fromJson(Map j) {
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
      createdAt: j['created_at'] != null
          ? DateTime.tryParse(j['created_at'].toString())
          : null,
    );
  }

  bool get isFreshPremiere {
    if (isLive || createdAt == null) return false;
    final diff = DateTime.now().toUtc().difference(createdAt!.toUtc());
    return diff.inHours < 72 && !diff.isNegative;
  }
}

class WatchProgress {
  final String itemId;
  final int positionMs;
  final int durationMs;
  final int updatedAtMs;

  const WatchProgress({
    required this.itemId,
    required this.positionMs,
    required this.durationMs,
    required this.updatedAtMs,
  });

  double get ratio =>
      durationMs <= 0 ? 0.0 : (positionMs / durationMs).clamp(0.0, 1.0);

  bool get isUnfinished => durationMs > 0 && positionMs >= 5000 && ratio < 0.92;

  Map toJson() => {
        'positionMs': positionMs,
        'durationMs': durationMs,
        'updatedAtMs': updatedAtMs,
      };

  factory WatchProgress.fromJson(String id, Map j) {
    return WatchProgress(
      itemId: id,
      positionMs: (j['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (j['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class WatchProgressStore {
  static const String _key = 'watch_progress_v1';

  static Future loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return <String, WatchProgress>{};
      final decoded = jsonDecode(raw);
      final map = <String, WatchProgress>{};
      if (decoded is Map) {
        decoded.forEach((k, v) {
          if (v is Map) {
            map[k.toString()] = WatchProgress.fromJson(k.toString(), v);
          }
        });
      }
      return map;
    } catch (_) {
      return <String, WatchProgress>{};
    }
  }

  static Future save(String itemId, Duration pos, Duration dur) async {
    if (dur.inMilliseconds <= 0) return;
    try {
      final all = (await loadAll()) as Map;
      final posMs = pos.inMilliseconds.clamp(0, dur.inMilliseconds);
      all[itemId] = WatchProgress(
        itemId: itemId,
        positionMs: posMs,
        durationMs: dur.inMilliseconds,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      final encoded = {};
      all.forEach((k, v) => encoded[k.toString()] = (v as WatchProgress).toJson());
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(encoded));
    } catch (_) {}
  }

  static Future clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class FavoritesStore {
  static const String _key = 'favorites_v1';

  static Future<Set<String>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_key) ?? <String>[];
      return list.toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<bool> toggle(String itemId) async {
    final all = await loadAll();
    bool added;
    if (all.contains(itemId)) {
      all.remove(itemId);
      added = false;
    } else {
      all.add(itemId);
      added = true;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, all.toList());
    return added;
  }
}

class SupabaseApi {
  static Future<List<MediaItem>> fetchMedia() async {
    try {
      final uri =
          Uri.parse('$supabaseUrl/rest/v1/media_items?select=*&order=id.desc');
      final res = await http.get(
        uri,
        headers: {
          'apikey': supabasePublishableKey,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is List) {
          return data
              .where((e) => e is Map)
              .map((e) => MediaItem.fromJson(e as Map))
              .where((e) => e.streamUrl.trim().isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}
    return <MediaItem>[];
  }

  static Future fetchCollections() async {
    try {
      final uri =
          Uri.parse('$supabaseUrl/rest/v1/collections?select=*&order=id.desc');
      final res = await http.get(
        uri,
        headers: {
          'apikey': supabasePublishableKey,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is List) return data;
      }
    } catch (_) {}
    return [];
  }

  static Future fetchHiddenChannels() async {
    try {
      final uri =
          Uri.parse('$supabaseUrl/rest/v1/hidden_channels?select=channel_key');
      final res = await http.get(
        uri,
        headers: {
          'apikey': supabasePublishableKey,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is List) {
          return data.map((e) => (e['channel_key'] ?? '').toString()).toList();
        }
      }
    } catch (_) {}
    return [];
  }
}

class TvCountry {
  final String code;
  final String name;
  final String flag;

  const TvCountry(this.code, this.name, this.flag);
}

const List<TvCountry> kTvCountries = [
  TvCountry('own', "O'z kanallarim", '⭐'),
  TvCountry('uz', "O'zbekiston", '🇺🇿'),
  TvCountry('ru', 'Rossiya', '🇷🇺'),
  TvCountry('tr', 'Turkiya', '🇹🇷'),
  TvCountry('kz', "Qozog'iston", '🇰🇿'),
  TvCountry('tj', 'Tojikiston', '🇹🇯'),
  TvCountry('kg', "Qirg'iziston", '🇰🇬'),
  TvCountry('az', 'Ozarbayjon', '🇦🇿'),
  TvCountry('us', 'AQSH', '🇺🇸'),
  TvCountry('uk', 'Buyuk Britaniya', '🇬🇧'),
  TvCountry('de', 'Germaniya', '🇩🇪'),
  TvCountry('kr', 'Koreya', '🇰🇷'),
  TvCountry('jp', 'Yaponiya', '🇯🇵'),
  TvCountry('fr', 'Fransiya', '🇫🇷'),
  TvCountry('ae', 'BAA', '🇦🇪'),
  TvCountry('in', 'Hindiston', '🇮🇳'),
  TvCountry('sa', 'Saudiya Arabistoni', '🇸🇦'),
  TvCountry('cn', 'Xitoy', '🇨🇳'),
  TvCountry('br', 'Braziliya', '🇧🇷'),
  TvCountry('it', 'Italiya', '🇮🇹'),
  TvCountry('es', 'Ispaniya', '🇪🇸'),
];

class IptvLoader {
  static final Map _cache = {};

  static Future<List<MediaItem>> loadCountry(TvCountry country) async {
    if (_cache.containsKey(country.code)) {
      return _cache[country.code] as List<MediaItem>;
    }
    try {
      final url = 'https://iptv-org.github.io/iptv/countries/${country.code}.m3u';
      final res =
          await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return <MediaItem>[];
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      final lines = text.split('\n');
      final items = <MediaItem>[];
      String pendingName = '';
      String pendingLogo = '';
      int idx = 0;

      for (final raw in lines) {
        final line = raw.trim();
        if (line.startsWith('#EXTINF:')) {
          final logoMatch = RegExp(r'tvg-logo="([^"]*)"').firstMatch(line);
          pendingLogo = logoMatch?.group(1) ?? '';
          final commaIdx = line.lastIndexOf(',');
          pendingName =
              commaIdx != -1 ? line.substring(commaIdx + 1).trim() : 'TV Kanal';
        } else if (line.isNotEmpty && !line.startsWith('#')) {
          idx++;
          items.add(
            MediaItem(
              id: 'iptv_${country.code}_$idx',
              title: pendingName.isEmpty ? 'TV Kanal $idx' : pendingName,
              category: country.name,
              year: 'LIVE',
              rating: 'TV',
              quality: 'LIVE',
              description: '${country.name} jonli telekanali',
              streamUrl: line,
              posterUrl: pendingLogo,
              isLive: true,
            ),
          );
          pendingName = '';
          pendingLogo = '';
        }
      }
      _cache[country.code] = items;
      return items;
    } catch (_) {
      return <MediaItem>[];
    }
  }
}

Widget buildBrandLogo({double size = 110}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.24),
    child: Image.asset(
      'assets/logo.jpg',
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: kRed.withValues(alpha: 0.35),
              blurRadius: 24,
            ),
          ],
        ),
        child: Icon(
          Icons.play_arrow_rounded,
          color: Colors.black,
          size: size * 0.62,
        ),
      ),
    ),
  );
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

Future<void> showExitConfirmationDialog(BuildContext context) async {
  final shouldExit = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF1A1A1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kRed.withValues(alpha: 0.14),
              ),
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: kRed.withValues(alpha: 0.22),
                  ),
                  child: const Icon(
                    Icons.power_settings_new_rounded,
                    color: Color(0xFFFF4D57),
                    size: 26,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Ilovadan\nchiqmoqchimisiz?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              "Ko'rishni istalgan vaqtda to'xtagan joyingizdan davom ettirasiz.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Colors.white60,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B2B31),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text(
                        'Qolish',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text(
                        'Chiqish',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (shouldExit == true) {
    SystemNavigator.pop();
  }
}

class AppBootstrapScreen extends StatefulWidget {
  const AppBootstrapScreen({super.key});

  @override
  State<AppBootstrapScreen> createState() => _AppBootstrapScreenState();
}

class _AppBootstrapScreenState extends State<AppBootstrapScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future _boot() async {
    final results = await Future.wait([
      SupabaseApi.fetchMedia(),
      Future.delayed(const Duration(milliseconds: 1800)),
    ]);
    if (!mounted) return;
    final items = results[0] as List<MediaItem>;
    final freshPremieres = items.where((e) => e.isFreshPremiere).take(5).toList();

    if (freshPremieres.isNotEmpty) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => IntroStoriesScreen(
            stories: freshPremieres,
            allItems: items,
          ),
          transitionsBuilder: (_, a, __, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => MainShell(initialItems: items),
          transitionsBuilder: (_, a, __, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Stack(
          children: [
            Center(child: buildBrandLogo(size: 132)),
            const Positioned(
              bottom: 110,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.8,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class IntroStoriesScreen extends StatefulWidget {
  final List<MediaItem> stories;
  final List<MediaItem> allItems;
  final int initialIndex;
  final bool closeOnly;

  const IntroStoriesScreen({
    super.key,
    required this.stories,
    required this.allItems,
    this.initialIndex = 0,
    this.closeOnly = false,
  });

  @override
  State<IntroStoriesScreen> createState() => _IntroStoriesScreenState();
}

class _IntroStoriesScreenState extends State<IntroStoriesScreen> {
  late int _index;
  double _progress = 0.0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.stories.length - 1);
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _progress = 0.0;
    const tick = Duration(milliseconds: 50);
    const totalMs = 5000;
    _timer = Timer.periodic(tick, (t) {
      if (!mounted) return;
      setState(() {
        _progress += tick.inMilliseconds / totalMs;
        if (_progress >= 1.0) {
          _next();
        }
      });
    });
  }

  void _next() {
    if (_index < widget.stories.length - 1) {
      setState(() => _index++);
      _startTimer();
    } else {
      _close();
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
      _startTimer();
    } else {
      _startTimer();
    }
  }

  void _close() {
    _timer?.cancel();
    if (!mounted) return;
    if (widget.closeOnly) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MainShell(initialItems: widget.allItems),
        ),
      );
    }
  }

  void _openItem(MediaItem item) {
    _timer?.cancel();
    if (widget.closeOnly) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => PlayerScreen(item: item)),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MainShell(
            initialItems: widget.allItems,
            openOnStart: item,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.stories[_index];
    final subtitle = item.description.trim().isNotEmpty
        ? item.description.trim()
        : 'Yangi premyera — 72 soatlik tavsiya!';

    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final w = MediaQuery.of(context).size.width;
            if (details.localPosition.dx < w * 0.35) {
              _prev();
            } else {
              _next();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              children: [
                Row(
                  children: List.generate(widget.stories.length, (i) {
                    final val = i < _index
                        ? 1.0
                        : i == _index
                            ? _progress.clamp(0.0, 1.0)
                            : 0.0;
                    return Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: val,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 28),
                    onPressed: _close,
                  ),
                ),
                const Spacer(),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: item.posterUrl.isNotEmpty
                        ? Image.network(
                            item.posterUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _fallbackPoster(item.title),
                          )
                        : _fallbackPoster(item.title),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: Colors.white70),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _openItem(item),
                    child: const Text(
                      "Ko'rish",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallbackPoster(String title) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2B1014), Color(0xFF121216)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final List<MediaItem> initialItems;
  final MediaItem? openOnStart;

  const MainShell({
    super.key,
    required this.initialItems,
    this.openOnStart,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  List<MediaItem> _items = [];
  Map<String, WatchProgress> _progressMap = {};
  Set<String> _favorites = {};
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _items = widget.initialItems;
    _loadLocalState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => checkForAppUpdate(context));
    if (_items.isEmpty) _refreshAll();
    if (widget.openOnStart != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openPlayer(widget.openOnStart!);
      });
    }
  }

  Future _loadLocalState() async {
    final p = await WatchProgressStore.loadAll();
    final f = await FavoritesStore.loadAll();
    if (!mounted) return;
    setState(() {
      _progressMap = p as Map<String, WatchProgress>;
      _favorites = f;
    });
  }

  Future _refreshAll() async {
    setState(() => _loading = true);
    final items = await SupabaseApi.fetchMedia();
    final p = await WatchProgressStore.loadAll();
    final f = await FavoritesStore.loadAll();
    if (!mounted) return;
    setState(() {
      _items = items;
      _progressMap = p as Map<String, WatchProgress>;
      _favorites = f;
      _loading = false;
    });
  }

  Future _openPlayer(MediaItem item) async {
    final saved = _progressMap[item.id];
    final startPos = (!item.isLive && saved != null && saved.isUnfinished)
        ? Duration(milliseconds: saved.positionMs)
        : null;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(item: item, startPosition: startPos),
      ),
    );
    await _loadLocalState();
  }

  Future _openDetails(MediaItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailsScreen(
          item: item,
          isFavorite: _favorites.contains(item.id),
          onToggleFavorite: () async {
            await FavoritesStore.toggle(item.id);
            await _loadLocalState();
          },
          onPlay: () => _openPlayer(item),
        ),
      ),
    );
    await _loadLocalState();
  }

  @override
  Widget build(BuildContext context) {
    final movies = _items.where((e) => !e.isLive).toList();
    final ownLive = _items.where((e) => e.isLive).toList();

    final pages = [
      HomeTab(
        items: movies,
        progressMap: _progressMap,
        loading: _loading,
        onRefresh: _refreshAll,
        onOpenDetails: _openDetails,
        onOpenPlayer: _openPlayer,
        onOpenStory: (idx, list) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => IntroStoriesScreen(
                stories: list,
                allItems: _items,
                initialIndex: idx,
                closeOnly: true,
              ),
            ),
          );
        },
        onGoTab: (i) => setState(() => _tab = i),
      ),
      SearchTab(items: _items, onOpenDetails: _openDetails),
      CollectionsTab(items: movies, onOpenDetails: _openDetails),
      TvTab(ownChannels: ownLive, onOpenPlayer: _openPlayer),
      ProfileTab(
        allItems: _items,
        favorites: _favorites,
        progressMap: _progressMap,
        onOpenDetails: _openDetails,
        onClearHistory: () async {
          await WatchProgressStore.clearAll();
          await _loadLocalState();
        },
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_tab != 0) {
          setState(() => _tab = 0);
        } else {
          showExitConfirmationDialog(context);
        }
      },
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(
          children: [
            IndexedStack(index: _tab, children: pages),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: SafeArea(
                top: false,
                child: _FloatingBottomBar(
                  currentIndex: _tab,
                  onSelect: (i) => setState(() => _tab = i),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const _FloatingBottomBar({
    required this.currentIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Asosiy'),
      (Icons.search_rounded, Icons.search_rounded, 'Qidiruv'),
      (Icons.layers_outlined, Icons.layers_rounded, "To'plam"),
      (Icons.tv_outlined, Icons.tv_rounded, 'TV'),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(36),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: const Color(0xFF141418).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.16), width: 1),
          ),
          child: Row(
            children: List.generate(items.length, (i) {
              final active = i == currentIndex;
              final entry = items[i];
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: () => onSelect(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        active ? entry.$2 : entry.$1,
                        size: 24,
                        color: active ? Colors.white : Colors.white54,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.$3,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active ? Colors.white : Colors.white54,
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

class HomeTab extends StatefulWidget {
  final List<MediaItem> items;
  final Map<String, WatchProgress> progressMap;
  final bool loading;
  final Future<void> Function() onRefresh;
  final void Function(MediaItem) onOpenDetails;
  final void Function(MediaItem) onOpenPlayer;
  final void Function(int, List<MediaItem>) onOpenStory;
  final ValueChanged<int> onGoTab;

  const HomeTab({
    super.key,
    required this.items,
    required this.progressMap,
    required this.loading,
    required this.onRefresh,
    required this.onOpenDetails,
    required this.onOpenPlayer,
    required this.onOpenStory,
    required this.onGoTab,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  bool _showPremiereBanner = true;

  @override
  Widget build(BuildContext context) {
    final movies = widget.items;
    final freshStories = movies.where((e) => e.isFreshPremiere).toList();
    final storyList =
        freshStories.isNotEmpty ? freshStories : movies.take(8).toList();
    final hero = movies.isNotEmpty ? movies.first : null;

    final unfinished = movies.where((m) {
      final p = widget.progressMap[m.id];
      return p != null && p.isUnfinished;
    }).toList()
      ..sort((a, b) => (widget.progressMap[b.id]?.updatedAtMs ?? 0)
          .compareTo(widget.progressMap[a.id]?.updatedAtMs ?? 0));

    final genres = movies.map((e) => e.category).toSet().toList();

    return RefreshIndicator(
      color: kRed,
      backgroundColor: kCard,
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 105),
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  buildBrandLogo(size: 30),
                  const SizedBox(width: 10),
                  const Text(
                    'TEMUR.TV',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (storyList.isNotEmpty)
            SizedBox(
              height: 106,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                scrollDirection: Axis.horizontal,
                itemCount: storyList.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final item = storyList[i];
                  return GestureDetector(
                    onTap: () => widget.onOpenStory(i, storyList),
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFFFF6B00), Color(0xFFFF1B6B)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: kBg,
                              ),
                              child: ClipOval(
                                child: SizedBox(
                                  width: 60,
                                  height: 60,
                                  child: item.posterUrl.isNotEmpty
                                      ? Image.network(
                                          item.posterUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(color: kCard),
                                        )
                                      : Container(
                                          color: kCard,
                                          child: const Icon(Icons.movie_rounded,
                                              color: Colors.white54),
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
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          if (hero != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => widget.onOpenDetails(hero),
              child: Column(
                children: [
                  SizedBox(
                    height: 225,
                    width: double.infinity,
                    child: hero.posterUrl.isNotEmpty
                        ? Image.network(
                            hero.posterUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(color: kCard),
                          )
                        : Container(
                            color: kCard,
                            child: const Center(
                              child: Icon(Icons.movie_creation_outlined,
                                  size: 48, color: Colors.white38),
                            ),
                          ),
                  ),
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF151519),
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    child: Text(
                      hero.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (unfinished.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Text(
                'Davom eting',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(
              height: 120,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: unfinished.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final item = unfinished[i];
                  final prog = widget.progressMap[item.id]!;
                  return GestureDetector(
                    onTap: () => widget.onOpenPlayer(item),
                    child: SizedBox(
                      width: 196,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            item.posterUrl.isNotEmpty
                                ? Image.network(
                                    item.posterUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        Container(color: kCard),
                                  )
                                : Container(color: kCard),
                            Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.transparent, Colors.black87],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  formatDuration(
                                      Duration(milliseconds: prog.durationMs)),
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.white),
                                ),
                              ),
                            ),
                            const Positioned(
                              top: 8,
                              right: 8,
                              child: CircleAvatar(
                                radius: 13,
                                backgroundColor: Colors.black54,
                                child: Icon(Icons.play_arrow_rounded,
                                    size: 16, color: Colors.white),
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
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: LinearProgressIndicator(
                                value: prog.ratio,
                                minHeight: 3,
                                backgroundColor: Colors.white24,
                                color: kRed,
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
            Container(
              margin: const EdgeInsets.fromLTRB(16, 18, 16, 4),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1A0F12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kRed.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: kRed,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.local_fire_department_rounded,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Premyerani o'tkazib yubor...",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Bugungi premyera hali efirda',
                          style: TextStyle(fontSize: 13, color: Colors.white60),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    onPressed: () =>
                        setState(() => _showPremiereBanner = false),
                  ),
                ],
              ),
            ),
          if (genres.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Text(
                'Janrlar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: genres.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => widget.onGoTab(2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kBorder),
                    ),
                    child: Text(
                      genres[i],
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tarjima kinolar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                GestureDetector(
                  onTap: () => widget.onGoTab(2),
                  child: const Text(
                    "Barchasini ko'rish →",
                    style: TextStyle(fontSize: 13, color: Colors.white60),
                  ),
                ),
              ],
            ),
          ),
          if (movies.isEmpty && !widget.loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  "Hozircha kino yo'q. Supabase orqali qo'shing.",
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            )
          else
            SizedBox(
              height: 205,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: movies.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final item = movies[i];
                  return GestureDetector(
                    onTap: () => widget.onOpenDetails(item),
                    child: SizedBox(
                      width: 126,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  item.posterUrl.isNotEmpty
                                      ? Image.network(
                                          item.posterUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Container(color: kCard),
                                        )
                                      : Container(
                                          color: kCard,
                                          child: const Icon(Icons.movie_rounded,
                                              color: Colors.white38),
                                        ),
                                  Positioned(
                                    top: 6,
                                    left: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: kRed,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.quality,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600),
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

class SearchTab extends StatefulWidget {
  final List<MediaItem> items;
  final void Function(MediaItem) onOpenDetails;

  const SearchTab({
    super.key,
    required this.items,
    required this.onOpenDetails,
  });

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((e) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Kino, serial yoki kanal qidiring...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: kCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('Hech narsa topilmadi',
                        style: TextStyle(color: Colors.white54)),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.66,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      return GestureDetector(
                        onTap: () => widget.onOpenDetails(item),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: item.posterUrl.isNotEmpty
                                    ? Image.network(
                                        item.posterUrl,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        errorBuilder: (_, __, ___) =>
                                            Container(color: kCard),
                                      )
                                    : Container(
                                        color: kCard,
                                        child: const Center(
                                          child: Icon(Icons.movie_rounded,
                                              color: Colors.white38),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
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

class CollectionsTab extends StatefulWidget {
  final List<MediaItem> items;
  final void Function(MediaItem) onOpenDetails;

  const CollectionsTab({
    super.key,
    required this.items,
    required this.onOpenDetails,
  });

  @override
  State<CollectionsTab> createState() => _CollectionsTabState();
}

class _CollectionsTabState extends State<CollectionsTab> {
  int _mode = 0; // 0 = To'plam, 1 = Janrlar
  List _customCollections = [];

  static const List _gradients = [
    [Color(0xFF1F1F24), Color(0xFF4A0E14)],
    [Color(0xFF1E1E22), Color(0xFF4A3D28)],
    [Color(0xFF1D1D24), Color(0xFF3E3033)],
    [Color(0xFF17222B), Color(0xFF223C4A)],
  ];

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  Future _loadCollections() async {
    final cols = await SupabaseApi.fetchCollections();
    if (!mounted) return;
    setState(() => _customCollections = cols);
  }

  @override
  Widget build(BuildContext context) {
    final byId = {};
    final grouped = {};
    for (final item in widget.items) {
      byId[item.id] = item;
      if (!grouped.containsKey(item.category)) {
        grouped[item.category] = [];
      }
      (grouped[item.category] as List).add(item);
    }

    final collectionCards = [];
    for (final raw in _customCollections) {
      if (raw is! Map) continue;
      final title = (raw['title'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final rawIds = raw['movie_ids'];
      final matched = [];
      if (rawIds is List) {
        for (final id in rawIds) {
          final m = byId[id.toString()];
          if (m != null) matched.add(m);
        }
      }
      collectionCards.add({
        'title': title,
        'items': matched,
        'featured': raw['is_featured'] == true,
      });
    }

    if (collectionCards.isEmpty) {
      grouped.forEach((k, v) {
        collectionCards.add({
          'title': k.toString(),
          'items': v as List,
          'featured': false,
        });
      });
    }

    Map featuredCard = {
      'title': "Yangi to'plam",
      'items': widget.items,
      'featured': false,
    };
    if (collectionCards.isNotEmpty) {
      final f = collectionCards.firstWhere(
        (e) => e['featured'] == true,
        orElse: () => collectionCards.first,
      );
      featuredCard = f as Map;
    }
    final featuredTitle = (featuredCard['title'] ?? '').toString();
    final featuredItems = (featuredCard['items'] as List?) ?? [];

    final genreKeys = grouped.keys.toList();

    return SafeArea(
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF141418),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kBorder),
            ),
            child: Row(
              children: [
                _segBtn("To'plam", 0),
                _segBtn('Janrlar', 1),
              ],
            ),
          ),
          Expanded(
            child: _mode == 0
                ? RefreshIndicator(
                    color: kRed,
                    backgroundColor: kCard,
                    onRefresh: _loadCollections,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 105),
                      children: [
                        Container(
                          height: 196,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF262624), Color(0xFF403A2E)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      featuredTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: Colors.black,
                                        shape: const StadiumBorder(),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 18, vertical: 10),
                                      ),
                                      onPressed: () {
                                        if (featuredItems.isNotEmpty) {
                                          _openCollection(
                                              featuredTitle, featuredItems);
                                        }
                                      },
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text("Ko'rish",
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w700)),
                                          SizedBox(width: 4),
                                          Icon(Icons.chevron_right_rounded,
                                              size: 18),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _stackedPosters(featuredItems, 92, 132),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          "BARCHA TO'PLAMLAR",
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: Colors.white54,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...List.generate(collectionCards.length, (i) {
                          final card = collectionCards[i] as Map;
                          final cTitle = (card['title'] ?? '').toString();
                          final cItems = (card['items'] as List?) ?? [];
                          final grad =
                              _gradients[i % _gradients.length] as List;
                          return GestureDetector(
                            onTap: () => _openCollection(cTitle, cItems),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: LinearGradient(
                                  colors: [grad[0] as Color, grad[1] as Color],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _stackedPosters(cItems, 54, 76),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      cTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                    ),
                                    child: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 105),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.9,
                    ),
                    itemCount: genreKeys.length,
                    itemBuilder: (_, i) {
                      final key = genreKeys[i].toString();
                      final list = (grouped[genreKeys[i]] as List?) ?? [];
                      final grad = _gradients[i % _gradients.length] as List;
                      return GestureDetector(
                        onTap: () => _openCollection(key, list),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              colors: [grad[0] as Color, grad[1] as Color],
                            ),
                            border: Border.all(color: kBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${list.length} ta video',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white60),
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

  Widget _segBtn(String label, int index) {
    final active = _mode == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mode = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF282830) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? Colors.white : Colors.white60,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stackedPosters(List list, double w, double h) {
    final first = list.isNotEmpty ? list[0] as MediaItem : null;
    final second = list.length > 1 ? list[1] as MediaItem : null;
    return SizedBox(
      width: w + 18,
      height: h,
      child: Stack(
        children: [
          if (second != null)
            Positioned(
              left: 16,
              top: 6,
              child: _posterBox(second, w * 0.9, h - 12, 0.7),
            ),
          if (first != null)
            Positioned(
              left: 0,
              top: 0,
              child: _posterBox(first, w, h, 1.0),
            ),
        ],
      ),
    );
  }

  Widget _posterBox(MediaItem item, double w, double h, double opacity) {
    return Opacity(
      opacity: opacity,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white, width: 1.4),
          color: kCard,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: item.posterUrl.isNotEmpty
              ? Image.network(
                  item.posterUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                )
              : const Icon(Icons.movie_rounded, color: Colors.white38),
        ),
      ),
    );
  }

  void _openCollection(String title, List items) {
    final typed =
        items.where((e) => e is MediaItem).map((e) => e as MediaItem).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CollectionDetailScreen(
          title: title,
          items: typed,
          onOpenDetails: widget.onOpenDetails,
        ),
      ),
    );
  }
}

class CollectionDetailScreen extends StatelessWidget {
  final String title;
  final List<MediaItem> items;
  final void Function(MediaItem) onOpenDetails;

  const CollectionDetailScreen({
    super.key,
    required this.title,
    required this.items,
    required this.onOpenDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: items.isEmpty
          ? const Center(
              child: Text("Bu bo'lim hozircha bo'sh",
                  style: TextStyle(color: Colors.white54)),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: 0.66,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final item = items[i];
                return GestureDetector(
                  onTap: () => onOpenDetails(item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: item.posterUrl.isNotEmpty
                              ? Image.network(
                                  item.posterUrl,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  errorBuilder: (_, __, ___) =>
                                      Container(color: kCard),
                                )
                              : Container(color: kCard),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class TvTab extends StatefulWidget {
  final List<MediaItem> ownChannels;
  final void Function(MediaItem) onOpenPlayer;

  const TvTab({
    super.key,
    required this.ownChannels,
    required this.onOpenPlayer,
  });

  @override
  State<TvTab> createState() => _TvTabState();
}

class _TvTabState extends State<TvTab> {
  TvCountry _selected = kTvCountries[1]; // O'zbekiston
  List _channels = [];
  List _hiddenKeys = [];
  bool _loading = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load(_selected);
  }

  Future _load(TvCountry c) async {
    setState(() {
      _selected = c;
      _loading = true;
    });
    if (c.code == 'own') {
      if (!mounted) return;
      setState(() {
        _channels = widget.ownChannels;
        _loading = false;
      });
      return;
    }
    final res = await Future.wait([
      IptvLoader.loadCountry(c),
      SupabaseApi.fetchHiddenChannels(),
    ]);
    if (!mounted) return;
    setState(() {
      _channels = res[0] as List;
      _hiddenKeys = res[1] as List;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _channels.where((e) {
      final item = e as MediaItem;
      if (_selected.code != 'own' &&
          _hiddenKeys.contains('${_selected.code}::${item.title}')) {
        return false;
      }
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              'Jonli TV Kanallar',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: kTvCountries.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = kTvCountries[i];
                final active = c.code == _selected.code;
                return ChoiceChip(
                  label: Text('${c.flag} ${c.name}'),
                  selected: active,
                  selectedColor: kRed,
                  backgroundColor: kCard,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : Colors.white70,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                  onSelected: (_) => _load(c),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: '${_selected.name} kanallaridan qidirish...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: kCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: kRed))
                : filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'Kanal topilmadi',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 105),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final ch = filtered[i] as MediaItem;
                          return ListTile(
                            tileColor: kSurface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 48,
                                height: 38,
                                child: ch.posterUrl.isNotEmpty
                                    ? Image.network(
                                        ch.posterUrl,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.live_tv_rounded),
                                      )
                                    : const Icon(Icons.live_tv_rounded),
                              ),
                            ),
                            title: Text(
                              ch.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${_selected.name} · LIVE',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white54),
                            ),
                            trailing: const Icon(Icons.play_circle_fill_rounded,
                                color: kRed, size: 30),
                            onTap: () => widget.onOpenPlayer(ch),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class ProfileTab extends StatelessWidget {
  final List<MediaItem> allItems;
  final Set<String> favorites;
  final Map<String, WatchProgress> progressMap;
  final void Function(MediaItem) onOpenDetails;
  final Future<void> Function() onClearHistory;

  const ProfileTab({
    super.key,
    required this.allItems,
    required this.favorites,
    required this.progressMap,
    required this.onOpenDetails,
    required this.onClearHistory,
  });

  void _soon(BuildContext context, String title) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title),
        content: const Text(
          "Bu bo'lim keyingi yangilanishda qo'shiladi.",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tushunarli', style: TextStyle(color: kRed)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favItems = allItems.where((e) => favorites.contains(e.id)).toList();
    final historyItems = allItems
        .where((e) => progressMap.containsKey(e.id))
        .toList()
      ..sort((a, b) => (progressMap[b.id]?.updatedAtMs ?? 0)
          .compareTo(progressMap[a.id]?.updatedAtMs ?? 0));

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          const Center(
            child: Text(
              "Profil bo'limi",
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFF4A4A52), Color(0xFF232328)],
                        ),
                      ),
                      child: const Icon(Icons.person_rounded,
                          size: 34, color: Colors.white70),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mehmon',
                            style: TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w800),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Temur TV foydalanuvchisi',
                            style:
                                TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'BALANS',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.0,
                    color: Colors.white54,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '0',
                          style: TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w900),
                        ),
                        SizedBox(width: 6),
                        Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            "so'm",
                            style: TextStyle(color: Colors.white60),
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kRed,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                      ),
                      onPressed: () => _soon(context, "Balansni to'ldirish"),
                      icon: const Icon(Icons.add_circle_rounded, size: 18),
                      label: const Text(
                        "To'ldirish",
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28, color: kBorder),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('ID', style: TextStyle(color: Colors.white54)),
                    Row(
                      children: [
                        const Text(
                          '100001',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                                const ClipboardData(text: '100001'));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('ID nusxalandi'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: const Icon(Icons.copy_rounded,
                              size: 18, color: Colors.white70),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _menuGroup([
            _rowItem(Icons.account_balance_wallet_outlined,
                "Balansni to'ldirish",
                () => _soon(context, "Balansni to'ldirish")),
            _rowItem(Icons.credit_card_outlined, 'Mening kartalarim',
                () => _soon(context, 'Mening kartalarim')),
            _rowItem(Icons.shopping_cart_outlined, 'Tarif sotib olish',
                () => _soon(context, 'Tarif sotib olish')),
            _rowItem(Icons.shopping_bag_outlined, 'Sotib olinganlar',
                () => _soon(context, 'Sotib olinganlar')),
            _rowItem(Icons.calendar_today_outlined, "To'lovlar tarixi",
                () => _soon(context, "To'lovlar tarixi")),
          ]),
          const SizedBox(height: 14),
          _menuGroup([
            _rowItem(Icons.favorite_border_rounded,
                'Sevimli (${favItems.length})', () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CollectionDetailScreen(
                    title: 'Sevimli',
                    items: favItems,
                    onOpenDetails: onOpenDetails,
                  ),
                ),
              );
            }),
            _rowItem(Icons.download_outlined, 'Yuklangan film va seriallar',
                () => _soon(context, 'Yuklangan film va seriallar')),
            _rowItem(Icons.history_rounded,
                'Tomosha tarixi (${historyItems.length})', () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CollectionDetailScreen(
                    title: 'Tomosha tarixi',
                    items: historyItems,
                    onOpenDetails: onOpenDetails,
                  ),
                ),
              );
            }),
            _rowItem(Icons.timer_outlined, 'Ijaraga olinganlar',
                () => _soon(context, 'Ijaraga olinganlar')),
          ]),
          const SizedBox(height: 14),
          _menuGroup([
            _rowItem(Icons.card_giftcard_outlined, 'Promokod kiritish',
                () => _soon(context, 'Promokod kiritish')),
            _rowItem(Icons.local_offer_outlined, 'Aksiyalar',
                () => _soon(context, 'Aksiyalar')),
            _rowItem(Icons.casino_outlined, "Omad g'ildiragi",
                () => _soon(context, "Omad g'ildiragi")),
            _rowItem(Icons.devices_rounded, 'Faol qurilmalar',
                () => _soon(context, 'Faol qurilmalar')),
            _rowItem(Icons.settings_outlined, 'Sozlamalar', () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: kCard,
                  title: const Text('Sozlamalar'),
                  content: const Text(
                    "Tomosha tarixini tozalashni xohlaysizmi?",
                    style: TextStyle(color: Colors.white70),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Bekor qilish'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await onClearHistory();
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child:
                          const Text('Tozalash', style: TextStyle(color: kRed)),
                    ),
                  ],
                ),
              );
            }),
            _rowItem(Icons.mail_outline_rounded, "Biz bilan bog'lanish",
                () => _soon(context, "Biz bilan bog'lanish")),
          ]),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: kBorder),
            ),
            child: ListTile(
              leading: const Icon(Icons.logout_rounded, color: kRed),
              title: const Text(
                'Profildan chiqish',
                style: TextStyle(color: kRed, fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, color: kRed),
              onTap: () => showExitConfirmationDialog(context),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kBorder),
            ),
            child: Column(
              children: [
                const Text(
                  'Bizni ijtimoiy tarmoqlarda kuzating',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _socialBtn(context, Icons.send_rounded, 'Telegram'),
                    _socialBtn(context, Icons.camera_alt_outlined, 'Instagram'),
                    _socialBtn(context, Icons.play_arrow_outlined, 'YouTube'),
                    _socialBtn(context, Icons.music_note_rounded, 'TikTok'),
                    _socialBtn(context, Icons.facebook_rounded, 'Facebook'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onLongPress: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
              ),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Ilova versiyasi: $kAppVersion',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kBorder),
      ),
      child: Column(
        children: List.generate(children.length, (i) {
          return Column(
            children: [
              children[i],
              if (i < children.length - 1)
                const Divider(height: 1, indent: 54, color: kBorder),
            ],
          );
        }),
      ),
    );
  }

  Widget _rowItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.white, size: 22),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
      onTap: onTap,
    );
  }

  Widget _socialBtn(BuildContext context, IconData icon, String name) {
    return GestureDetector(
      onTap: () => _soon(context, name),
      child: CircleAvatar(
        radius: 22,
        backgroundColor: kCard,
        child: Icon(icon, color: Colors.white70, size: 20),
      ),
    );
  }
}

class DetailsScreen extends StatefulWidget {
  final MediaItem item;
  final bool isFavorite;
  final Future<void> Function() onToggleFavorite;
  final VoidCallback onPlay;

  const DetailsScreen({
    super.key,
    required this.item,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onPlay,
  });

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late bool _fav;

  @override
  void initState() {
    super.initState();
    _fav = widget.isFavorite;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Scaffold(
      appBar: AppBar(
        title: Text(item.title),
        actions: [
          IconButton(
            icon: Icon(
              _fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _fav ? kRed : Colors.white,
            ),
            onPressed: () async {
              await widget.onToggleFavorite();
              if (!mounted) return;
              setState(() => _fav = !_fav);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: item.posterUrl.isNotEmpty
                  ? Image.network(
                      item.posterUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: kCard),
                    )
                  : Container(
                      color: kCard,
                      child: const Center(
                        child: Icon(Icons.movie_rounded,
                            size: 54, color: Colors.white38),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            item.title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(item.year)),
              Chip(label: Text(item.quality)),
              Chip(label: Text('★ ${item.rating}')),
              Chip(label: Text(item.category)),
            ],
          ),
          const SizedBox(height: 14),
          if (item.description.trim().isNotEmpty)
            Text(
              item.description,
              style: const TextStyle(color: Colors.white70, height: 1.45),
            ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kRed,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: widget.onPlay,
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
              label: const Text(
                "Ko'rish",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PlayerScreen extends StatefulWidget {
  final MediaItem item;
  final Duration? startPosition;

  const PlayerScreen({
    super.key,
    required this.item,
    this.startPosition,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _initialized = false;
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

  Future _initPlayer() async {
    try {
      setState(() {
        _error = false;
        _initialized = false;
      });
      final ctrl = VideoPlayerController.networkUrl(
        Uri.parse(widget.item.streamUrl.trim()),
      );
      _controller = ctrl;
      await ctrl.initialize();
      if (!mounted) return;
      if (widget.startPosition != null &&
          widget.startPosition! < ctrl.value.duration) {
        await ctrl.seekTo(widget.startPosition!);
      }
      await ctrl.play();
      setState(() => _initialized = true);
      _scheduleHide();

      if (!widget.item.isLive) {
        _saveTimer?.cancel();
        _saveTimer = Timer.periodic(
          const Duration(seconds: 5),
          (_) => _persistProgress(),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  void _persistProgress() {
    final c = _controller;
    if (c == null || !_initialized || widget.item.isLive) return;
    WatchProgressStore.save(
      widget.item.id,
      c.value.position,
      c.value.duration,
    );
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() => _showControls = false);
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHide();
  }

  Future _seekBy(int seconds) async {
    final c = _controller;
    if (c == null || !_initialized || widget.item.isLive) return;
    final target = c.value.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > c.value.duration ? c.value.duration : target);
    await c.seekTo(clamped);
    _persistProgress();
    _scheduleHide();
  }

  @override
  void dispose() {
    _persistProgress();
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_error)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Video ochilmadi. Qayta urinib ko'ring.",
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: kRed),
                      onPressed: _initPlayer,
                      child: const Text('Qayta urinish'),
                    ),
                  ],
                ),
              )
            else if (!_initialized || c == null)
              const Center(child: CircularProgressIndicator(color: kRed))
            else
              Center(
                child: AspectRatio(
                  aspectRatio:
                      c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio,
                  child: VideoPlayer(c),
                ),
              ),
            if (_showControls)
              Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded,
                                color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: Text(
                              widget.item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      if (_initialized && c != null)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!widget.item.isLive)
                              IconButton(
                                iconSize: 38,
                                color: Colors.white,
                                icon: const Icon(Icons.replay_10_rounded),
                                onPressed: () => _seekBy(-10),
                              ),
                            const SizedBox(width: 24),
                            IconButton(
                              iconSize: 58,
                              color: Colors.white,
                              icon: Icon(
                                c.value.isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_filled_rounded,
                              ),
                              onPressed: () {
                                if (c.value.isPlaying) {
                                  c.pause();
                                  _persistProgress();
                                } else {
                                  c.play();
                                }
                                setState(() {});
                                _scheduleHide();
                              },
                            ),
                            const SizedBox(width: 24),
                            if (!widget.item.isLive)
                              IconButton(
                                iconSize: 38,
                                color: Colors.white,
                                icon: const Icon(Icons.forward_10_rounded),
                                onPressed: () => _seekBy(10),
                              ),
                          ],
                        ),
                      if (_initialized && c != null && !widget.item.isLive)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: ValueListenableBuilder<VideoPlayerValue>(
                            valueListenable: c,
                            builder: (_, val, __) {
                              return Column(
                                children: [
                                  VideoProgressIndicator(
                                    c,
                                    allowScrubbing: true,
                                    colors: const VideoProgressColors(
                                      playedColor: kRed,
                                      bufferedColor: Colors.white38,
                                      backgroundColor: Colors.white24,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(formatDuration(val.position),
                                          style: const TextStyle(fontSize: 12)),
                                      Text(formatDuration(val.duration),
                                          style: const TextStyle(fontSize: 12)),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        )
                      else
                        const SizedBox(height: 24),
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
