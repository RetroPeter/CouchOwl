import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/music.dart';
import '../core/scope.dart';
import '../core/texts.dart';
import '../theme/skin.dart';
import '../widgets/ambient.dart';
import 'album_page.dart';
import 'settings_panels.dart' show say;

/// Fragt nach einem Namen; `null` bei Abbruch oder leerem Namen.
Future<String?> askPlaylistName(BuildContext context, {String? current}) async {
  final l = context.l;
  final controller = TextEditingController(text: current);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.skin.panel,
      title: Text(current == null ? l.playlistNew : l.playlistRename),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 100,
        decoration: InputDecoration(labelText: l.playlistName),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(l.save),
        ),
      ],
    ),
  );
  controller.dispose();
  final trimmed = name?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// „Zur Playlist hinzufügen“: wählt eine Liste oder legt eine neue an.
Future<void> addToPlaylist(BuildContext context, Track track) async {
  final l = context.l;
  final api = context.app.session.api;
  try {
    final lists = await api.get<List<dynamic>>('/music/playlists');
    if (!context.mounted) return;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: context.skin.panel,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l.playlistNew),
              onTap: () => Navigator.pop(context, -1),
            ),
            for (final p in lists.cast<Json>())
              ListTile(
                leading: const Icon(Icons.queue_music),
                title: Text(p['name'] as String),
                subtitle: Text(l.musicTrackCount(p['count'] as int)),
                onTap: () => Navigator.pop(context, p['id'] as int),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    var id = picked;
    if (id == -1) {
      final name = await askPlaylistName(context);
      if (name == null) return;
      id =
          (await api.post<Json>('/music/playlists', {'name': name}))['id']
              as int;
    }
    await api.post<void>('/music/playlists/$id/tracks', {'track_id': track.id});
    if (context.mounted) say(context, l.playlistAdded);
  } on ApiException catch (e) {
    if (context.mounted) say(context, errorText(context, e));
  }
}

/// Reiter „Playlists“ der Musik: die Lieblingslieder und die eigenen Listen.
class PlaylistsView extends StatefulWidget {
  const PlaylistsView({super.key});

  @override
  State<PlaylistsView> createState() => _PlaylistsViewState();
}

class _PlaylistsViewState extends State<PlaylistsView> {
  late Future<List<Json>> _lists = _load();

  Future<List<Json>> _load() async =>
      (await context.app.session.api.get<List<dynamic>>(
        '/music/playlists',
      )).cast<Json>();

  void _reload() => setState(() {
    _lists = _load();
  });

  Future<void> _open(int? id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: id)));
    if (mounted) _reload();
  }

  Future<void> _create() async {
    final name = await askPlaylistName(context);
    if (name == null || !mounted) return;
    try {
      await context.app.session.api.post<Json>('/music/playlists', {
        'name': name,
      });
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    return FutureBuilder(
      future: _lists,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(errorText(context, snapshot.error!));
        }
        final lists = snapshot.data;
        if (lists == null) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: skin.accent.withValues(alpha: .18),
                foregroundColor: skin.accent,
                child: const Icon(Icons.favorite),
              ),
              title: Text(
                l.musicFavorites,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(null),
            ),
            for (final p in lists)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: skin.text.withValues(alpha: .12),
                  foregroundColor: skin.text,
                  child: const Icon(Icons.queue_music),
                ),
                title: Text(
                  p['name'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(l.musicTrackCount(p['count'] as int)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(p['id'] as int),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(l.playlistNew),
            ),
          ],
        );
      },
    );
  }
}

/// Eine Playlist mit ihren Stücken; ohne [id] die Lieblingslieder.
class PlaylistPage extends StatefulWidget {
  const PlaylistPage({super.key, required this.id});

  final int? id;

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  late Future<(String, List<QueueItem>)> _list = _load();

  Api get _api => context.app.session.api;

  Future<(String, List<QueueItem>)> _load() async {
    if (widget.id case final id?) {
      final json = await _api.get<Json>('/music/playlists/$id');
      return (
        json['name'] as String,
        [
          for (final t in (json['tracks'] as List).cast<Json>())
            QueueItem.fromList(t),
        ],
      );
    }
    final name = context.l.musicFavorites;
    final list = await _api.get<List<dynamic>>('/music/favorites');
    return (name, [for (final t in list.cast<Json>()) QueueItem.fromList(t)]);
  }

  void _reload() => setState(() {
    _list = _load();
  });

  /// Nimmt ein Stück heraus: aus der Playlist an seiner Stelle, aus den Lieblingsliedern
  /// über das Herz.
  Future<void> _remove(int index, QueueItem item) async {
    try {
      if (widget.id case final id?) {
        await _api.delete<void>('/music/playlists/$id/tracks/$index');
      } else {
        await MusicPlayer.instance.toggleFavorite(_api, item.track.id);
      }
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) _reload();
  }

  Future<void> _rename(String current) async {
    final name = await askPlaylistName(context, current: current);
    if (name == null || !mounted) return;
    try {
      await _api.patch<void>('/music/playlists/${widget.id}', {'name': name});
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
    if (mounted) _reload();
  }

  Future<void> _delete(String name) async {
    final l = context.l;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.skin.panel,
        content: Text(l.playlistDeleteConfirm(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.remove),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await _api.delete<void>('/music/playlists/${widget.id}');
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) say(context, errorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final skin = context.skin;
    final phone = Layout.of(context) == Layout.phone;
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          child: FutureBuilder(
            future: _list,
            builder: (context, snapshot) {
              final data = snapshot.data;
              if (data == null) {
                return Center(
                  child: snapshot.hasError
                      ? Text(errorText(context, snapshot.error!))
                      : const CircularProgressIndicator(),
                );
              }
              final (name, items) = data;
              return Material(
                type: MaterialType.transparency,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    phone ? 20 : 48,
                    16,
                    phone ? 20 : 48,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: l.back,
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const Spacer(),
                        if (widget.id != null)
                          PopupMenuButton<VoidCallback>(
                            tooltip: l.moreActions,
                            onSelected: (action) => action(),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: () => _rename(name),
                                child: Text(l.playlistRename),
                              ),
                              PopupMenuItem(
                                value: () => _delete(name),
                                child: Text(l.playlistDelete),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: phone ? 28 : 44,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l.musicTrackCount(items.length),
                      style: TextStyle(fontSize: 15, color: skin.body),
                    ),
                    const SizedBox(height: 16),
                    if (items.isEmpty)
                      Text(
                        widget.id == null
                            ? l.musicFavoritesEmpty
                            : l.playlistEmpty,
                        style: TextStyle(color: skin.muted),
                      )
                    else ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PlayButton(
                          height: 48,
                          label: l.play,
                          onTap: () =>
                              MusicPlayer.instance.playQueue(_api, items),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final (i, item) in items.indexed)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          leading: SizedBox(
                            width: 44,
                            child: AlbumCover(item.album, radius: 8),
                          ),
                          title: Text(
                            item.track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${item.track.artist} · ${item.album.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: l.remove,
                            onPressed: () => _remove(i, item),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          onTap: () => MusicPlayer.instance.playQueue(
                            _api,
                            items,
                            start: i,
                          ),
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
