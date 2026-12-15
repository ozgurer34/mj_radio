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
  });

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
    );
  }

  // Resim yolunu düzelten yardımcı fonksiyon
  static String _fixImagePath(String rawPath) {
    if (rawPath.contains('http')) return rawPath;
    final fileName = rawPath.split('/').last;
    return 'assets/images/stations/$fileName';
  }
}
