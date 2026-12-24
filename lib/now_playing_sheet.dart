import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';

const _white = Color(0xFFF7F7F7);
const _muted = Color(0xFF929299);

class LyricLine {
  const LyricLine(this.time, this.text);
  final Duration time;
  final String text;
}

class LocalTrack {
  const LocalTrack({required this.uid, required this.path, required this.title, required this.artist, required this.folder, required this.accent, this.lyrics = const []});
  final String uid, path, title, artist, folder;
  final Color accent;
  final List<LyricLine> lyrics;
}

class AudioLibrary extends ChangeNotifier {
  AudioLibrary() {
    queue.addAll(_demoTracks());
    _player.positionStream.listen((value) { position = value; notifyListeners(); });
    _player.durationStream.listen((value) {
      duration = value ?? Duration.zero;
      if (queue.isNotEmpty && duration > Duration.zero) _durations[current.uid] = duration;
      notifyListeners();
    });
    _player.currentIndexStream.listen((value) { if (value != null) { index = value; notifyListeners(); } });
    _player.sequenceStateStream.listen((state) {
      for (final source in state?.sequence ?? const []) {
        final tag = source.tag;
        if (tag is String && source.duration != null) _durations[tag] = source.duration!;
      }
      notifyListeners();
    });
    _player.playerStateStream.listen((_) => notifyListeners());
    _setSource();
  }

  final AudioPlayer _player = AudioPlayer();
  final List<LocalTrack> queue = [];
  final Map<String, Duration> _durations = {};
  int index = 0;
  Duration position = Duration.zero, duration = Duration.zero;
  bool shuffle = false;
  LoopMode repeat = LoopMode.off;
  double volume = 1;
  bool get playing => _player.playing;
  LocalTrack get current => queue.isEmpty ? _demoTracks().first : queue[index.clamp(0, queue.length - 1).toInt()];
  Duration durationOf(LocalTrack track) => _durations[track.uid] ?? (track.uid == current.uid ? duration : Duration.zero);
  Duration get totalDuration => queue.fold(Duration.zero, (sum, track) => sum + durationOf(track));

  static List<LocalTrack> _demoTracks() => [
    _track('demo-weightless', '', 'Weightless', 'Marconi Union', 'Ambient'),
    _track('demo-blue', '', 'Blue in Green', 'Miles Davis', 'Kind of Blue'),
    _track('demo-moon', '', 'Moon Song', 'Phoebe Bridgers', 'Punisher'),
    _track('demo-open', '', 'Open Season', 'Jose Gonzalez', 'Veneer'),
  ];

  static LocalTrack _track(String uid, String path, String title, String artist, String folder, [List<LyricLine> lyrics = const []]) {
    var hash = 17;
    for (final code in '$title|$artist'.codeUnits) { hash = (hash * 31 + code) & 0x7fffffff; }
    final accent = HSLColor.fromAHSL(1, (hash % 360).toDouble(), .34, .27).toColor();
    return LocalTrack(uid: uid, path: path, title: title, artist: artist, folder: folder, accent: accent, lyrics: lyrics);
  }

  Future<void> _setSource({Duration seekTo = Duration.zero, bool resume = false}) async {
    await _player.stop();
    final playable = queue.where((track) => track.path.isNotEmpty).toList();
    if (playable.isEmpty) { position = Duration.zero; duration = Duration.zero; notifyListeners(); return; }
    final selectedUid = current.uid;
    final playableIndex = playable.indexWhere((track) => track.uid == selectedUid).clamp(0, playable.length - 1).toInt();
    try {
      await _player.setAudioSource(ConcatenatingAudioSource(children: playable.map((track) => AudioSource.uri(Uri.file(track.path), tag: track.uid)).toList()), initialIndex: playableIndex.clamp(0, playable.length - 1).toInt(), initialPosition: seekTo);
      if (resume) await _player.play();
    } catch (_) { notifyListeners(); }
  }

