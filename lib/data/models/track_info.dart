class TrackInfo {
  final String title;
  final String artist;
  final String? coverUrl; // API'den veya yerel dosyadan gelen resim
  final bool isLocalMatch; // Veritabanımızda bulduk mu?

  TrackInfo({
    required this.title,
    required this.artist,
    this.coverUrl,
    this.isLocalMatch = false,
  });

  // Boş durum için factory (Radyo ilk açıldığında veya veri yokken)
  factory TrackInfo.empty() {
    return TrackInfo(title: "Radio Loading...", artist: "MJJ Radio");
  }

  @override
  String toString() => '$artist - $title';
}
