/// A theme document of the shape the console serves at `/theme/<slot>.json`,
/// and the shape `parseDataFile` produces for the same theme written as
/// `.rfwtxt`.
///
/// Written out here rather than read off disk: the package is published on its
/// own, so its tests cannot reach for an app's assets or this repository's
/// seed files. The values are deliberately distinctive -- no two numbers in it
/// are the same unless they mean the same thing -- so an assertion that reads
/// one back can only have come from the key it names.
///
/// A fresh map every call, because every probe below mutates it.
Map<String, Object?> themeDocument() => <String, Object?>{
  'name': 'Fixture',
  'brightness': 'dark',
  'colors': <String, Object?>{
    'primary': 0xFF8BFF3C,
    'onPrimary': 0xFF0B1402,
    'primaryContainer': 0xFF2C4417,
    'onPrimaryContainer': 0xFFD6FFB8,
    'secondary': 0xFF7FD4FF,
    'onSecondary': 0xFF04222E,
    'secondaryContainer': 0xFF1B3A48,
    'onSecondaryContainer': 0xFFCDEEFF,
    'surface': 0xFF131316,
    'onSurface': 0xFFF2F2F4,
    'surfaceContainer': 0xFF1D1D21,
    'surfaceContainerHighest': 0xFF26262B,
    'onSurfaceVariant': 0xFFA8A8B0,
    'background': 0xFF0A0A0C,
    'onBackground': 0xFFF2F2F3,
    'error': 0xFFFF6B6B,
    'onError': 0xFF3A0A0A,
    'errorContainer': 0xFF4D1A1A,
    'onErrorContainer': 0xFFFFD9D9,
    'outline': 0xFF3C3C42,
    'outlineVariant': 0xFF2A2A2F,
    'shadow': 0xFF000000,
    'scrim': 0xAA000000,
    'inverseSurface': 0xFFF2F2F5,
    'onInverseSurface': 0xFF131317,
  },
  'typography': <String, Object?>{
    'fontFamily': null,
    'display': <String, Object?>{
      'size': 31.0,
      'weight': 700,
      'height': 1.16,
      'letterSpacing': -0.5,
    },
    'headline': <String, Object?>{
      'size': 22.0,
      'weight': 650,
      'height': 1.25,
      'letterSpacing': -0.2,
    },
    'title': <String, Object?>{
      'size': 16.0,
      'weight': 600,
      'height': 1.3,
      'letterSpacing': 0.0,
    },
    'body': <String, Object?>{
      'size': 14.0,
      'weight': 400,
      'height': 1.45,
      'letterSpacing': 0.1,
    },
    'label': <String, Object?>{
      'size': 12.5,
      'weight': 500,
      'height': 1.35,
      'letterSpacing': 0.3,
    },
  },
  'shape': <String, Object?>{
    'radiusSmall': 6.0,
    'radiusMedium': 10.0,
    'radiusLarge': 18.0,
    'borderWidth': 1.0,
    'focusedBorderWidth': 1.6,
  },
  'spacing': <String, Object?>{
    'xs': 4.0,
    'sm': 8.0,
    'md': 16.0,
    'lg': 24.0,
    'xl': 32.0,
  },
  'components': <String, Object?>{
    'appBar': <String, Object?>{
      'background': 0xFF0A0A0D,
      'foreground': 0xFFF2F2F6,
      'elevation': 0.0,
      'centerTitle': false,
    },
    'button': <String, Object?>{
      'height': 48.0,
      'horizontalPadding': 20.0,
      'textSize': 15.0,
      'textWeight': 600,
      'elevation': 0.0,
    },
    'input': <String, Object?>{
      'fill': 0xFF1D1D22,
      'filled': true,
      'hint': 0xFF84848C,
      'border': 0xFF2E2E36,
      'focusedBorder': 0xFF8BFF3D,
      'radius': 11.0,
      'verticalPadding': 14.0,
      'horizontalPadding': 13.0,
    },
    'card': <String, Object?>{
      'background': 0xFF16161B,
      'radius': 14.0,
      'elevation': 0.0,
      'borderColor': 0xFF26262C,
    },
    'chip': <String, Object?>{
      'background': 0xFF1D1D23,
      'selectedBackground': 0xFF2C4418,
      'foreground': 0xFFE4E4E8,
      'radius': 8.0,
    },
    'divider': <String, Object?>{'color': 0xFF26262D, 'thickness': 1.0},
    'snackBar': <String, Object?>{
      'background': 0xFF26262E,
      'foreground': 0xFFF2F2F7,
      'radius': 10.0,
    },
    'dialog': <String, Object?>{'background': 0xFF1D1D24, 'radius': 18.0},
  },
};

/// The section of [themeDocument] called [name], for a probe to mutate.
Map<String, Object?> section(Map<String, Object?> document, String name) =>
    document[name]! as Map<String, Object?>;
