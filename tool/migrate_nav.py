import re, glob

files = glob.glob('lib/features/**/*.dart', recursive=True) + glob.glob('lib/*.dart')

count = 0
for path in files:
    src = open(path, encoding='utf-8').read()
    orig = src

    # All call sites are `Navigator.of(context).push(XScreen.route(...))`,
    # sometimes with the receiver chained onto the next line.
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*PlayerScreen\.route\(\s*([^,\)]+?)\s*,\s*title:\s*([^)]+?)\s*\)\s*\)",
        r"context.openVideo(\1, title: \2)",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*PlayerScreen\.route\(\s*([^,\)]+?)\s*\)\s*\)",
        r"context.openVideo(\1)",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*ChannelDetailScreen\.route\(\s*([^)]+?)\s*\)\s*\)",
        r"context.openChannel(\1)",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*PlaylistScreen\.route\(\s*([^)]+?)\s*\)\s*\)",
        r"context.openPlaylist(\1)",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*DownloadsScreen\.route\(\s*\)\s*\)",
        r"context.openDownloads()",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*LocalPlayerScreen\.route\(\s*([^)]+?)\s*\)\s*\)",
        r"context.push('/local-player', extra: \1)",
        src, flags=re.S)
    src = re.sub(
        r"Navigator\.of\(context\)\s*\.push\(\s*SearchResultScreen\.route\(\s*([^)]+?)\s*\)\s*\)",
        r"context.openSearch(\1)",
        src, flags=re.S)

    if src != orig:
        open(path, 'w', encoding='utf-8', newline='\n').write(src)
        count += 1
        print('migrated', path)
print('files changed:', count)
