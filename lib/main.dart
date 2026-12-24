import 'dart:ui';

import 'package:flutter/material.dart';

void main() => runApp(const PocketPlayerApp());

const _black = Color(0xFF000000);
const _white = Color(0xFFF7F7F7);
const _muted = Color(0xFF929299);

class PocketPlayerApp extends StatelessWidget {
  const PocketPlayerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: _black,
          colorScheme: const ColorScheme.dark(primary: _white, surface: _black),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          useMaterial3: true,
        ),
        home: const PlayerShell(),
      );
}

class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({super.key, required this.child, this.padding, this.radius = 24, this.color = const Color(0x171C1C20)});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: Colors.white.withValues(alpha: .12), width: .7),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white.withValues(alpha: .055), Colors.white.withValues(alpha: .012)]),
            ),
            child: child,
          ),
        ),
      );
}

class PlayerShell extends StatefulWidget {
  const PlayerShell({super.key});
  @override
  State<PlayerShell> createState() => _PlayerShellState();
}

class _PlayerShellState extends State<PlayerShell> {
  final _scroll = ScrollController();
  int _tab = 0;
  bool _collapsed = false;
  bool _playing = false;
  double _lastOffset = 0;
  final _tabs = const ['Home', 'Search', 'Library', 'You'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final offset = _scroll.offset;
      if ((offset - _lastOffset).abs() > 4) {
        final next = offset > _lastOffset && offset > 24;
        if (next != _collapsed) setState(() => _collapsed = next);
        _lastOffset = offset;
      }
    });
  }

  @override
  void dispose() { _scroll.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Stack(children: [
            Positioned.fill(child: _tab == 0 ? _home() : _tab == 1 ? _search() : _tab == 2 ? _library() : _you()),
            Positioned(left: 16, right: 16, bottom: 14, child: _dock()),
          ]),
        ),
      );

  Widget _home() => ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 190),
        children: [
          Text(_greeting(), style: const TextStyle(color: _muted, fontSize: 14)),
          const SizedBox(height: 5),
          const Text('Your sound,\nyour moment.', style: TextStyle(fontSize: 34, height: 1.08, fontWeight: FontWeight.w700, letterSpacing: -1.2)),
          const SizedBox(height: 26),
          _sectionTitle('Quick picks'),
          const SizedBox(height: 13),
          GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 9, crossAxisSpacing: 9, childAspectRatio: 2.55, children: List.generate(6, (i) => _quickCard(['Recently played', 'Favorites', 'Made for you', 'New releases', 'Chill mix', 'Top songs'][i], i))),
          const SizedBox(height: 16),
          _streak(),
          const SizedBox(height: 25),
          _horizontalChips(['For you', 'Focus', 'Chill', 'Energy', 'Sleep', 'Workout']),
          const SizedBox(height: 26),
          _sectionTitle('Keep going', action: 'See all'),
          const SizedBox(height: 13),
          SizedBox(height: 190, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: 5, separatorBuilder: (_, __) => const SizedBox(width: 12), itemBuilder: (_, i) => _portraitCard(i))),
          const SizedBox(height: 25),
          _sectionTitle('Picked for you', action: 'More'),
          const SizedBox(height: 10),
          ...List.generate(4, (i) => _rankedRow(i)),
          const SizedBox(height: 20),
          _sectionTitle('Your go-tos', action: 'See all'),
          const SizedBox(height: 12),
          SizedBox(height: 90, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: 5, separatorBuilder: (_, __) => const SizedBox(width: 12), itemBuilder: (_, i) => _goTo(i))),
        ],
      );

  String _greeting() { final h = DateTime.now().hour; return h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening'; }
  Widget _sectionTitle(String title, {String? action}) => Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.4))), if (action != null) Text(action, style: const TextStyle(color: _muted, fontSize: 12))]);
  Widget _quickCard(String title, int i) => _pressable(LiquidGlassSurface(radius: 13, child: Row(children: [_art(i, 54, radius: 0), const SizedBox(width: 10), Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)))])), () {});
  Widget _streak() => LiquidGlassSurface(radius: 17, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), child: Row(children: [const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF8A42), size: 25, shadows: [Shadow(color: Color(0x66FF6A20), blurRadius: 12)]), const SizedBox(width: 10), const Expanded(child: Text('Your listening streak', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13))), Text('5 days', style: TextStyle(color: Colors.white.withValues(alpha: .68), fontSize: 12))]));
  Widget _horizontalChips(List<String> labels) => SizedBox(height: 34, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: labels.length, separatorBuilder: (_, __) => const SizedBox(width: 8), itemBuilder: (_, i) => _chip(labels[i], i == 0)));
  Widget _portraitCard(int i) => _pressable(SizedBox(width: 128, child: Stack(fit: StackFit.expand, children: [_art(i + 2, 128, radius: 18), DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xDD000000)], stops: [.38, 1]))), Positioned(left: 11, right: 8, bottom: 12, child: Row(children: [Expanded(child: Text(['Late night drive', 'Soft mornings', 'Deep focus', 'Golden hour', 'Slow down'][i], maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))), const Icon(Icons.play_circle_fill_rounded, size: 28, color: _white)]))])), () {});
  Widget _rankedRow(int i) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Text('${i + 1}', style: const TextStyle(color: _muted, fontSize: 14)), const SizedBox(width: 13), _art(i + 1, 48, radius: 11), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(['Blue in Green', 'Weightless', 'Moon Song', 'Open Season'][i], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)), const SizedBox(height: 3), Text(['Miles Davis · Kind of Blue', 'Marconi Union · Ambient', 'Phoebe Bridgers · Punisher', 'Jose Gonzalez · Veneer'][i], style: const TextStyle(color: _muted, fontSize: 11))])), const Icon(Icons.more_horiz, color: _muted)]));
  Widget _goTo(int i) => _pressable(LiquidGlassSurface(radius: 16, padding: const EdgeInsets.all(10), child: Row(children: [_art(i, 54, radius: 12), const SizedBox(width: 9), Text(['Night drive', 'Acoustic', 'Favorites', 'Focus', 'Sunday'][i], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))])), () {});

  Widget _search() => ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(20, 24, 20, 180), children: [const Text('Search', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)), const SizedBox(height: 20), LiquidGlassSurface(radius: 28, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), child: const Row(children: [Icon(Icons.search, color: _muted), SizedBox(width: 10), Text('Songs, artists, albums', style: TextStyle(color: _muted, fontSize: 14))])), const SizedBox(height: 18), _horizontalChips(['All', 'Songs', 'Albums', 'Artists']), const SizedBox(height: 28), _sectionTitle('Explore your sound'), const SizedBox(height: 15), ...List.generate(5, (i) => _rankedRow(i % 4))]);
  Widget _library() => ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(20, 24, 20, 180), children: [const Text('Library', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)), const SizedBox(height: 18), _horizontalChips(['Playlists', 'Artists', 'Albums', 'Downloaded']), const SizedBox(height: 20), ...List.generate(7, (i) => _rankedRow(i % 4))]);
  Widget _you() => ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(20, 24, 20, 180), children: [const Text('You', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)), const SizedBox(height: 24), _streak(), const SizedBox(height: 20), _sectionTitle('Recently played'), ...List.generate(5, (i) => _rankedRow(i % 4))]);

  Widget _dock() => AnimatedSize(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic, child: _collapsed ? Row(children: [_compactNav(), const SizedBox(width: 9), Expanded(child: _miniPlayer())]) : Column(mainAxisSize: MainAxisSize.min, children: [_miniPlayer(), const SizedBox(height: 9), _nav()]));
  Widget _nav() => SizedBox(height: 58, child: LiquidGlassSurface(radius: 30, padding: const EdgeInsets.all(5), child: LayoutBuilder(builder: (context, constraints) { final w = constraints.maxWidth / 4; return Stack(children: [AnimatedPositioned(duration: const Duration(milliseconds: 420), curve: Curves.easeOutBack, left: _tab * w, top: 0, bottom: 0, width: w, child: Padding(padding: const EdgeInsets.all(2), child: Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: .11), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white.withValues(alpha: .10), width: .6))))), Row(children: List.generate(4, (i) => Expanded(child: _navItem(i))))]); })));
  Widget _navItem(int i) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() { _tab = i; _collapsed = false; _lastOffset = 0; if (_scroll.hasClients) _scroll.jumpTo(0); }), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon([Icons.home_rounded, Icons.search_rounded, Icons.library_music_rounded, Icons.person_rounded][i], size: 18, color: _tab == i ? _white : _muted), const SizedBox(height: 2), Text(_tabs[i], style: TextStyle(fontSize: 9, color: _tab == i ? _white : _muted, fontWeight: _tab == i ? FontWeight.w600 : FontWeight.normal))]));
  Widget _compactNav() => GestureDetector(onTap: () => setState(() => _collapsed = false), child: LiquidGlassSurface(radius: 30, padding: const EdgeInsets.all(16), child: Icon([Icons.home_rounded, Icons.search_rounded, Icons.library_music_rounded, Icons.person_rounded][_tab], size: 21)));
  Widget _miniPlayer() => GestureDetector(onTap: _showNowPlaying, child: LiquidGlassSurface(radius: 30, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: Row(children: [_art(1, 39, radius: 22), const SizedBox(width: 10), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text('Weightless', maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), SizedBox(height: 2), Text('Marconi Union', style: TextStyle(fontSize: 10, color: _muted))])), _iconButton(Icons.favorite_border_rounded, () {}), const SizedBox(width: 5), GestureDetector(onTap: () => setState(() => _playing = !_playing), child: Container(width: 38, height: 38, decoration: const BoxDecoration(color: _white, shape: BoxShape.circle), child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: _black, size: 23))), const SizedBox(width: 5), _iconButton(Icons.skip_next_rounded, () {})])));
  Widget _iconButton(IconData icon, VoidCallback action) => IconButton(onPressed: action, icon: Icon(icon, size: 20, color: _white), visualDensity: VisualDensity.compact, constraints: const BoxConstraints(minWidth: 32, minHeight: 38));
  void _showNowPlaying() => showModalBottomSheet<void>(context: context, backgroundColor: Colors.transparent, isScrollControlled: true, builder: (context) => Container(height: MediaQuery.sizeOf(context).height * .72, decoration: const BoxDecoration(color: Color(0xFF0B0B0D), borderRadius: BorderRadius.vertical(top: Radius.circular(30))), child: Column(children: [const SizedBox(height: 12), Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))), const Spacer(), _art(1, 230, radius: 24), const SizedBox(height: 26), const Text('Weightless', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)), const SizedBox(height: 6), const Text('Marconi Union', style: TextStyle(color: _muted)), const Spacer(), const Text('Now Playing · Queue coming soon', style: TextStyle(color: _muted, fontSize: 12)), const SizedBox(height: 32)])));

  Widget _art(int index, double size, {double radius = 14}) {
    const colors = [Color(0xFF312747), Color(0xFF263D3D), Color(0xFF4B302C), Color(0xFF28364B), Color(0xFF50412B), Color(0xFF3C2D42)];
    return Container(width: size, height: size, decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colors[index % colors.length], const Color(0xFF111114)])), child: Center(child: Icon([Icons.graphic_eq_rounded, Icons.nights_stay_rounded, Icons.waves_rounded, Icons.blur_on_rounded, Icons.wb_twilight_rounded, Icons.music_note_rounded][index % 6], color: Colors.white.withValues(alpha: .65), size: size * .42)));
  }
  Widget _chip(String label, bool selected) => Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: .14) : const Color(0x151C1C20), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: selected ? .18 : .08))), child: Text(label, style: TextStyle(fontSize: 12, color: selected ? _white : _muted)));
  Widget _pressable(Widget child, VoidCallback onTap) => _ScalePress(child: child, onTap: onTap);
}

class _ScalePress extends StatefulWidget {
  const _ScalePress({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;
  @override
  State<_ScalePress> createState() => _ScalePressState();
}

class _ScalePressState extends State<_ScalePress> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: widget.onTap, onTapDown: (_) => setState(() => _pressed = true), onTapUp: (_) => setState(() => _pressed = false), onTapCancel: () => setState(() => _pressed = false), child: AnimatedScale(scale: _pressed ? .96 : 1, duration: const Duration(milliseconds: 180), curve: Curves.easeOutBack, child: widget.child));
}
