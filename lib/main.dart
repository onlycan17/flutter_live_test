import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart' as ytf;

void main() {
  runApp(const YouTubeSampleApp());
}

class YouTubeSampleApp extends StatelessWidget {
  const YouTubeSampleApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    final baseText = GoogleFonts.dmSansTextTheme();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'YouTube Playback Sample',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0E9F8D),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF6F8FB),
        textTheme: baseText.copyWith(
          titleLarge: GoogleFonts.spaceGrotesk(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0D1A26),
          ),
          titleMedium: GoogleFonts.spaceGrotesk(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF13283B),
          ),
          bodyMedium: GoogleFonts.dmSans(
            fontSize: 14,
            color: const Color(0xFF3A4A59),
          ),
        ),
      ),
      home: home ?? const YouTubeHomePage(),
    );
  }
}

class YouTubeHomePage extends StatefulWidget {
  const YouTubeHomePage({super.key, this.playerBuilder});

  final Widget Function(Object? controller)? playerBuilder;

  @override
  State<YouTubeHomePage> createState() => _YouTubeHomePageState();
}

class _YouTubeHomePageState extends State<YouTubeHomePage> {
  static const List<_SampleLink> _samples = <_SampleLink>[
    _SampleLink(
      label: 'Sample VOD (Recorded)',
      url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      kind: _SampleKind.recorded,
    ),
    _SampleLink(
      label: 'Lofi Live Stream',
      url: 'https://www.youtube.com/watch?v=jfKfPfyJRdk',
      kind: _SampleKind.live,
    ),
  ];

  late final TextEditingController _urlController;
  ytf.YoutubePlayerController? _mobileController;

  int _autoplayToken = 0;
  int _playerEpoch = 0;
  bool _controllerIsLive = false;

  String? _currentVideoId;
  _SampleKind? _currentKind;

  String? _extractVideoId(String url) {
    final trimmed = url.trim();
    final byPackage = ytf.YoutubePlayer.convertUrlToId(trimmed);
    if (byPackage != null && byPackage.isNotEmpty) {
      return byPackage;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      return null;
    }

    if (uri.host.contains('youtu.be')) {
      final segment = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return segment.isEmpty ? null : segment;
    }

    final path = uri.pathSegments;
    if (path.length >= 2) {
      if (path.first == 'live' ||
          path.first == 'shorts' ||
          path.first == 'embed') {
        return path[1];
      }
    }

    final isRawVideoId =
        trimmed.length == 11 && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(trimmed);
    if (isRawVideoId) {
      return trimmed;
    }

    return null;
  }

