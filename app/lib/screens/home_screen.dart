import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:html_unescape/html_unescape.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/dummy_data.dart';
import '../models/story.dart';
import '../services/analytics_service.dart';
import 'login_screen.dart';
import 'story_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _storiesCacheKey = 'cached_stories_list_v2';

  final _unescape = HtmlUnescape();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  SharedPreferences? _prefs;
  String _userName = 'کاربر مهمان';
  Set<String> _recordedStoryIds = {};

  List<Story> _allStories = [];
  List<Story> _filteredStories = [];
  String _searchQuery = '';

  // Ad settings
  String _adCode = '';
  String _adTitle = '';
  String _adBannerImage = '';
  String _adTargetUrl = '';
  bool _adActive = false;

  bool _isLoadingStories = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    await _loadUserData();
    await _loadCachedStories();
    await Future.wait([
      _fetchStories(),
      _fetchSettings(),
    ]);
  }

  Future<void> _loadCachedStories() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final cachedJson = prefs.getString(_storiesCacheKey);
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(cachedJson);
        final cached = decoded.map<Story>((j) => Story.fromJson(j)).toList();
        if (cached.isNotEmpty && mounted) {
          dummyStories
            ..clear()
            ..addAll(cached);
          setState(() {
            _allStories = cached;
            _filteredStories = _applyFilter(cached, _searchQuery);
            _isLoadingStories = false;
            _loadError = null;
          });
        }
      }
    } catch (e) {
      debugPrint('Cache load skipped: $e');
    }
  }

  List<Story> _applyFilter(List<Story> source, String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return source;
    final lower = trimmed.toLowerCase();
    return source
        .where((s) => _unescape.convert(s.title).toLowerCase().contains(lower))
        .toList();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value;
        _filteredStories = _applyFilter(_allStories, _searchQuery);
      });
    });
  }

  Future<void> _fetchStories({bool showLoaderIfEmpty = true}) async {
    if (showLoaderIfEmpty && _allStories.isEmpty && mounted) {
      setState(() {
        _isLoadingStories = true;
        _loadError = null;
      });
    }

    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url =
          baseUrl.replaceAll('upload.php', 'get_stories.php?mode=list');

      final response = await http
          .get(
            Uri.parse(url),
            headers: const {
              'Accept': 'application/json',
              'Accept-Encoding': 'gzip',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true && data['data'] != null) {
          final List<dynamic> storiesJson = data['data'];
          final loaded =
              storiesJson.map<Story>((json) => Story.fromJson(json)).toList();

          dummyStories
            ..clear()
            ..addAll(loaded);

          // Save lightweight list to local cache for instant next startup
          final prefs = _prefs ?? await SharedPreferences.getInstance();
          await prefs.setString(
            _storiesCacheKey,
            jsonEncode(loaded.map((s) => s.toListJson()).toList()),
          );

          if (mounted) {
            setState(() {
              _allStories = loaded;
              _filteredStories = _applyFilter(loaded, _searchQuery);
              _loadError = null;
              _isLoadingStories = false;
            });
          }
          return;
        } else {
          throw Exception(data['error'] ?? 'خطا در دریافت لیست داستان‌ها');
        }
      } else {
        throw Exception('خطای سرور (کد ${response.statusCode})');
      }
    } on TimeoutException {
      if (mounted) {
        setState(() {
          if (_allStories.isEmpty) {
            _loadError = 'زمان اتصال به سرور به پایان رسید. اتصال اینترنت خود را بررسی کنید.';
          }
          _isLoadingStories = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching stories: $e');
      if (mounted) {
        setState(() {
          if (_allStories.isEmpty) {
            _loadError = 'خطا در دریافت داستان‌ها از سرور. لطفاً دوباره تلاش کنید.';
          }
          _isLoadingStories = false;
        });
      }
    }
  }

  Future<void> _loadUserData() async {
    _prefs = await SharedPreferences.getInstance();

    // Load locally recorded stories (works for both Guest and Google users)
    final Set<String> localRecorded = {};
    for (final key in _prefs!.getKeys()) {
      if (key.startsWith('recorded_') && _prefs!.getBool(key) == true) {
        final idPart = key.substring('recorded_'.length);
        localRecorded.add(idPart);
        localRecorded.add(idPart.replaceFirst('s', ''));
      }
    }

    if (mounted) {
      setState(() {
        _userName = _prefs?.getString('user_name') ?? 'کاربر مهمان';
        _recordedStoryIds = {..._recordedStoryIds, ...localRecorded};
      });
    }

    final userId = _prefs?.getInt('user_id');
    if (userId != null) {
      _fetchRecordedStories(userId);
    }
  }

  Future<void> _fetchSettings() async {
    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url = baseUrl.replaceAll('upload.php', 'get_settings.php');

      final response = await http
          .get(
            Uri.parse(url),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true && mounted) {
          setState(() {
            _adCode = data['ad_code'] ?? '';
            _adTitle = data['ad_title'] ?? '';
            _adBannerImage = data['ad_banner_image'] ?? '';
            _adTargetUrl = data['ad_target_url'] ?? '';
            _adActive = data['ad_active'] == true;
          });
        }
      }
    } catch (e) {
      debugPrint('Settings fetch skipped: $e');
    }
  }

  Future<void> _fetchRecordedStories(int userId) async {
    try {
      final String baseUrl =
          dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
      final String url = baseUrl.replaceAll(
        'upload.php',
        'get_user_recordings.php?user_id=$userId',
      );

      final response = await http
          .get(
            Uri.parse(url),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true && data['recorded_stories'] != null && mounted) {
          final List<dynamic> stories = data['recorded_stories'];
          final serverSet = <String>{};
          for (final item in stories) {
            final cleanId = item.toString().replaceFirst('s', '');
            serverSet.add(cleanId);
            serverSet.add('s$cleanId');
          }
          setState(() {
            _recordedStoryIds = {..._recordedStoryIds, ...serverSet};
          });
        }
      }
    } catch (e) {
      debugPrint('User recordings fetch skipped: $e');
    }
  }

  Future<void> _logout() async {
    if (_prefs != null) {
      await _prefs!.remove('user_name');
      await _prefs!.remove('user_email');
      await _prefs!.remove('user_id');
      await _prefs!.setBool('is_logged_in', false);
      try {
        await GoogleSignIn().disconnect();
      } catch (e) {
        debugPrint('Google disconnect skipped: $e');
      }
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (ctx) => const LoginScreen()),
        );
      }
    }
  }

  bool _isStoryRecorded(String storyId) {
    final cleanId = storyId.replaceFirst('s', '');
    return _recordedStoryIds.contains(storyId) ||
        _recordedStoryIds.contains(cleanId) ||
        _recordedStoryIds.contains('s$cleanId');
  }

  Future<void> _handleAdClick() async {
    if (_adTargetUrl.isNotEmpty) {
      AnalyticsService().trackAdClick(_adTargetUrl);
      final uri = Uri.parse(_adTargetUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  Widget _buildSkeletonItem() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE7E5E4)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFE7E5E4),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7E5E4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10,
                    width: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F3),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([
          _fetchStories(showLoaderIfEmpty: false),
          _fetchSettings(),
          _loadUserData(),
        ]),
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text(
                'سلام $_userName',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontFamily: 'Vazirmatn',
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  onPressed: () => _fetchStories(showLoaderIfEmpty: true),
                  tooltip: 'به‌روزرسانی داستان‌ها',
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: Colors.white),
                  onPressed: _logout,
                  tooltip: 'خروج از حساب',
                ),
              ],
              centerTitle: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [
                        colorScheme.primary,
                        const Color(0xFF9A3412),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Top Banner
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.mic_external_on_rounded,
                      color: colorScheme.primary,
                      size: 30,
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'بی‌صبرانه منتظر شنیدن داستان با صدای شما هستیم!',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF292524),
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Search Bar (debounced 250ms)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'جست‌وجو در میان ${_allStories.isNotEmpty ? _allStories.length : ''} داستان...',
                    hintStyle: const TextStyle(
                      color: Color(0xFF78716C),
                      fontFamily: 'Vazirmatn',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF78716C)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, color: Color(0xFF78716C)),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _filteredStories = _allStories;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE7E5E4)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE7E5E4)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
            ),

            // Section Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'همه داستان‌ها',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Color(0xFF1C1917),
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                    if (!_isLoadingStories && _allStories.isNotEmpty)
                      Text(
                        '${_filteredStories.length} داستان',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF57534E),
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Content State: Skeleton / Error / Empty / Virtualized List
            if (_isLoadingStories)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildSkeletonItem(),
                  childCount: 8,
                ),
              )
            else if (_loadError != null && _allStories.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.cloud_off_rounded,
                          size: 48,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _loadError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Color(0xFF44403C),
                            fontFamily: 'Vazirmatn',
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => _fetchStories(showLoaderIfEmpty: true),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('تلاش مجدد'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorScheme.primary,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_filteredStories.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Center(
                    child: Text(
                      'داستانی با این عنوان پیدا نشد.',
                      style: TextStyle(
                        fontSize: 15,
                        color: Color(0xFF57534E),
                        fontFamily: 'Vazirmatn',
                      ),
                    ),
                  ),
                ),
              )
            else
              // Virtualized SliverList.builder — smoothly handles 700+ stories without lag!
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: _filteredStories.length,
                  itemBuilder: (context, index) {
                    final story = _filteredStories[index];
                    final isRecorded = _isStoryRecorded(story.id);
                    final titleColor =
                        isRecorded ? const Color(0xFF15803D) : const Color(0xFF1C1917);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      elevation: 0.5,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isRecorded
                              ? const Color(0xFFBBF7D0)
                              : const Color(0xFFE7E5E4),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEDD5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: story.imageUrl != null && story.imageUrl!.isNotEmpty
                              ? Image.network(
                                  story.imageUrl!.startsWith('http')
                                      ? story.imageUrl!
                                      : 'https://haftroz.ir/api/${story.imageUrl}',
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Center(
                                    child: Icon(
                                      Icons.auto_stories_rounded,
                                      color: Color(0xFF9A3412),
                                    ),
                                  ),
                                )
                              : const Center(
                                  child: Icon(
                                    Icons.auto_stories_rounded,
                                    color: Color(0xFF9A3412),
                                  ),
                                ),
                        ),
                        title: Text(
                          _unescape.convert(story.title),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: titleColor,
                            fontFamily: 'Vazirmatn',
                          ),
                        ),
                        subtitle: isRecorded
                            ? const Text(
                                'صدای شما ثبت شده است',
                                style: TextStyle(
                                  color: Color(0xFF15803D),
                                  fontSize: 12,
                                  fontFamily: 'Vazirmatn',
                                ),
                              )
                            : null,
                        trailing: Icon(
                          isRecorded
                              ? Icons.check_circle_rounded
                              : Icons.arrow_forward_ios_rounded,
                          size: isRecorded ? 24 : 16,
                          color: isRecorded
                              ? const Color(0xFF15803D)
                              : const Color(0xFF78716C),
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (ctx) => StoryScreen(story: story),
                            ),
                          );
                          _loadUserData();
                        },
                      ),
                    );
                  },
                ),
              ),

            // Smart Ad Banner & Share Button
            SliverToBoxAdapter(
              child: Column(
                children: [
                  if (_adActive &&
                      (_adBannerImage.isNotEmpty ||
                          _adTitle.isNotEmpty ||
                          _adCode.isNotEmpty))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: InkWell(
                        onTap: _adTargetUrl.isNotEmpty ? _handleAdClick : null,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFF8E1), Color(0xFFFFECB3)],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.amber.shade400,
                              width: 1.5,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.shade800,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'آگهی ویژه',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (_adTargetUrl.isNotEmpty)
                                      Row(
                                        children: [
                                          Text(
                                            'مشاهده و ورود',
                                            style: TextStyle(
                                              color: Colors.brown.shade700,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 14,
                                            color: Colors.brown.shade700,
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                              if (_adBannerImage.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      _adBannerImage.startsWith('http')
                                          ? _adBannerImage
                                          : 'https://haftroz.ir/api/$_adBannerImage',
                                      fit: BoxFit.cover,
                                      errorBuilder: (ctx, err, stack) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ),
                              if (_adTitle.isNotEmpty || _adCode.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                                  child: Text(
                                    _adTitle.isNotEmpty ? _adTitle : _adCode,
                                    style: TextStyle(
                                      color: Colors.brown.shade900,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      height: 1.4,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // Share Button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        AnalyticsService().trackShare('App Share Button');
                        SharePlus.instance.share(
                          ShareParams(
                            text:
                                'سلام! اپلیکیشن هفت روز رو دانلود کن و داستان‌های خودت رو ضبط کن: https://haftroz.ir/download.html',
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_rounded),
                      label: const Text(
                        'ما را با دوستانتان به اشتراک بگذارید',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: const Color(0xFF1C1917),
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
