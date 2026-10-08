import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/data/channels/channel_parser.dart';

Map<String, dynamic> _lockupVideo(String id, {String title = 'A video'}) =>
  {
    'richItemRenderer': {
      'content': {
        'lockupViewModel': {
          'contentId': id,
          'metadata': {
            'lockupMetadataViewModel': {
              'title': {'content': title},
              'metadata': {
                'contentMetadataViewModel': {
                  'metadataRows': [
                    {
                      'metadataParts': [
                        {'text': {'content': '932K views'}},
                        {'text': {'content': '2 days ago'}},
                      ],
                    },
                  ],
                },
              },
            },
          },
          'contentImage': {
            'thumbnailViewModel': {
              'image': {
                'sources': [
                  {'url': 'https://i.ytimg.com/vi/$id/mqdefault.jpg'},
                  {'url': 'https://i.ytimg.com/vi/$id/hqdefault.jpg'},
                ],
              },
              'overlays': [
                {
                  'thumbnailOverlayTimeStatusRenderer': {
                    'text': {'content': '12:34'},
                  },
                },
              ],
            },
          },
        },
      },
    },
  };

void main() {
  group('ChannelParser.parseChannelHeader', () {
    test('parses the modern pageHeaderViewModel layout', () {
      const data = {
        'header': {
          'pageHeaderRenderer': {
            'content': {
              'pageHeaderViewModel': {
                'title': {
                  'dynamicTextViewModel': {
                    'text': {'content': 'Test Channel'},
                  },
                },
                'image': {
                  'decoratedAvatarViewModel': {
                    'avatar': {
                      'avatarViewModel': {
                        'image': {
                          'sources': [
                            {'url': 'https://example/logo_small.png'},
                            {'url': 'https://example/logo_big.png'},
                          ],
                        },
                      },
                    },
                  },
                },
                'metadata': {
                  'contentMetadataViewModel': {
                    'metadataRows': [
                      {
                        'metadataParts': [
                          {'text': {'content': '@testchannel'}},
                          {'text': {'content': '1.2M subscribers'}},
                          {'text': {'content': '354 videos'}},
                        ],
                      },
                    ],
                  },
                },
                'description': {
                  'descriptionPreviewViewModel': {
                    'description': {'content': 'About this channel.'},
                  },
                },
              },
            },
          },
        },
        'contents': {
          'twoColumnBrowseResultsRenderer': {
            'tabs': [
              {'tabRenderer': {'title': 'Videos', 'selected': true}},
              {'tabRenderer': {'title': 'Shorts'}},
              {'tabRenderer': {'title': 'Live'}},
              {'tabRenderer': {'title': 'Playlists'}},
            ],
          },
        },
      };
      final detail = ChannelParser.parseChannelHeader(data, 'UC123');
      expect(detail, isNotNull);
      expect(detail!.title, 'Test Channel');
      expect(detail.handle, '@testchannel');
      expect(detail.subscriberCountLabel, '1.2M subscribers');
      expect(detail.subscriberCount, 1200000);
      expect(detail.logoUrl, 'https://example/logo_big.png');
      expect(detail.availableTabs, ['videos', 'shorts', 'streams', 'playlists']);
    });

    test('returns null for a page without pageHeaderViewModel', () {
      const data = {'header': {}};
      expect(ChannelParser.parseChannelHeader(data, 'UC1'), isNull);
    });
  });

  group('ChannelParser.parseVideoGrid', () {
    test('parses lockupViewModel items, durations and continuation', () {
      final contents = <dynamic>[
        _lockupVideo('vid1'),
        _lockupVideo('vid2', title: 'Second'),
        {
          'continuationItemRenderer': {
            'continuationEndpoint': {
              'continuationCommand': {'token': 'TOKEN123'},
            },
          },
        },
      ];

      final page = ChannelParser.parseVideoGrid(contents, 'videos');
      expect(page.items.length, 2);
      expect(page.items.first.videoId, 'vid1');
      expect(page.items.first.durationLabel, '12:34');
      expect(page.items.first.viewCount, 932000);
      expect(page.items.first.thumbnailUrl, contains('hqdefault'));
      expect(page.continuationToken, 'TOKEN123');
      expect(page.hasMore, isTrue);
    });

    test('parses sort chips when present', () {
      final contents = <dynamic>[
        {
          'richSectionRenderer': {
            'content': {
              'feedFilterChipBarRenderer': {
                'contents': [
                  {
                    'chipCloudChipRenderer': {
                      'text': {'simpleText': 'Latest'},
                      'navigationEndpoint': {
                        'continuationCommand': {'token': 'chip-latest'},
                      },
                    },
                  },
                  {
                    'chipCloudChipRenderer': {
                      'text': {'simpleText': 'Popular'},
                      'navigationEndpoint': {
                        'continuationCommand': {'token': 'chip-popular'},
                      },
                    },
                  },
                ],
              },
            },
          },
        },
      ];

      final page = ChannelParser.parseVideoGrid(contents, 'videos');
      expect(page.sortChips.length, 2);
      expect(page.sortChips.first.label, 'Latest');
      expect(page.sortChips.first.token, 'chip-latest');
    });

    test('returns no continuation when none exists (end of list)', () {
      final page = ChannelParser.parseVideoGrid([_lockupVideo('v1')], 'videos');
      expect(page.hasMore, isFalse);
    });
  });

  group('ChannelParser.collectPlaylists', () {
    test('collects playlist lockups (new layout) and dedupes', () {
      final node = <String, dynamic>{
        'contents': [
          {
            'lockupViewModel': {
              'contentType': 'LOCKUP_CONTENT_TYPE_PLAYLIST',
              'contentId': 'PL1',
              'metadata': {
                'lockupMetadataViewModel': {
                  'title': {'content': 'My playlist'},
                  'metadata': {
                    'contentMetadataViewModel': {
                      'metadataRows': [
                        {
                          'metadataParts': [
                            {'text': {'content': '35 videos'}},
                          ],
                        },
                      ],
                    },
                  },
                },
              },
              'contentImage': {
                'thumbnailViewModel': {
                  'image': {
                    'sources': [
                      {'url': 'https://example/pl1.jpg'},
                    ],
                  },
                },
              },
            },
          },
          {
            'lockupViewModel': {
              'contentType': 'LOCKUP_CONTENT_TYPE_PLAYLIST',
              'contentId': 'PL1',
              'metadata': {
                'lockupMetadataViewModel': {
                  'title': {'content': 'My playlist'},
                },
              },
            },
          },
          {
            'lockupViewModel': {
              // A video lockup must be ignored here.
              'contentType': 'LOCKUP_CONTENT_TYPE_VIDEO',
              'contentId': 'vid1',
            },
          },
        ],
      };

      final page = ChannelParser.collectPlaylists(node, <String>{});
      expect(page.items.length, 1);
      expect(page.items.first.playlistId, 'PL1');
      expect(page.items.first.videoCountLabel, '35 videos');
    });

    test('parses legacy gridPlaylistRenderer', () {
      final node = <String, dynamic>{
        'gridPlaylistRenderer': {
          'playlistId': 'PL9',
          'title': {'simpleText': 'Legacy playlist'},
          'videoCountShortText': {'simpleText': '12'},
          'thumbnail': {
            'thumbnails': [
              {'url': 'https://example/pl9.jpg'},
            ],
          },
        },
      };

      final page = ChannelParser.collectPlaylists(node, <String>{});
      expect(page.items.length, 1);
      expect(page.items.first.title, 'Legacy playlist');
      expect(page.items.first.videoCountLabel, '12');
    });
  });
}