  bool _isLikelyLiveUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      return false;
    }

    final path = uri.path.toLowerCase();
    if (path.contains('/live/')) {
      return true;
    }

    if (path.endsWith('/live') || path.contains('/channel/')) {
      return true;
    }

    return false;
  }

  void _recreateController({required String videoId, required bool isLive}) {
    _mobileController?.dispose();
    _controllerIsLive = isLive;
    _playerEpoch += 1;
    _mobileController = ytf.YoutubePlayerController(
      initialVideoId: videoId,
      flags: ytf.YoutubePlayerFlags(
        autoPlay: true,
        isLive: isLive,
        enableCaption: false,
        controlsVisibleAtStart: true,
      ),
    );
  }

  void _ensureController({required String videoId, required bool isLive}) {
    final controller = _mobileController;
    if (controller == null || _controllerIsLive != isLive) {
      _recreateController(videoId: videoId, isLive: isLive);
    }
  }

  void _requestAutoplay(ytf.YoutubePlayerController controller) {
    _autoplayToken += 1;
    final requestToken = _autoplayToken;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (int attempt = 0; attempt < 30; attempt++) {
        if (!mounted) return;
        if (_autoplayToken != requestToken) return;

        controller.play();
        if (controller.value.isPlaying) {
          return;
        }

        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    });
  }

  @override
  void initState() {
    super.initState();

    final initialSample = _samples.first;
    _urlController = TextEditingController(text: initialSample.url);

    final initialVideoId = _extractVideoId(initialSample.url) ?? 'dQw4w9WgXcQ';
    _currentVideoId = initialVideoId;
    _currentKind = initialSample.kind;

    if (widget.playerBuilder == null) {
      _mobileController = ytf.YoutubePlayerController(
        initialVideoId: initialVideoId,
        flags: ytf.YoutubePlayerFlags(
          autoPlay: false,
          isLive: initialSample.kind == _SampleKind.live,
          enableCaption: false,
          controlsVisibleAtStart: true,
        ),
      );
      _controllerIsLive = initialSample.kind == _SampleKind.live;
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _mobileController?.dispose();
    super.dispose();
  }

  Future<void> _playUrl(String url, {_SampleKind? kind}) async {
    final trimmed = url.trim();
    final videoId = _extractVideoId(trimmed);
    if (videoId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('라이브/녹화 URL에서 영상 ID를 찾지 못했습니다.')),
      );
      return;
    }

    final resolvedKind =
        kind ??
        (_isLikelyLiveUrl(trimmed) ? _SampleKind.live : _SampleKind.recorded);
    final isLive = resolvedKind == _SampleKind.live;

    final canonicalUrl = 'https://www.youtube.com/watch?v=$videoId';
    if (_urlController.text.trim() != canonicalUrl) {
      _urlController.text = canonicalUrl;
    }

    final shouldManagePlayer = widget.playerBuilder == null;
    final needsRecreate =
        shouldManagePlayer &&
        (_mobileController == null || _controllerIsLive != isLive);

    setState(() {
      _currentVideoId = videoId;
      _currentKind = resolvedKind;

      if (shouldManagePlayer) {
        _ensureController(videoId: videoId, isLive: isLive);
      }
    });

    final controller = _mobileController;
    if (controller == null) return;

    if (needsRecreate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final c = _mobileController;
        if (c == null) return;
        c.load(videoId);
        c.play();
        _requestAutoplay(c);
      });
      return;
    }

    controller.load(videoId);
    controller.play();
    _requestAutoplay(controller);
  }

  Future<void> _openInYouTubeApp(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('유효한 URL이 아니어서 열 수 없습니다.')));
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('외부 유튜브 앱을 열지 못했습니다.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _mobileController;
    final player =
        widget.playerBuilder?.call(controller) ??
        _buildDefaultPlayer(controller);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: const Text('YouTube Live / VOD Player'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFEAFBFF),
              Color(0xFFF4F6FF),
              Color(0xFFFFF7F0),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: <Widget>[
                  const _HeaderHero(),
                  const SizedBox(height: 14),
                  _PlayerPanel(player: player),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: _NowPlayingCard(
                      key: ValueKey<String>(
                        '${_currentVideoId ?? ''}-${_currentKind ?? ''}',
                      ),
                      videoId: _currentVideoId,
                      kind: _currentKind,
                      controller: controller,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ControlPanel(
                    urlController: _urlController,
                    onSubmit: _playUrl,
                    onPlayPressed: () => _playUrl(_urlController.text),
                    onOpenExternalPressed: () =>
                        _openInYouTubeApp(_urlController.text),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Text(
                        'Samples',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F5F2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_samples.length}',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 12,
                            color: const Color(0xFF0E7B6E),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final sample in _samples)
                    _SampleCard(
                      sample: sample,
                      onTap: () {
                        _urlController.text = sample.url;
                        _playUrl(sample.url, kind: sample.kind);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultPlayer(Object? controller) {
    if (controller is! ytf.YoutubePlayerController) {
      return const SizedBox.shrink();
    }

    return ytf.YoutubePlayer(
      key: ValueKey<int>(_playerEpoch),
      controller: controller,
      showVideoProgressIndicator: true,
      progressIndicatorColor: const Color(0xFFF04E4E),
      aspectRatio: 16 / 9,
    );
  }
}

class _HeaderHero extends StatelessWidget {
  const _HeaderHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE3EAF5)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF004C6A).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF1DBFA7), Color(0xFF0C7FEE)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.live_tv_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Live & Recorded Playback',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '샘플을 누르거나 URL을 넣어 바로 재생하세요.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.player});

  final Widget player;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF17263A), Color(0xFF0C172A)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF07111F).withValues(alpha: 0.28),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(14), child: player),
    );
  }
}

