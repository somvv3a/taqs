import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'backend.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Backend.init();
  runApp(const TaqsApp());
}

class WCode {
  final String label;
  final IconData icon;
  const WCode(this.label, this.icon);
}

WCode codeInfo(int c) {
  if (c == 0) return const WCode('صافي', Icons.wb_sunny_rounded);
  if (c <= 3) return const WCode('غيوم متفرقة', Icons.wb_cloudy_rounded);
  if (c <= 48) return const WCode('شبورة', Icons.foggy);
  if (c <= 57) return const WCode('رذاذ', Icons.grain_rounded);
  if (c <= 67) return const WCode('مطر', Icons.water_drop_rounded);
  if (c <= 77) return const WCode('ثلج', Icons.ac_unit_rounded);
  if (c <= 82) return const WCode('زخات مطر', Icons.thunderstorm_rounded);
  if (c <= 86) return const WCode('زخات ثلج', Icons.ac_unit_rounded);
  return const WCode('عاصفة رعدية', Icons.thunderstorm_rounded);
}

class TaqsApp extends StatelessWidget {
  const TaqsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'طقس',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(P.blue),
      initialRoute: '/',
      routes: {
        '/': (_) => const HomeScreen(),
        '/search': (_) => const SearchScreen(),
      },
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    );
  }
}

class Weather {
  static final Weather instance = Weather._();
  Weather._();

  String city = 'القاهرة';
  double lat = 30.0444;
  double lon = 31.2357;
  double temp = 0;
  double feels = 0;
  double wind = 0;
  int humidity = 0;
  int code = 0;
  List<double> hourly = [];
  List<Map<String, dynamic>> daily = [];
  bool loading = true;
  String? error;

  Future<void> fetch() async {
    loading = true;
    error = null;
    try {
      final url = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m&hourly=temperature_2m&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=6');
      final res = await http.get(url).timeout(const Duration(seconds: 15));
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final cur = j['current'] as Map<String, dynamic>;
      temp = (cur['temperature_2m'] as num).toDouble();
      feels = (cur['apparent_temperature'] as num).toDouble();
      wind = (cur['wind_speed_10m'] as num).toDouble();
      humidity = (cur['relative_humidity_2m'] as num).round();
      code = (cur['weather_code'] as num).toInt();
      final h = j['hourly']['temperature_2m'] as List;
      hourly = h.take(12).map((e) => (e as num).toDouble()).toList();
      final d = j['daily'];
      final maxs = d['temperature_2m_max'] as List;
      final mins = d['temperature_2m_min'] as List;
      final codes = d['weather_code'] as List;
      final times = d['time'] as List;
      daily = List.generate(times.length, (i) => {
            'date': times[i] as String,
            'max': (maxs[i] as num).toDouble(),
            'min': (mins[i] as num).toDouble(),
            'code': (codes[i] as num).toInt(),
          });
    } catch (e) {
      error = 'مش قادر أجيب بيانات الطقس، جرب تاني';
    }
    loading = false;
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final w = Weather.instance;

  @override
  void initState() {
    super.initState();
    w.fetch().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = codeInfo(w.code);
    return Scaffold(
      body: SafeArea(
        child: w.loading
            ? const Center(child: CircularProgressIndicator(color: P.blue))
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('الطقس', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700))),
                      IconButton(
                        onPressed: () async {
                          await Navigator.of(context).pushNamed('/search');
                          setState(() {});
                        },
                        icon: const Icon(Icons.search_rounded, color: P.ink),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: P.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: P.line),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on_rounded, size: 16, color: P.blue),
                            const SizedBox(width: 4),
                            Text(w.city, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Icon(info.icon, size: 64, color: P.amber),
                        const SizedBox(height: 8),
                        Text('${w.temp.round()}°', style: const TextStyle(fontSize: 62, fontWeight: FontWeight.w700, height: 1)),
                        Text(info.label, style: const TextStyle(color: P.muted, fontSize: 15)),
                        const SizedBox(height: 6),
                        Text('بيحس زي ${w.feels.round()}° · رياح ${w.wind.round()} كم/س · رطوبة ${w.humidity}%',
                            style: const TextStyle(color: P.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('الساعات الجاية', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 84,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: w.hourly.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final hour = (DateTime.now().hour + i + 1) % 24;
                        return Container(
                          width: 62,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: P.line)),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('$hour:00', style: const TextStyle(color: P.muted, fontSize: 11)),
                              Icon(codeInfo(w.code).icon, size: 18, color: P.blue),
                              Text('${w.hourly[i].round()}°', style: const TextStyle(fontWeight: FontWeight.w700)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('6 أيام جاية', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 10),
                  ...w.daily.map((d) {
                    final dt = DateTime.parse(d['date'] as String);
                    const names = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
                    final info = codeInfo(d['code'] as int);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: P.line)),
                        child: Row(
                          children: [
                            SizedBox(width: 70, child: Text(names[dt.weekday - 1], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                            Icon(info.icon, size: 18, color: P.blue),
                            const SizedBox(width: 8),
                            Expanded(child: Text(info.label, style: const TextStyle(color: P.muted, fontSize: 12))),
                            Text('${(d['max'] as double).round()}°', style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 6),
                            Text('${(d['min'] as double).round()}°', style: const TextStyle(color: P.muted)),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (w.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(w.error!, style: const TextStyle(color: P.pink, fontSize: 12)),
                    ),
                ],
              ),
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController(text: 'الإسكندرية');
  List<Map<String, dynamic>> results = [];
  bool busy = false;

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      final url = Uri.parse('https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(q)}&count=6&language=ar');
      final res = await http.get(url).timeout(const Duration(seconds: 15));
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      final list = (j['results'] as List?) ?? [];
      setState(() => results = list.map((e) => e as Map<String, dynamic>).toList());
    } catch (e) {
      setState(() => results = []);
    }
    setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    _search('الإسكندرية');
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: P.paper,
        title: const Text('اختار مدينة', style: TextStyle(fontWeight: FontWeight.w700)),
        leading: IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: () => Navigator.of(context).maybePop()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              controller: _c,
              onSubmitted: _search,
              decoration: const InputDecoration(
                hintText: 'اسم المدينة',
                border: InputBorder.none,
                icon: Icon(Icons.search_rounded, color: P.muted),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (busy) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
          ...results.map((r) {
            final name = (r['name'] as String?) ?? '';
            final country = (r['country'] as String?) ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () async {
                  Weather.instance.city = name;
                  Weather.instance.lat = (r['latitude'] as num).toDouble();
                  Weather.instance.lon = (r['longitude'] as num).toDouble();
                  await Weather.instance.fetch();
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      const Icon(Icons.place_rounded, size: 18, color: P.blue),
                      const SizedBox(width: 10),
                      Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Text(country, style: const TextStyle(color: P.muted, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
