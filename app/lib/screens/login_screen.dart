import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;

    if (isLoggedIn && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (ctx) => const HomeScreen()),
      );
    }
  }

  Future<void> _guestLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', 'کاربر مهمان');
    await prefs.setBool('is_logged_in', true);
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (ctx) => const HomeScreen()),
      );
    }
  }

  Future<void> _googleLogin() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final GoogleSignInAccount? user = await googleSignIn.signIn();

      if (user != null) {
        final String baseUrl =
            dotenv.env['API_BASE_URL'] ?? 'https://haftroz.ir/api/upload.php';
        final String url = baseUrl.replaceAll('upload.php', 'login.php');

        final response = await http
            .post(
              Uri.parse(url),
              headers: const {
                'Accept': 'application/json',
              },
              body: {
                'google_id': user.id,
                'email': user.email,
                'name': user.displayName ?? 'کاربر گوگل',
              },
            )
            .timeout(const Duration(seconds: 15));

        int? userId;
        String? errorMessage;

        if (response.statusCode == 200) {
          try {
            final data = jsonDecode(utf8.decode(response.bodyBytes));
            if (data['success'] == true) {
              final rawId = data['data']?['user_id'];
              if (rawId != null) {
                userId = rawId is int ? rawId : int.tryParse(rawId.toString());
              }
              userId ??= 1;
            } else {
              errorMessage = data['message']?.toString();
            }
          } catch (_) {
            errorMessage = 'پاسخ سرور معتبر نبود. لطفاً دوباره تلاش کنید.';
          }
        } else {
          errorMessage = 'خطا در ارتباط با سرور (کد ${response.statusCode}).';
        }

        if (userId != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('user_name', user.displayName ?? 'کاربر گوگل');
          await prefs.setString('user_email', user.email);
          await prefs.setInt('user_id', userId);
          await prefs.setBool('is_logged_in', true);

          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (ctx) => const HomeScreen()),
            );
          }
        } else {
          throw Exception(errorMessage ?? 'خطا در ارتباط با سرور هنگام ورود');
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'ورود با حساب گوگل لغو شد. می‌توانید با دکمه «ورود به عنوان مهمان» ادامه دهید.',
              ),
              backgroundColor: Color(0xFFB45309),
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    } on TimeoutException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'زمان اتصال به سرور به پایان رسید. اتصال اینترنت را بررسی کنید یا به عنوان مهمان وارد شوید.',
            ),
            backgroundColor: Color(0xFFC2410C),
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final raw = e.toString();
        final String friendlyMessage;
        if (raw.contains('ApiException: 10') || raw.contains('sign_in_failed')) {
          friendlyMessage =
              'ورود با گوگل روی این دستگاه در دسترس نیست. لطفاً از دکمه «ورود مستقیم (مهمان)» استفاده کنید.';
        } else {
          friendlyMessage =
              'خطا در ورود: ${raw.replaceFirst('Exception: ', '')}\nمی‌توانید به راحتی با دکمه مهمان وارد شوید.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyMessage),
            backgroundColor: const Color(0xFFC2410C),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF7),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEDD5),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFEA580C).withValues(alpha: 0.25),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.menu_book_rounded,
                      size: 56,
                      color: Color(0xFF9A3412),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'به هفت روز خوش آمدید',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F2937),
                      fontFamily: 'Vazirmatn',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'هفت روز هفته، قصه بگو',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF57534E),
                      fontFamily: 'Vazirmatn',
                    ),
                  ),
                  const SizedBox(height: 44),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else ...[
                    ElevatedButton.icon(
                      onPressed: _guestLogin,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 22),
                      label: const Text(
                        'ورود مستقیم به برنامه (مهمان)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: const Color(0xFF9A3412),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _googleLogin,
                      icon: const Icon(
                        Icons.g_mobiledata_rounded,
                        size: 32,
                        color: Color(0xFF7C2D12),
                      ),
                      label: const Text(
                        'ورود با حساب گوگل',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF7C2D12),
                          fontFamily: 'Vazirmatn',
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFD6B8A6), width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
