import os, sys

def balance(src):
    depth = 0; i = 0; n = len(src)
    in_str = None; esc = False; in_line = False; in_block = False
    while i < n:
        c = src[i]
        if in_line:
            if c == '\n': in_line = False
            i += 1; continue
        if in_block:
            if src.startswith('*/', i): in_block = False; i += 2; continue
            i += 1; continue
        if in_str:
            if esc: esc = False
            elif c == '\\': esc = True
            elif c == in_str: in_str = None
            i += 1; continue
        if c == '/' and i+1 < n and src[i+1] == '/': in_line = True; i += 2; continue
        if c == '/' and i+1 < n and src[i+1] == '*': in_block = True; i += 2; continue
        if c == '"' or c == "'":
            in_str = c; i += 1; continue
        if c == '{': depth += 1
        elif c == '}': depth -= 1
        i += 1
    return depth

root = sys.argv[1] if len(sys.argv) > 1 else '.'
bad = []
for dirpath, _, files in os.walk(root):
    if any(skip in dirpath for skip in ['.git', 'build', '.dart_tool']):
        continue
    for f in files:
        if not f.endswith('.dart'): continue
        p = os.path.join(dirpath, f)
        src = open(p, encoding='utf-8').read()
        d = balance(src)
        if d != 0:
            bad.append((p, d))
        if d > 0:
            with open(p, 'a', encoding='utf-8', newline='') as fh:
                fh.write('}' * d + '\n')
for p, d in bad:
    print(p, 'balance', d)
print('checked')
