import re, glob

# Remove the now-unused static route factories.
patterns = [
    re.compile(
        r"\n  static Route<void> route\([^)]*\)\s*\{[^{}]*\{[^{}]*\}[^{}]*\}\s*\n",
        re.S),
    re.compile(
        r"\n  static Route<void> route\([^)]*\)\s*\{\s*return MaterialPageRoute\([^;]*\);\s*\}\s*\n",
        re.S),
]

for path in glob.glob('lib/features/**/*.dart', recursive=True):
    src = open(path, encoding='utf-8').read()
    orig = src
    for p in patterns:
        src = p.sub('\n', src)
    # simple single-expression route factories
    src = re.sub(
        r"\n  static Route<void> route\([^)]*\) => MaterialPageRoute\([^;]*\);\n",
        '\n', src)
    if src != orig:
        open(path, 'w', encoding='utf-8', newline='\n').write(src)
        print('cleaned routes in', path)

# Ensure the router import exists wherever AppNavigation extension is used.
need = [
    'lib/features/channels/channel_detail_screen.dart',
    'lib/features/home/search_result_screen.dart',
    'lib/features/player/player_screen.dart',
    'lib/features/playlists/playlist_screen.dart',
    'lib/features/general/general_screen.dart',
    'lib/features/downloads/downloads_screen.dart',
]
for path in need:
    src = open(path, encoding='utf-8').read()
    if 'core/router/app_router.dart' in src:
        continue
    lines = src.split('\n')
    last_pkg = max(i for i, l in enumerate(lines) if l.startswith("import 'package:"))
    lines.insert(last_pkg + 1, "import '../../core/router/app_router.dart';")
    open(path, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines))
    print('import added to', path)
