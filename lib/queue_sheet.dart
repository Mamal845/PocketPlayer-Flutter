import 'dart:ui';

import 'package:flutter/material.dart';

import 'now_playing_sheet.dart';

const _muted = Color(0xFF929299);

class QueueSheet extends StatelessWidget {
  const QueueSheet({super.key, required this.audio});
  final AudioLibrary audio;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: audio, builder: (context, _) => SafeArea(child: Container(height: MediaQuery.sizeOf(context).height * .76, decoration: const BoxDecoration(color: Color(0xFF0B0B0D), borderRadius: BorderRadius.vertical(top: Radius.circular(28))), child: Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 12), child: Row(children: [const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Queue', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)), Text('Up next', style: TextStyle(color: _muted, fontSize: 12))])), Text('${audio.queue.length} songs • ${_format(audio.totalDuration)}', style: const TextStyle(color: _muted, fontSize: 11))])),
    Expanded(child: ReorderableListView.builder(itemCount: audio.queue.length, onReorder: audio.reorder, itemBuilder: (context, index) {
      final track = audio.queue[index];
      return ReorderableDelayedDragStartListener(index: index, key: ValueKey(track.uid), child: Dismissible(key: ValueKey('dismiss_${track.uid}'), direction: DismissDirection.horizontal, background: _reveal(Icons.play_arrow_rounded, 'Play next', Alignment.centerLeft), secondaryBackground: _reveal(Icons.remove_circle_outline_rounded, 'Remove', Alignment.centerRight), confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await audio.moveNext(track);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: const Color(0xFF242428), content: const Text('Playing next'), action: SnackBarAction(label: 'Undo', onPressed: () => audio.moveTo(track, index))));
          return false;
        }
        final oldIndex = audio.queue.indexOf(track);
        await audio.remove(track);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: const Color(0xFF242428), content: Text('"${track.title}" removed from the queue'), action: SnackBarAction(label: 'Undo', onPressed: () => audio.insertAt(track, oldIndex))));
        return false;
      }, child: ListTile(leading: Text('${(index + 1).toString().padLeft(2, '0')}', style: const TextStyle(color: _muted)), title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text(track.artist, style: const TextStyle(color: _muted)), trailing: index == audio.index ? const Icon(Icons.equalizer_rounded, size: 18) : const Icon(Icons.drag_handle_rounded, color: _muted), onTap: () => audio.playAt(index))));
    }))
  ]))));

  Widget _reveal(IconData icon, String label, Alignment alignment) => Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xCC1B1B1F),
                  border: Border.all(color: Colors.white12),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16),
                    const SizedBox(width: 6),
                    Text(label, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  String _format(Duration value) { final hours = value.inHours; final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0'); final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0'); return hours > 0 ? '$hours:$minutes:$seconds' : '${value.inMinutes}:$seconds'; }
}
