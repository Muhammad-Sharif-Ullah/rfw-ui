import 'package:flutter_test/flutter_test.dart';
import 'package:rfw_theme/rfw_theme.dart';

import 'support/theme_document.dart';

/// What the parser does with a document it did not write.
///
/// A theme document is data an operator typed into a console, not code that
/// compiled, so the interesting cases are all the ways it can be wrong: the
/// parser's job is to name the key and refuse, never to guess.
void main() {
  test('a complete document maps onto the spec', () {
    final ThemeSpec spec = ThemeSpecModel.fromRfw(themeDocument());

    expect(spec.name, 'Fixture');
    expect(spec.brightness, ThemeBrightness.dark);
    expect(spec.colors.primary, 0xFF8BFF3C);
    expect(spec.typography.fontFamily, isNull);
    expect(spec.typography.body.size, 14.0);
    expect(spec.shape.radiusMedium, 10.0);
    expect(spec.spacing.md, 16.0);
    expect(spec.components.card.radius, 14.0);
    expect(spec.components.appBar.centerTitle, isFalse);
  });

  test('two readings of one document are the same value', () {
    // Load-bearing, and not merely tidy: a caller holding the previous spec
    // compares it against the newly fetched one to decide whether to rebuild
    // its ThemeData. Identity equality would rebuild on every poll.
    expect(
      ThemeSpecModel.fromRfw(themeDocument()),
      ThemeSpecModel.fromRfw(themeDocument()),
    );
    final Map<String, Object?> other = themeDocument();
    section(other, 'colors')['primary'] = 0xFF000001;
    expect(
      ThemeSpecModel.fromRfw(other),
      isNot(ThemeSpecModel.fromRfw(themeDocument())),
    );
  });

  test('an int is accepted where a double is expected', () {
    // 12 and 12.0 are the same number to whoever typed the document; JSON and
    // RFW both keep them distinct.
    final Map<String, Object?> document = themeDocument();
    section(document, 'shape')['radiusMedium'] = 12;

    expect(ThemeSpecModel.fromRfw(document).shape.radiusMedium, 12.0);
  });

  test('a missing key names its full path instead of failing vaguely', () {
    final Map<String, Object?> document = themeDocument();
    section(document, 'colors').remove('onPrimary');

    expect(
      () => ThemeSpecModel.fromRfw(document),
      throwsA(
        isA<ThemeFormatException>().having(
          (ThemeFormatException e) => e.toString(),
          'message',
          allOf(contains('colors.onPrimary'), contains('missing')),
        ),
      ),
    );
  });

  test('a missing section names the section', () {
    final Map<String, Object?> document = themeDocument()..remove('components');

    expect(
      () => ThemeSpecModel.fromRfw(document),
      throwsA(
        isA<ThemeFormatException>()
            .having((ThemeFormatException e) => e.path, 'path', 'components')
            .having(
              (ThemeFormatException e) => e.detail,
              'detail',
              'missing section',
            ),
      ),
    );
  });

  test('a wrong type is reported, not coerced', () {
    final Map<String, Object?> document = themeDocument();
    section(document, 'components')['button'] = 'not a map';

    expect(
      () => ThemeSpecModel.fromRfw(document),
      throwsA(
        isA<ThemeFormatException>().having(
          (ThemeFormatException e) => e.path,
          'path',
          'components.button',
        ),
      ),
    );
  });

  test('an unknown brightness is rejected', () {
    final Map<String, Object?> document = themeDocument()
      ..['brightness'] = 'dusk';

    expect(
      () => ThemeSpecModel.fromRfw(document),
      throwsA(
        isA<ThemeFormatException>().having(
          (ThemeFormatException e) => e.toString(),
          'message',
          contains('dusk'),
        ),
      ),
    );
  });

  group('a colour outside 32-bit ARGB is refused', () {
    // Color() masks whatever it is handed down to 32 bits, so an out-of-range
    // value does not fail anywhere -- it paints a colour nobody wrote, which
    // is the one failure mode this parser exists to prevent.
    for (final (String what, Object value) probe in <(String, Object)>[
      ('one bit too wide', 0x1FF8BFF3C),
      ('negative', -1),
    ]) {
      test(probe.$1, () {
        final Map<String, Object?> document = themeDocument();
        section(document, 'colors')['primary'] = probe.$2;

        expect(
          () => ThemeSpecModel.fromRfw(document),
          throwsA(
            isA<ThemeFormatException>()
                .having(
                  (ThemeFormatException e) => e.path,
                  'path',
                  'colors.primary',
                )
                .having(
                  (ThemeFormatException e) => e.detail,
                  'detail',
                  contains('4294967295'),
                ),
          ),
        );
      });
    }

    test('a component colour is bounded too', () {
      final Map<String, Object?> document = themeDocument();
      section(section(document, 'components'), 'card')['background'] =
          0x100000000;

      expect(
        () => ThemeSpecModel.fromRfw(document),
        throwsA(
          isA<ThemeFormatException>().having(
            (ThemeFormatException e) => e.path,
            'path',
            'components.card.background',
          ),
        ),
      );
    });

    test('the bounds themselves are accepted', () {
      final Map<String, Object?> document = themeDocument();
      section(document, 'colors')['primary'] = 0;
      section(document, 'colors')['onPrimary'] = 0xFFFFFFFF;

      final ThemeSpec spec = ThemeSpecModel.fromRfw(document);
      expect(spec.colors.primary, 0);
      expect(spec.colors.onPrimary, 0xFFFFFFFF);
    });
  });

  group('typography.fontFamily is the one optional key', () {
    test('absent means the platform default', () {
      final Map<String, Object?> document = themeDocument();
      section(document, 'typography').remove('fontFamily');

      expect(ThemeSpecModel.fromRfw(document).typography.fontFamily, isNull);
    });

    test('a string is taken as given', () {
      final Map<String, Object?> document = themeDocument();
      section(document, 'typography')['fontFamily'] = 'Inter';

      expect(ThemeSpecModel.fromRfw(document).typography.fontFamily, 'Inter');
    });

    test('optional is not untyped', () {
      final Map<String, Object?> document = themeDocument();
      section(document, 'typography')['fontFamily'] = 42;

      expect(
        () => ThemeSpecModel.fromRfw(document),
        throwsA(isA<ThemeFormatException>()),
      );
    });
  });
}
