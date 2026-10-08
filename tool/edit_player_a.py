p = 'lib/features/player/player_screen.dart'
src = open(p, encoding='utf-8').read()
misses = []

def rep(a, b):
    global src
    if a in src:
        src = src.replace(a, b)
    else:
        misses.append(a[:70])

# 1. PlayerView state: remove lifecycle observer + player key; add session handle.
rep(
    """class _PlayerViewState extends State<PlayerView> with WidgetsBindingObserver {
  bool _expanded = false;

  /// Handle to the inline player so it can be paused when the app is
  /// backgrounded or when a related video is opened on top.
  final GlobalKey<VideoPlayerWidgetState> _playerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _playerKey.currentState?.pause();
    }
  }
""",
    """class _PlayerViewState extends State<PlayerView> {
  bool _expanded = false;

  PlaybackSession get _session => getIt<PlaybackSession>();
""")

# 2. AppBar: minimize action.
rep(
    """          IconButton(
            tooltip: 'Copy video link',
            icon: const Icon(Icons.link_rounded),
            onPressed: () => _copyLink(widget.videoId),
          ),
        ],
      ),""",
    """          IconButton(
            tooltip: 'Copy video link',
            icon: const Icon(Icons.link_rounded),
            onPressed: () => _copyLink(widget.videoId),
          ),
          IconButton(
            tooltip: 'Minimize player',
            icon: const Icon(Icons.picture_in_picture_alt_rounded),
            onPressed: () {
              _session.minimize();
              context.pop();
            },
          ),
        ],
      ),""")

# 3. Body: BlocBuilder -> PopScope + BlocConsumer binding the session.
rep(
    """      body: BlocBuilder<PlayerBloc, PlayerState>(
        builder: (context, state) {""",
    """      body: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          // Backing out of the player keeps audio/video running in the
          // mini-player; the session is only stopped from there.
          if (didPop) _session.minimize();
        },
        child: BlocConsumer<PlayerBloc, PlayerState>(
        listenWhen: (prev, cur) => prev.status != cur.status,
        listener: (context, state) {
          if (state.status != PlayerStatus.success) return;
          final detail = state.detail!;
          // Schedule outside the build phase: load() mutates the session
          // and notifies its listeners.
          schedulePlayback(() {
            _session.load(
              id: widget.videoId,
              streamUrl: state.streamUrl,
              formats: detail.availableFormats,
              title: detail.title,
              author: detail.author,
              thumbnailUrl: detail.thumbnailUrl,
            );
          });
        },
        builder: (context, state) {""")

# 4. Player widget slot -> shared session view.
rep(
    """                      child: VideoPlayerWidget(
                        key: _playerKey,
                        streamUrl: state.streamUrl!,
                        formats: detail.availableFormats,
                      ),""",
    """                      child: SessionPlayerView(session: _session),""")

open(p, 'w', encoding='utf-8', newline='\n').write(src)
if misses:
    print('MISSES:')
    for m in misses:
        print(' -', m)
else:
    print('all edits applied')
