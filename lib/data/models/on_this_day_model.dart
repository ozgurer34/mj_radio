class OnThisDayImage {
  final String url;
  final String? thumbnail;

  OnThisDayImage({required this.url, this.thumbnail});

  factory OnThisDayImage.fromJson(Map<String, dynamic> json) {
    return OnThisDayImage(
      url: json['url'] as String? ?? '',
      thumbnail: json['thumbnail'] as String?,
    );
  }
}

class OnThisDayEntry {
  final String id;
  final String dateRaw;
  final String day; // "" ya da "1".."31"
  final String month; // "" ya da tam İngilizce ay adı, örn. "April"
  final String year; // "" ya da "1992"
  final String datePrecision; // "day" | "month" | "year"
  final String title;
  final String description;
  final List<String> category;
  final List<OnThisDayImage> images;
  final List<String> videos; // tam YouTube URL'leri
  final String sourceLink;

  OnThisDayEntry({
    required this.id,
    required this.dateRaw,
    required this.day,
    required this.month,
    required this.year,
    required this.datePrecision,
    required this.title,
    required this.description,
    required this.category,
    required this.images,
    required this.videos,
    required this.sourceLink,
  });

  factory OnThisDayEntry.fromJson(Map<String, dynamic> json) {
    return OnThisDayEntry(
      id: json['id'] as String? ?? '',
      dateRaw: json['date_raw'] as String? ?? '',
      day: json['day'] as String? ?? '',
      month: json['month'] as String? ?? '',
      year: json['year'] as String? ?? '',
      datePrecision: json['date_precision'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category:
          (json['category'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
      images: (json['images'] as List?)
              ?.map((e) => OnThisDayImage.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      videos:
          (json['videos'] as List?)?.map((e) => e.toString()).toList() ??
              const [],
      sourceLink: json['source_link'] as String? ?? '',
    );
  }

  /// Sadece "day" hassasiyetindeki kayıtlar için, verilen gün/ay ile eşleşip
  /// eşleşmediğini kontrol eder. Belirsiz (month/year hassasiyetli) kayıtlar
  /// hiçbir zaman "Bugün Tarihte" listesine girmez.
  bool matchesMonthDay(int targetDay, String targetMonthName) {
    if (datePrecision != 'day') return false;
    if (day.isEmpty || month.isEmpty) return false;
    final parsedDay = int.tryParse(day);
    if (parsedDay == null) return false;
    return parsedDay == targetDay &&
        month.toLowerCase() == targetMonthName.toLowerCase();
  }

  int? get yearAsInt => int.tryParse(year);

  bool get hasImages => images.isNotEmpty;
  bool get hasVideos => videos.isNotEmpty;
  bool get hasSourceLink => sourceLink.isNotEmpty;

  /// Liste/kart görünümü için kısaltılmış başlık.
  /// title alanı genelde "~Ay - Ay Yıl - "gerçek başlık"..." şeklinde geldiği
  /// için ilk " - " bloklarını atlamayı deniyoruz, olmazsa olduğu gibi kısaltıyoruz.
  String get shortTitle {
    final parts = title.split(' - ');
    final candidate = parts.length > 2 ? parts.sublist(2).join(' - ') : title;
    final cleaned = candidate.trim().isEmpty ? title : candidate.trim();
    return cleaned.length > 100 ? '${cleaned.substring(0, 100)}…' : cleaned;
  }

  /// Tarihin ekranda gösterilecek kısa hali, örn. "20 February 1992" ya da
  /// "April 1992" ya da sadece "1992".
  String get displayDate {
    if (dateRaw.isNotEmpty) return dateRaw;
    if (day.isNotEmpty && month.isNotEmpty && year.isNotEmpty) {
      return '$day $month $year';
    }
    if (month.isNotEmpty && year.isNotEmpty) return '$month $year';
    if (year.isNotEmpty) return year;
    return '';
  }
}