p = 'test/features/channels/bloc/saved_channels_bloc_test.dart'
src = open(p, encoding='utf-8').read()
src = src.replace(
    """    expect(bloc.state.channels.length, 1);
  });

class _NoopVideoRepository""",
    """    expect(bloc.state.channels.length, 1);
  });
}

class _NoopVideoRepository""",
)
# Remove a stray extra closing brace at EOF if present
while src.endswith('}\n}') or src.endswith('}\r\n}'):
    src = src[:-2] + '}'
open(p, 'w', encoding='utf-8', newline='\n').write(src)
print('done')
