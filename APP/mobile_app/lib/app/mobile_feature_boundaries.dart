class MobileFeatureBoundaries {
  const MobileFeatureBoundaries._();

  static const cancelledFeatures = <MobileForbiddenFeature>[
    MobileForbiddenFeature(
      id: 'custom_card_display_template_system',
      summary: 'No custom card display template system.',
    ),
    MobileForbiddenFeature(
      id: 'ten_saved_templates',
      summary: 'No 10 saved templates.',
    ),
    MobileForbiddenFeature(
      id: 'custom_element_size_editor',
      summary: 'No custom element size editor.',
    ),
    MobileForbiddenFeature(
      id: 'mobile_card_group_switching',
      summary: 'No mobile-side card group switching.',
    ),
    MobileForbiddenFeature(
      id: 'page_indicator_dots',
      summary: 'No page indicator dots.',
    ),
    MobileForbiddenFeature(
      id: 'tap_ten_confirmation_dialog',
      summary: 'No confirmation dialog after tapping 10.',
    ),
    MobileForbiddenFeature(id: 'tts_fallback', summary: 'No TTS fallback.'),
    MobileForbiddenFeature(id: 'image_editing', summary: 'No image editing.'),
    MobileForbiddenFeature(id: 'audio_editing', summary: 'No audio editing.'),
    MobileForbiddenFeature(
      id: 'qr_code_first_connection_flow',
      summary: 'No QR-code-first connection flow.',
    ),
    MobileForbiddenFeature(
      id: 'visible_grid_border_hand_sketch_ui',
      summary: 'No visible grid/border UI matching the hand sketch.',
    ),
    MobileForbiddenFeature(
      id: 'random_colorful_theme',
      summary: 'No random colorful theme.',
    ),
    MobileForbiddenFeature(
      id: 'cloud_sharing',
      summary: 'No cloud sharing in first version.',
    ),
    MobileForbiddenFeature(
      id: 'public_vocabulary_marketplace',
      summary: 'No public vocabulary marketplace.',
    ),
    MobileForbiddenFeature(
      id: 'advanced_spaced_repetition',
      summary: 'No spaced repetition algorithm beyond familiarity sorting.',
    ),
  ];

  static const Set<String> forbiddenRouteFragments = <String>{
    'template',
    'templates',
    'element-size',
    'size-editor',
    'group-switch',
    'switch-group',
    'page-dots',
    'page-indicator',
    'tts',
    'text-to-speech',
    'image-editor',
    'image-editing',
    'audio-editor',
    'audio-editing',
    'qr',
    'qr-code',
    'cloud-share',
    'cloud-sharing',
    'marketplace',
    'public-vocabulary',
    'spaced-repetition',
    'srs',
  };

  static const Set<String> forbiddenPackageNames = <String>{
    'flutter_tts',
    'text_to_speech',
    'speech_to_text',
    'smooth_page_indicator',
    'dots_indicator',
    'page_indicator',
    'qr_code_scanner',
    'mobile_scanner',
    'image_cropper',
    'image_editor',
    'photo_manager',
    'audio_waveforms',
    'ffmpeg_kit_flutter',
    'firebase_core',
    'cloud_firestore',
    'firebase_storage',
    'firebase_auth',
    'supabase_flutter',
  };

  static List<String> findForbiddenRouteFragments(Iterable<String> routePaths) {
    final matches = <String>[];
    for (final path in routePaths) {
      final normalized = path.toLowerCase();
      for (final fragment in forbiddenRouteFragments) {
        if (normalized.contains(fragment)) {
          matches.add('$path -> $fragment');
        }
      }
    }
    return matches;
  }

  static void debugAssertAllowedRoutePaths(Iterable<String> routePaths) {
    assert(() {
      final matches = findForbiddenRouteFragments(routePaths);
      if (matches.isNotEmpty) {
        throw StateError(
          'M24 forbidden mobile route fragment(s): ${matches.join(', ')}',
        );
      }
      return true;
    }());
  }
}

class MobileForbiddenFeature {
  const MobileForbiddenFeature({required this.id, required this.summary});

  final String id;
  final String summary;
}
