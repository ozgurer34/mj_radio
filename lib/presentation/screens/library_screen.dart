import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../service_locator.dart';
import 'song_detail_screen.dart';
import 'album_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _allSongs = [];
  List<dynamic> _allAlbums = [];

  List<dynamic> _filteredSongs = [];
  List<dynamic> _filteredAlbums = [];

  // --- ERA FİLTRESİ İÇİN YENİ DEĞİŞKENLER ---
  String _selectedEra = 'All';
  final List<String> _eras = [
    'All',
    'The Jackson 5',
    'The Jacksons',
    'Motown',
    'Epic/Sony',
    'Single',
    'Concert',
    'Collection',
    'Remix - Mix',
    'Friends',
    'Unreleased',
  ];

  final Color _bgStart = const Color(0xFF4C566A);
  final Color _bgEnd = const Color(0xFF000000);
  final Color _accent = const Color(0xFFBF616A);
  final Color _textMain = const Color(0xFFECEFF4);
  final Color _textSub = const Color(0xFFD8DEE9);
  final Color _cardBg = const Color(0xFF3B4252);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _allSongs = metadataService.allSongs;
    _allAlbums = metadataService.allAlbums;
    _filteredSongs = _allSongs;
    _filteredAlbums = _allAlbums;

    _searchController.addListener(_applyFilters);
  }

  // YENİ AKILLI ARAMA VE ERA FİLTRELEME FONKSİYONU
  void _applyFilters() {
    final query = _searchController.text.toLowerCase().trim();

    setState(() {
      // 1. ŞARKI ARAMA (Sadece isme göre, Era filtresinden bağımsız)
      if (query.isEmpty) {
        _filteredSongs = _allSongs;
      } else {
        List<dynamic> tempSongs = _allSongs.where((song) {
          final name = (song['name'] ?? '').toLowerCase();
          return name.contains(query);
        }).toList();

        tempSongs.sort((a, b) {
          final nameA = (a['name'] ?? '').toLowerCase();
          final nameB = (b['name'] ?? '').toLowerCase();
          if (nameA == query && nameB != query) return -1;
          if (nameB == query && nameA != query) return 1;
          if (nameA.startsWith(query) && !nameB.startsWith(query)) return -1;
          if (nameB.startsWith(query) && !nameA.startsWith(query)) return 1;
          return nameA.compareTo(nameB);
        });
        _filteredSongs = tempSongs;
      }

      // 2. ALBÜM ARAMA (Önce Era, Sonra Metin)
      List<dynamic> tempAlbums = _allAlbums;

      if (_selectedEra != 'All') {
        tempAlbums = tempAlbums
            .where((album) => album['era'] == _selectedEra)
            .toList();
      }

      if (query.isNotEmpty) {
        tempAlbums = tempAlbums.where((album) {
          final title = (album['album'] ?? '').toLowerCase();
          return title.contains(query);
        }).toList();

        tempAlbums.sort((a, b) {
          final titleA = (a['album'] ?? '').toLowerCase();
          final titleB = (b['album'] ?? '').toLowerCase();
          if (titleA == query && titleB != query) return -1;
          if (titleB == query && titleA != query) return 1;
          if (titleA.startsWith(query) && !titleB.startsWith(query)) return -1;
          if (titleB.startsWith(query) && !titleA.startsWith(query)) return 1;
          return titleA.compareTo(titleB);
        });
      }

      _filteredAlbums = tempAlbums;
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: _bgStart.withValues(alpha: 0.9),
        elevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        title: Text(
          "THE VAULT",
          style: TextStyle(
            color: _textMain,
            letterSpacing: 3,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(110),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: TextField(
                  controller: _searchController,
                  style: TextStyle(color: _textMain),
                  decoration: InputDecoration(
                    hintText: "Search...",
                    hintStyle: TextStyle(color: _textSub.withValues(alpha: 0.5)),
                    prefixIcon: Icon(Icons.search, color: _accent),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear, color: _textSub),
                            onPressed: () {
                              _searchController.clear();
                              FocusScope.of(context).unfocus();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.2),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                indicatorColor: _accent,
                labelColor: _accent,
                unselectedLabelColor: _textSub,
                tabs: const [
                  Tab(text: "SONGS"),
                  Tab(text: "ALBUMS"),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgStart, _bgEnd],
          ),
        ),
        child: SafeArea(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSongsList(),
              _buildAlbumsTab(), // YENİ EKLENDİ
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSongsList() {
    if (_filteredSongs.isEmpty) {
      return Center(
        child: Text("No songs found.", style: TextStyle(color: _textSub)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 40),
      itemCount: _filteredSongs.length,
      itemBuilder: (context, index) {
        final song = _filteredSongs[index];
        final coverUrl = song['song_cover']?.toString().replaceFirst(
          '/',
          'assets/',
        );
        final spotifyUrl = song['spotify']?.toString();
        final scUrl = song['soundcloud']?.toString();
        final youtubeId = song['video']?.toString();
        final appleId = song['apple_music_id']?.toString();

        return ListTile(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SongDetailScreen(songData: song)),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _buildImage(coverUrl, 50),
          ),
          title: Text(
            song['name'] ?? 'Unknown',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _textMain,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          subtitle: Text(
            song['album'] ?? 'Unknown Album',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _textSub.withValues(alpha: 0.7), fontSize: 12),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (youtubeId != null && youtubeId.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.play_circle_fill,
                    color: Color(0xFFFF0000),
                    size: 20,
                  ),
                  onPressed: () =>
                      _launchUrl('https://www.youtube.com/watch?v=$youtubeId'),
                ),
              if (spotifyUrl != null && spotifyUrl.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.music_note,
                    color: Color(0xFF1DB954),
                    size: 20,
                  ),
                  onPressed: () => _launchUrl(spotifyUrl),
                ),
              if (appleId != null && appleId.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.apple,
                    color: Color(0xFFFA243C),
                    size: 20,
                  ),
                  onPressed: () =>
                      _launchUrl('https://music.apple.com/album/$appleId'),
                ),
              if (scUrl != null && scUrl.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.cloud,
                    color: Color(0xFFFF5500),
                    size: 20,
                  ),
                  onPressed: () => _launchUrl(scUrl),
                ),
            ],
          ),
        );
      },
    );
  }

  // --- YENİ: ALBÜMLER SEKRESİ VE ERA FİLTRESİ ---
  Widget _buildAlbumsTab() {
    return Column(
      children: [
        _buildEraFilterBar(),
        Expanded(
          child: _filteredAlbums.isEmpty
              ? Center(
                  child: Text(
                    "No albums found.",
                    style: TextStyle(color: _textSub),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.75,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: _filteredAlbums.length,
                  itemBuilder: (context, index) {
                    final album = _filteredAlbums[index];
                    final coverUrl = album['album_cover']
                        ?.toString()
                        .replaceFirst('/', 'assets/');

                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AlbumDetailScreen(albumData: album),
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _cardBg.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                                child: _buildImage(coverUrl, double.infinity),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    album['album'] ?? 'Unknown',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _textMain,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    album['date'] ?? '',
                                    style: TextStyle(
                                      color: _textSub.withValues(alpha: 0.6),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEraFilterBar() {
    return SizedBox(
      height: 55,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _eras.length,
        itemBuilder: (context, index) {
          final era = _eras[index];
          final isSelected = _selectedEra == era;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                era,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : _textSub,
                ),
              ),
              selected: isSelected,
              selectedColor: _accent,
              backgroundColor: Colors.black.withValues(alpha: 0.2),
              side: BorderSide.none,
              showCheckmark: false,
              onSelected: (selected) {
                setState(() {
                  _selectedEra = era;
                  _applyFilters();
                });
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildImage(String? path, double size) {
    if (path == null || path.isEmpty) {
      return Container(
        width: size,
        height: size,
        color: _cardBg,
        child: Icon(Icons.album, color: _textSub.withValues(alpha: 0.3)),
      );
    }
    return Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: _cardBg,
        child: Icon(Icons.album, color: _textSub.withValues(alpha: 0.3)),
      ),
    );
  }
}
