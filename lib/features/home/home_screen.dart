import 'package:flutter/material.dart';

import 'data/search_history_store.dart';
import 'search_result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  List<String> _history = const [];

  static const List<String> _suggestedTopics = [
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
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _entrance.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {});
  }

  void _loadHistory() => setState(() => _history = SearchHistoryStore.read());

  Future<void> _submit([String? value]) async {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Type something to search'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    _focusNode.unfocus();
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
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isFocused = _focusNode.hasFocus;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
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
                            colors: [
                              scheme.primary,
                              scheme.primary.withValues(alpha: 0.8),
                            ],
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
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 40,
                          color: Colors.white,
                        ),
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

                    // Suggestions & Recent Searches Dropdown (when focused)
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOutCubic,
                      child: isFocused
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: _buildSuggestionsCard(scheme, text),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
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
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Search videos, channels, topics...',
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 12),
            child: Icon(
              Icons.search_rounded,
              color: scheme.primary,
              size: 22,
            ),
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
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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

  Widget _buildSuggestionsCard(ColorScheme scheme, TextTheme text) {
    final queryText = _controller.text.trim().toLowerCase();

    // Filter history matching typed query (if any)
    final filteredHistory = queryText.isEmpty
        ? _history
        : _history
            .where((item) => item.toLowerCase().contains(queryText))
            .toList();

    return Material(
      color: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.8),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (filteredHistory.isNotEmpty) ...[
              // Header with Clear All
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 12, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent searches',
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    InkWell(
                      onTap: _clearHistory,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 4),
                        child: Text(
                          'Clear all',
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 8),

              // Recent Search Items List
              for (final query in filteredHistory)
                ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                  leading: Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    query,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    tooltip: 'Remove',
                    onPressed: () => _removeQuery(query),
                  ),
                  onTap: () => _submit(query),
                ),
            ] else ...[
              // Topic suggestions when no history exists or no matching history
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Text(
                  'Suggested topics',
                  style: text.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final topic in _suggestedTopics)
                ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                  leading: Icon(
                    Icons.trending_up_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  title: Text(
                    topic,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface,
                    ),
                  ),
                  trailing: Icon(
                    Icons.north_west_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () => _submit(topic),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