  Future<void> scan() async {
    var permission = await Permission.audio.request();
    if (!permission.isGranted) permission = await Permission.storage.request();
    if (!permission.isGranted) { await useDemoTracks(); return; }
    const roots = ['/storage/emulated/0/Music', '/storage/emulated/0/Download', '/storage/emulated/0/Audio'];
    const extensions = {'.mp3', '.m4a', '.flac', '.wav', '.ogg', '.opus'};
    final found = <String, LocalTrack>{};
    for (final root in roots) {
      final directory = Directory(root);
      if (!await directory.exists()) continue;
      try {
        await for (final entity in directory.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final path = entity.path;
          if (!extensions.any(path.toLowerCase().endsWith)) continue;
          if (RegExp(r'(^|[/\\])(WhatsApp|Recordings|CallRecord)([/\\]|$)', caseSensitive: false).hasMatch(path)) continue;
          final filename = path.split(Platform.pathSeparator).last;
          if (RegExp(r'^(Generated Audio|AUD-|PTT-|Voice)', caseSensitive: false).hasMatch(filename)) continue;
          final dot = filename.lastIndexOf('.');
          final title = filename.substring(0, dot).replaceAll('_', ' ').trim();
          final lrc = File('${path.substring(0, path.lastIndexOf('.'))}.lrc');
          final lyrics = await lrc.exists() ? _parseLyrics(await lrc.readAsLines()) : <LyricLine>[];
          final folder = path.substring(0, path.lastIndexOf(Platform.pathSeparator)).split(Platform.pathSeparator).last;
          found[path] = _track('local-${path.hashCode}', path, title.isEmpty ? filename : title, 'Local audio', folder, lyrics);
        }
      } on FileSystemException { continue; }
    }
    if (found.isEmpty) { await useDemoTracks(); return; }
    final resume = playing;
    queue..clear()..addAll(found.values);
    index = 0;
    position = Duration.zero;
    _durations.clear();
    await _setSource(resume: resume);
  }

  List<LyricLine> _parseLyrics(List<String> lines) {
    final parsed = <LyricLine>[];
    final pattern = RegExp(r'\[(\d{1,3}):(\d{2})(?:\.(\d{1,3}))?\]');
    for (final line in lines) {
      final matches = pattern.allMatches(line).toList();
      if (matches.isEmpty) continue;
      final text = line.substring(matches.last.end).trim();
      if (text.isEmpty) continue;
      for (final match in matches) {
        final fraction = (match.group(3) ?? '0').padRight(3, '0').substring(0, 3);
        parsed.add(LyricLine(Duration(minutes: int.parse(match.group(1)!), seconds: int.parse(match.group(2)!), milliseconds: int.parse(fraction)), text));
      }
    }
    parsed.sort((a, b) => a.time.compareTo(b.time));
    return parsed;
  }

  Future<void> useDemoTracks() async {
    final resume = playing;
    queue..clear()..addAll(_demoTracks());
    index = 0;
    _durations.clear();
    await _setSource(resume: resume);
    notifyListeners();
  }

