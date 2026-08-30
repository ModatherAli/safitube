import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../channels/bloc/saved_channels_bloc.dart';
import '../channels/bloc/saved_channels_state.dart';
import '../channels/channel_detail_screen.dart';
import 'data/search_history_store.dart';
import 'search_result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  List<String> _history = const [];

  static const List<String> _quickTopics = [
    'Flutter Dev',
    'Tech Reviews',
    'Lo-Fi Beats',
    'Documentaries',
    'Science',
    'Minimalism',
  ];

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _entrance.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _loadHistory() => setState(() => _history = SearchHistoryStore.read());

  Future<void> _submit([String? value]) async {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type something to search'), duration: Duration(seconds: 2)),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    await SearchHistoryStore.add(query);
    if (!mounted) return;
    _loadHistory();
    await Navigator.of(context).push(SearchResultScreen.route(query));
    if (!mounted) return;
    _loadHistory();
  }

  Future<void> _removeQuery(String query) async {
    await SearchHistoryStore.remove(query);
    if (!mounted) return;
    _loadHistory();
  }

  Future<void> _clearHistory() async {
    await SearchHistoryStore.clear();
    if (!mounted) return;
    _loadHistory();
  }

  Widget _stagger(Widget child, Interval interval) {
    final curved = CurvedAnimation(parent: _entrance, curve: interval);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Icon / Logo
                  _stagger(
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.8)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.play_arrow_rounded, size: 40, color: Colors.white),
                    ),
                    const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
                  ),
                  const SizedBox(height: 20),

                  // App Title & Tagline
                  _stagger(
                    Column(
                      children: [
                        Text(
                          'SafiTube',
                          style: text.headlineLarge?.copyWith(
                            letterSpacing: -0.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pure, distraction-free video streaming',
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            letterSpacing: 0.1,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    const Interval(0.1, 0.55, curve: Curves.easeOutCubic),
                  ),
                  const SizedBox(height: 32),

                  // Search Field
                  _stagger(
                    _buildSearchField(scheme),
                    const Interval(0.2, 0.7, curve: Curves.easeOutCubic),
                  ),

                  // Subscribed Channels Quick Row (if any)
                  _buildSubscribedChannelsShelf(scheme, text),

                  // Recent Searches or Quick Topics
                  const SizedBox(height: 24),
                  if (_history.isNotEmpty)
                    _stagger(
                      _buildHistory(scheme, text),
                      const Interval(0.4, 0.9, curve: Curves.easeOutCubic),
                    )
                  else
                    _stagger(
                      _buildQuickTopics(scheme, text),
                      const Interval(0.4, 0.9, curve: Curves.easeOutCubic),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(ColorScheme scheme) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'Search videos, channels, topics...',
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 12),
            child: Icon(Icons.search_rounded, color: scheme.primary, size: 22),
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, child) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () {
                  _controller.clear();
                  setState(() {});
                },
              );
            },
          ),
          filled: true,
          fillColor: scheme.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: scheme.primary, width: 1.8),
          ),
        ),
      ),
    );
  }

  Widget _buildSubscribedChannelsShelf(ColorScheme scheme, TextTheme text) {
    return BlocBuilder<SavedChannelsBloc, SavedChannelsState>(
      builder: (context, state) {
        if (state.channels.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Subscribed Channels',
                style: text.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: state.channels.length,
                separatorBuilder: (context, index) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final channel = state.channels[index];
                  return InkWell(
                    onTap: () =>
                        Navigator.of(context).push(ChannelDetailScreen.route(channel.channelId)),
                    borderRadius: BorderRadius.circular(30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.outlineVariant, width: 1.5),
                          ),
                          child: ClipOval(
                            child: CachedNetworkImage(
                              imageUrl: channel.logoUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: scheme.surfaceContainerHighest,
                                child: Icon(
                                  Icons.person_rounded,
                                  color: scheme.onSurfaceVariant,
                                  size: 22,
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: scheme.surfaceContainerHighest,
                                child: Icon(
                                  Icons.person_rounded,
                                  color: scheme.onSurfaceVariant,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 58,
                          child: Text(
                            channel.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(fontSize: 10.5),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHistory(ColorScheme scheme, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Searches',
              style: text.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: _clearHistory,
              style: TextButton.styleFrom(
                foregroundColor: scheme.onSurfaceVariant,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Clear all'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final query in _history)
              InputChip(
                avatar: Icon(Icons.history_rounded, size: 16, color: scheme.onSurfaceVariant),
                label: Text(query, overflow: TextOverflow.ellipsis),
                onPressed: () => _submit(query),
                onDeleted: () => _removeQuery(query),
                deleteIconColor: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                side: BorderSide(color: scheme.outlineVariant),
                backgroundColor: scheme.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                labelStyle: text.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickTopics(ColorScheme scheme, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Popular Topics',
            style: text.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final topic in _quickTopics)
              ActionChip(
                avatar: Icon(Icons.trending_up_rounded, size: 16, color: scheme.primary),
                label: Text(topic),
                onPressed: () => _submit(topic),
                backgroundColor: scheme.surface,
                side: BorderSide(color: scheme.outlineVariant),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                labelStyle: text.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
