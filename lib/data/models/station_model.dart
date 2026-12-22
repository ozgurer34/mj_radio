class StationModel {
  final String id;
  final String name;
  final String streamUrl;
  final String? imageUrl;
  final String? desc;
  final String? metaDataUrl;
  final String? websiteUrl;

  // YENİ EKLENEN ALANLAR
  final String? location;
  final String? longDesc;

  /// false ise istasyon listede gösterilmez (GitHub'daki stations.json'dan
  /// bir radyoyu silmeden geçici kapatmak için). Alan yoksa true sayılır.
  final bool enabled;

  /// Metadata (şarkı bilgisi) çözücüsünün adı. Boşsa [id] kullanılır.
  /// Böylece `id` değişse ya da yeni bir radyo eklense bile var olan bir
  /// çözücüye bağlanabilir. Bkz. MetadataParser.knownParsers.
  final String? metaParser;

  StationModel({
    required this.id,
    required this.name,
    required this.streamUrl,
    this.imageUrl,
    this.desc,
    this.metaDataUrl,
    this.location, // Eklendi
    this.longDesc, // Eklendi
    this.websiteUrl,
    this.enabled = true,
    this.metaParser,
  });

  /// Metadata çözücüsünü seçmekte kullanılan anahtar.
  String get parserKey {
    final p = metaParser?.trim();
    return (p != null && p.isNotEmpty) ? p : id;
  }

  // JSON'dan Model üretme (Factory Constructor)
  factory StationModel.fromJson(Map<String, dynamic> json) {
    return StationModel(
      id: json['id'] as String? ?? 'unknown',
      name: json['name'] as String? ?? 'Unknown Radio',
      streamUrl: json['streamURL'] as String? ?? '',
      imageUrl: json['imageURL'] != null
          ? _fixImagePath(json['imageURL'])
          : null,
      desc: json['desc'] as String?,
      metaDataUrl: json['metaData'] as String?,

      // YENİ EKLENEN JSON EŞLEŞTİRMELERİ
      location: json['location'] as String?,
      longDesc: json['longDesc'] as String?,
      websiteUrl: (json['websiteUrl'] ?? json['websiteURL']) as String?,
      enabled: _parseBool(json['enabled'], true),
      metaParser: json['metaParser']?.toString(),
    );
  }

  // Elle düzenlenen JSON'da true/false yerine "false" ya da 0 yazılırsa da
  // anlaşılsın. Tanınmayan değerde [fallback] döner.
  static bool _parseBool(dynamic v, bool fallback) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final s = v.trim().toLowerCase();
      if (s == 'false' || s == '0' || s == 'no') return false;
      if (s == 'true' || s == '1' || s == 'yes') return true;
    }
    return fallback;
  }

  // Resim yolunu düzelten yardımcı fonksiyon
  static String _fixImagePath(String rawPath) {
    if (rawPath.contains('http')) return rawPath;
    final fileName = rawPath.split('/').last;
    return 'assets/images/stations/$fileName';
  }
}