  Future<void> pause() => _player.pause();
  Future<void> togglePlay() async {
    if (queue.isEmpty || current.path.isEmpty) return;
    if (playing) { await _player.pause(); } else { await _player.play(); }
  }
  Future<void> playAt(int target) async {
    if (target < 0 || target >= queue.length) return;
    index = target;
    position = Duration.zero;
    await _setSource(resume: true);
    notifyListeners();
  }
  Future<void> next() async {
    if (queue.isEmpty) return;
    if (shuffle && queue.length > 1) { final value = DateTime.now().millisecondsSinceEpoch % queue.length; await playAt(value == index ? (value + 1) % queue.length : value); return; }
    if (index + 1 < queue.length) { await playAt(index + 1); }
    else if (repeat == LoopMode.all) { await playAt(0); }
  }
  Future<void> previous() async {
    if (position > const Duration(seconds: 3)) { await _player.seek(Duration.zero); }
    else if (index > 0) { await playAt(index - 1); }
  }
  Future<void> seek(Duration value) => _player.seek(value);
  Future<void> setVolume(double value) async { volume = value; await _player.setVolume(value); notifyListeners(); }
  Future<void> cycleRepeat() async { repeat = repeat == LoopMode.off ? LoopMode.all : repeat == LoopMode.all ? LoopMode.one : LoopMode.off; await _player.setLoopMode(repeat); notifyListeners(); }
  void toggleShuffle() { shuffle = !shuffle; notifyListeners(); }

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex--;
    if (oldIndex == newIndex) return;
    final wasPlaying = playing;
    final oldPosition = position;
    final item = queue.removeAt(oldIndex);
    queue.insert(newIndex, item);
    if (oldIndex == index) { index = newIndex; }
    else if (oldIndex < index && newIndex >= index) { index--; }
    else if (oldIndex > index && newIndex <= index) { index++; }
    notifyListeners();
    await _setSource(seekTo: oldPosition, resume: wasPlaying);
  }

  Future<void> moveNext(LocalTrack track) async {
    final oldPosition = queue.indexOf(track);
    if (oldPosition < 0) return;
    final wasPlaying = playing;
    final oldTime = position;
    final currentUid = current.uid;
    queue.removeAt(oldPosition);
    index = queue.indexWhere((entry) => entry.uid == currentUid);
    if (index < 0) index = 0;
    final target = (index + 1).clamp(0, queue.length).toInt();
    queue.insert(target, track);
    if (target <= index) index++;
    notifyListeners();
    await _setSource(seekTo: oldTime, resume: wasPlaying);
  }

  Future<void> remove(LocalTrack track) async {
    final old = queue.indexOf(track);
    if (old < 0) return;
    final wasPlaying = playing;
    final oldTime = position;
    queue.removeAt(old);
    if (old < index) index--;
    else if (old == index && queue.isNotEmpty) index = index.clamp(0, queue.length - 1).toInt();
    if (queue.isEmpty) { index = 0; position = Duration.zero; duration = Duration.zero; }
    notifyListeners();
    await _setSource(seekTo: oldTime, resume: wasPlaying);
  }

  Future<void> moveTo(LocalTrack track, int at) async {
    final oldIndex = queue.indexOf(track);
    if (oldIndex < 0) return;
    final currentUid = current.uid;
    final wasPlaying = playing;
    final oldPosition = position;
    queue.removeAt(oldIndex);
    final target = at.clamp(0, queue.length).toInt();
    queue.insert(target, track);
    final currentIndex = queue.indexWhere((entry) => entry.uid == currentUid);
    if (currentIndex >= 0) index = currentIndex;
    notifyListeners();
    await _setSource(seekTo: oldPosition, resume: wasPlaying);
  }

  Future<void> insertAt(LocalTrack track, int at) async {
    final wasPlaying = playing;
    final oldTime = position;
    final target = at.clamp(0, queue.length).toInt();
    if (target <= index && queue.isNotEmpty) index++;
    queue.insert(target, track);
    notifyListeners();
    await _setSource(seekTo: oldTime, resume: wasPlaying);
  }

  @override
  void dispose() { _player.dispose(); super.dispose(); }
}

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key, required this.audio, required this.onQueue});
  final AudioLibrary audio;
  final VoidCallback onQueue;
  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  final _lyricsScroll = ScrollController();
  bool _lyrics = false;
  double _drag = 0;
  int _active = -1;
  Timer? _sleepTimer;
  AudioLibrary get audio => widget.audio;

  @override
  void dispose() { _sleepTimer?.cancel(); _lyricsScroll.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: audio, builder: (context, _) {
    final track = audio.current;
    final active = track.lyrics.lastIndexWhere((line) => line.time <= audio.position);
    if (active != _active) {
      _active = active;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lyricsScroll.hasClients && active >= 0) {
          _lyricsScroll.animateTo((active * 68).clamp(0, _lyricsScroll.position.maxScrollExtent).toDouble(), duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
        }
      });
    }
    final remaining = audio.duration - audio.position;
    final maxMs = audio.duration.inMilliseconds > 0 ? audio.duration.inMilliseconds : 1;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onVerticalDragUpdate: (details) => setState(() {
          _drag = (_drag + details.delta.dy).clamp(0, 250).toDouble();
        }),
        onVerticalDragEnd: (details) {
          if (_drag > 75 || (details.primaryVelocity ?? 0) > 500) {
            Navigator.pop(context);
          } else {
            setState(() => _drag = 0);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                track.accent.withValues(alpha: .76),
                const Color(0xFF09090B),
                Colors.black,
              ],
              stops: const [0, .52, 1],
            ),
          ),
          child: SafeArea(
            child: Transform.scale(
              scale: 1 - (_drag / 1000),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              const Text('Now Playing', style: TextStyle(fontSize: 11, color: _muted)),
                              const SizedBox(height: 3),
                              Text(
                                track.folder,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: widget.onQueue,
                          icon: const Icon(Icons.queue_music_rounded),
                        ),
                      ],
                    ),
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: GestureDetector(
                          onTap: () => setState(() => _lyrics = !_lyrics),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 450),
                            child: _lyrics ? _lyricsView(track, active) : _cover(track),
                          ),
                        ),
                      ),
                    ),
                    _glassPill(),
                    const SizedBox(height: 17),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(track.artist, style: const TextStyle(color: _muted, fontSize: 13)),
                            ],
                          ),
                        ),
                        _circle(Icons.favorite_border_rounded, () {}),
                        const SizedBox(width: 8),
                        _circle(Icons.more_horiz_rounded, () {}),
                      ],
                    ),
                    if (!_lyrics && active >= 0)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            track.lyrics[active].text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 12),
                          ),
                        ),
                      ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0),
                        overlayShape: SliderComponentShape.noOverlay,
                        activeTrackColor: _white,
                        inactiveTrackColor: Colors.white24,
                      ),
                      child: Slider(
                        value: audio.position.inMilliseconds.clamp(0, maxMs).toDouble(),
                        max: maxMs.toDouble(),
                        onChanged: (value) => audio.seek(Duration(milliseconds: value.round())),
                      ),
                    ),
                    Row(
                      children: [
                        Text(_time(audio.position), style: const TextStyle(color: _muted, fontSize: 10)),
                        const Spacer(),
                        Text(
                          '-${_time(remaining.isNegative ? Duration.zero : remaining)}',
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _control(Icons.shuffle_rounded, () => audio.toggleShuffle(), selected: audio.shuffle),
                        _control(Icons.skip_previous_rounded, audio.previous),
                        IconButton(
                          iconSize: 48,
                          onPressed: audio.togglePlay,
                          icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: _white),
                        ),
                        _control(Icons.skip_next_rounded, audio.next),
                        _control(
                          audio.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                          audio.cycleRepeat,
                          selected: audio.repeat != LoopMode.off,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.volume_down_rounded, size: 18, color: _muted),
                        Expanded(child: Slider(value: audio.volume, onChanged: audio.setVolume)),
                        const Icon(Icons.volume_up_rounded, size: 18, color: _muted),
                        IconButton(
                          onPressed: () {},
                          icon: const Icon(Icons.bluetooth_rounded, size: 18, color: _muted),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _utility(Icons.lyrics_rounded, 'Lyrics', () => setState(() => _lyrics = !_lyrics)),
                        _utility(Icons.queue_music_rounded, 'Queue', widget.onQueue),
                        _utility(
                          Icons.share_rounded,
                          'Share',
                          () => showModalBottomSheet<void>(
                            context: context,
                            backgroundColor: const Color(0xFF17171A),
                            builder: (_) => SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  '${track.title}\n${track.artist}',
                                  style: const TextStyle(fontSize: 18),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _utility(Icons.bedtime_rounded, 'Sleep timer', _sleepOptions),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  });

  Widget _cover(LocalTrack track) => Container(key: ValueKey('cover-${track.uid}'), width: MediaQuery.sizeOf(context).width - 56, height: MediaQuery.sizeOf(context).width - 56, decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [track.accent, const Color(0xFF111114)])), child: Icon(Icons.graphic_eq_rounded, color: Colors.white.withValues(alpha: .72), size: 90));
  Widget _lyricsView(LocalTrack track, int active) => ShaderMask(key: ValueKey('lyrics-${track.uid}'), shaderCallback: (rect) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent], stops: [0, .13, .86, 1]).createShader(rect), blendMode: BlendMode.dstIn, child: track.lyrics.isEmpty ? const Center(child: Text('No synced lyrics found', style: TextStyle(color: _muted))) : ListView.builder(controller: _lyricsScroll, padding: const EdgeInsets.symmetric(vertical: 40), itemCount: track.lyrics.length, itemBuilder: (_, i) => Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(track.lyrics[i].text, textAlign: TextAlign.center, softWrap: true, style: TextStyle(color: i == active ? Colors.white : Colors.white38, fontSize: i == active ? 23 : 18, height: 1.3, fontWeight: i == active ? FontWeight.w700 : FontWeight.w500)))));
  Widget _glassPill() => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .08),
              border: Border.all(color: Colors.white.withValues(alpha: .12)),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _pillLabel('Cover', !_lyrics, () => setState(() => _lyrics = false)),
                Container(width: 1, height: 15, color: Colors.white24),
                _pillLabel('Lyrics', _lyrics, () => setState(() => _lyrics = true)),
              ],
            ),
          ),
        ),
      );
  Widget _pillLabel(String text, bool active, VoidCallback action) => GestureDetector(onTap: action, child: Padding(padding: const EdgeInsets.all(8), child: Text(text, style: TextStyle(fontSize: 12, color: active ? _white : _muted))));
  Widget _circle(IconData icon, VoidCallback action) => GestureDetector(onTap: action, child: ClipRRect(borderRadius: BorderRadius.circular(25), child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .12))), child: Icon(icon, size: 18)))));
  Widget _control(IconData icon, VoidCallback action, {bool selected = false}) => IconButton(onPressed: action, icon: Icon(icon, color: selected ? _white : Colors.white70, size: 25));
  Widget _utility(IconData icon, String label, VoidCallback action) => GestureDetector(onTap: action, child: Column(children: [Icon(icon, size: 19, color: _muted), const SizedBox(height: 4), Text(label, style: const TextStyle(fontSize: 9, color: _muted))]));
  String _time(Duration value) { final h = value.inHours; final m = value.inMinutes.remainder(60).toString().padLeft(2, '0'); final s = value.inSeconds.remainder(60).toString().padLeft(2, '0'); return h > 0 ? '$h:$m:$s' : '${value.inMinutes}:$s'; }
  void _sleepOptions() => showModalBottomSheet<void>(context: context, backgroundColor: const Color(0xFF17171A), builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [const Padding(padding: EdgeInsets.all(18), child: Text('Sleep timer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))), for (final minutes in [15, 30, 60]) ListTile(title: Text('$minutes minutes'), onTap: () { _sleepTimer?.cancel(); _sleepTimer = Timer(Duration(minutes: minutes), audio.pause); Navigator.pop(ctx); }), const SizedBox(height: 12)]));
}
