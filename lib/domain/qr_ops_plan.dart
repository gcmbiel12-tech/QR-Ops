enum QrOpsPlan { free, professional }

/// Product rules shared by the UI and business logic.
class QrOpsPlanCapabilities {
  const QrOpsPlanCapabilities({
    required this.customLogo,
    required this.adFree,
    required this.pngResolutions,
    required this.enabledContentTypes,
    required this.customVisualColors,
    required this.visualModelIds,
    required this.visualPaletteIds,
    required this.visualFrames,
    required this.batchCreationLimit,
    this.monthlyCreationQuota,
    this.localHistoryLimit,
  });

  final bool customLogo;
  final bool adFree;
  final List<int> pngResolutions;
  final Set<String> enabledContentTypes;
  final bool customVisualColors;
  final Set<String> visualModelIds;
  final Set<String> visualPaletteIds;
  final Set<String> visualFrames;
  final int batchCreationLimit;
  final int? monthlyCreationQuota;
  final int? localHistoryLimit;
}

class QrOpsPlans {
  QrOpsPlans._();

  static const pngResolutions = <int>[256, 512, 1024, 2048];

  // SMS remains supported for compatibility with existing records.
  static const supportedContentTypes = <String>{
    'text',
    'url',
    'image',
    'pdf',
    'phone',
    'email',
    'wifi',
    'whatsapp',
  };

  static const basicVisualModels = <String>{
    'creator-clean',
    'business-blue',
    'business-minimal',
    'home-wifi',
    'home-coffee',
    'home-plaque',
    'home-cat',
    'home-photo',
    'party-birthday',
    'party-christmas',
    'party-gift',
    'party-wedding',
    'party-love',
    'creator-gradient',
    'creator-sticker',
    'commerce-menu',
  };
  static const allVisualModels = <String>{
    ...basicVisualModels,
    'creator-pop',
    'event-scan',
    'commerce-blue',
    'commerce-green',
    'event-contact',
    'creator-floral',
  };
  static const basicVisualPalettes = <String>{
    'classic',
    'corporate-blue',
    'minimal',
    'coffee',
    'olive',
    'rose',
    'sky',
    'night-cat',
    'party',
    'christmas',
    'tropical',
  };
  static const allVisualPalettes = <String>{
    ...basicVisualPalettes,
    'purple-pink',
    'green-white',
    'berry',
    'ocean',
    'forest',
    'sunset',
    'lavender',
    'charcoal',
  };
  static const basicVisualFrames = <String>{
    'none',
    'simple',
    'text',
    'plaque',
    'mug',
    'house',
    'cat',
    'polaroid',
    'wreath',
    'sticker',
    'gift',
    'party',
    'christmas',
  };
  static const allVisualFrames = <String>{
    ...basicVisualFrames,
    'floral',
    'botanical',
    'stars',
    'hearts',
    'confetti',
  };

  static const free = QrOpsPlanCapabilities(
    customLogo: false,
    adFree: false,
    pngResolutions: [256, 512, 1024],
    enabledContentTypes: supportedContentTypes,
    customVisualColors: false,
    visualModelIds: basicVisualModels,
    visualPaletteIds: basicVisualPalettes,
    visualFrames: basicVisualFrames,
    batchCreationLimit: 50,
    monthlyCreationQuota: null,
    localHistoryLimit: null,
  );

  static const professional = QrOpsPlanCapabilities(
    customLogo: true,
    adFree: true,
    pngResolutions: pngResolutions,
    enabledContentTypes: supportedContentTypes,
    customVisualColors: true,
    visualModelIds: allVisualModels,
    visualPaletteIds: allVisualPalettes,
    visualFrames: allVisualFrames,
    batchCreationLimit: 500,
    monthlyCreationQuota: null,
    localHistoryLimit: null,
  );

  static QrOpsPlanCapabilities forPlan(QrOpsPlan plan) => switch (plan) {
    QrOpsPlan.free => free,
    QrOpsPlan.professional => professional,
  };
}