class _ControlPanel extends StatelessWidget {
  const _ControlPanel({
    required this.urlController,
    required this.onSubmit,
    required this.onPlayPressed,
    required this.onOpenExternalPressed,
  });

  final TextEditingController urlController;
  final ValueChanged<String> onSubmit;
  final VoidCallback onPlayPressed;
  final VoidCallback onOpenExternalPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: urlController,
            decoration: InputDecoration(
              labelText: 'YouTube URL',
              hintText: 'https://www.youtube.com/watch?v=... 또는 youtu.be/...',
              filled: true,
              fillColor: const Color(0xFFF7F9FC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDDE6F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDDE6F0)),
              ),
            ),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onSubmitted: onSubmit,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton.icon(
                onPressed: onPlayPressed,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0E9F8D),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Play'),
              ),
              OutlinedButton.icon(
                onPressed: onOpenExternalPressed,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1E3B61),
                  side: const BorderSide(color: Color(0xFFC9D7E8)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                ),
                icon: const Icon(Icons.open_in_new),
                label: const Text('유튜브 앱으로 열기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _SampleKind { live, recorded }

class _SampleLink {
  const _SampleLink({
    required this.label,
    required this.url,
    required this.kind,
  });

  final String label;
  final String url;
  final _SampleKind kind;
}

class _SampleCard extends StatelessWidget {
  const _SampleCard({required this.sample, required this.onTap});

  final _SampleLink sample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLive = sample.kind == _SampleKind.live;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: isLive
              ? const <Color>[Color(0xFFFFF0F0), Color(0xFFFFF8F2)]
              : const <Color>[Color(0xFFF2F7FF), Color(0xFFF7F4FF)],
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          sample.label,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            sample.url,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isLive ? const Color(0xFFE94242) : const Color(0xFF4975E8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isLive ? Icons.wifi_tethering_rounded : Icons.ondemand_video,
            color: Colors.white,
          ),
        ),
        trailing: const Icon(Icons.play_circle_outline),
        onTap: onTap,
      ),
    );
  }
}

class _NowPlayingCard extends StatelessWidget {
  const _NowPlayingCard({
    super.key,
    required this.videoId,
    required this.kind,
    required this.controller,
  });

  final String? videoId;
  final _SampleKind? kind;
  final Object? controller;

  @override
  Widget build(BuildContext context) {
    final kindLabel = switch (kind) {
      _SampleKind.live => 'Live',
      _SampleKind.recorded => 'Recorded',
      null => 'Unknown',
    };

    final chipColor = switch (kind) {
      _SampleKind.live => const Color(0xFFFFEAEA),
      _SampleKind.recorded => const Color(0xFFEAF3FF),
      null => const Color(0xFFF0F3F8),
    };

    final chipTextColor = switch (kind) {
      _SampleKind.live => const Color(0xFFC53333),
      _SampleKind.recorded => const Color(0xFF2F5FB6),
      null => const Color(0xFF576678),
    };

    final playbackRow = _PlaybackStatus(controller: controller);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF3FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.play_circle_fill, color: Color(0xFF325EA8)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Now Playing',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: chipColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        kindLabel,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          color: chipTextColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ID: ${videoId ?? '-'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                playbackRow,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackStatus extends StatelessWidget {
  const _PlaybackStatus({required this.controller});

  final Object? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) {
      return Text('Playback: -', style: Theme.of(context).textTheme.bodySmall);
    }

    if (c is ytf.YoutubePlayerController) {
      return ValueListenableBuilder<ytf.YoutubePlayerValue>(
        valueListenable: c,
        builder: (context, value, _) {
          final status = value.isPlaying
              ? 'Playing'
              : (value.playerState == ytf.PlayerState.buffering
                    ? 'Buffering'
                    : 'Paused');

          return Text(
            'Playback: $status',
            style: Theme.of(context).textTheme.bodySmall,
          );
        },
      );
    }

    return Text('Playback: -', style: Theme.of(context).textTheme.bodySmall);
  }
}
